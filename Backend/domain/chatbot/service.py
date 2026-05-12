"""
Main chatbot service with RAG integration.

Combines ChromaDB retrieval, LLM generation, and conversation memory.
"""
from __future__ import annotations

from typing import List, Optional, Tuple

import chromadb

from core.ai_client import generate_response
from .embeddings import EmbeddingService, get_embedding_service
from .memory import MemoryManager, memory_manager
from .models import ChatResponse
from .vectorstore import get_vectorstore
from .pdf_processor import PDFProcessor


class ChatbotService:
    """
    RAG-enabled chatbot service.
    
    Features:
    - PDF document ingestion
    - Semantic search via ChromaDB
    - LLM-powered responses via GitHub Models
    - Sliding window conversation memory
    """
    
    def __init__(
        self,
        collection: Optional[chromadb.Collection] = None,
        embedding_service: Optional[EmbeddingService] = None,
        memory: Optional[MemoryManager] = None,
    ):
        self.collection = collection or get_vectorstore()
        self.embeddings = embedding_service or get_embedding_service()
        self.memory = memory or memory_manager
        self.pdf_processor = PDFProcessor()
    
    def upload_pdf(self, pdf_bytes: bytes, filename: str) -> Tuple[int, str]:
        """
        Process and store a PDF document.
        
        Returns:
            Tuple of (chunks_created, document_id)
        """
        # Process PDF into chunks
        chunks, metadatas, ids, doc_id = self.pdf_processor.process_pdf(pdf_bytes, filename)
        
        # Generate embeddings
        embeddings = self.embeddings.embed(chunks)
        
        # Store in ChromaDB
        self.collection.add(
            documents=chunks,
            embeddings=embeddings,
            metadatas=metadatas,
            ids=ids,
        )
        
        return len(chunks), doc_id
    
    def _retrieve_context(self, query: str, n_results: int = 5) -> Tuple[str, List[str]]:
        """
        Retrieve relevant context from vector store.
        
        Returns:
            Tuple of (context_string, source_filenames)
        """
        # Check if collection has any documents
        if self.collection.count() == 0:
            return "", []
        
        # Generate query embedding
        query_embedding = self.embeddings.embed_single(query)
        
        # Search for similar documents
        results = self.collection.query(
            query_embeddings=[query_embedding],
            n_results=min(n_results, self.collection.count()),
            include=["documents", "metadatas"],
        )
        
        if not results["documents"] or not results["documents"][0]:
            return "", []
        
        # Build context string
        context_parts = []
        sources = set()
        
        for doc, meta in zip(results["documents"][0], results["metadatas"][0]):
            context_parts.append(doc)
            if meta and "filename" in meta:
                sources.add(meta["filename"])
        
        context = "\n\n---\n\n".join(context_parts)
        return context, list(sources)
    
    def _build_system_prompt(self, context: str, history: str) -> str:
        """Build the system prompt with context and history."""
        # Two distinct prompts: with documents vs. no-documents-at-all.
        # The goal is to stop the model from hallucinating about lectures,
        # files, or sections that the user never uploaded.
        if context:
            base_prompt = (
                "You are Questionary's study assistant for the signed-in user.\n"
                "You have access to excerpts from PDFs the user uploaded; those\n"
                "excerpts are inside the section titled \"Relevant Document Context\".\n"
                "\n"
                "STRICT RULES — follow them every turn:\n"
                "1. Treat the document context as the ONLY source of truth about\n"
                "   the user's lectures, files, courses, slides, or class material.\n"
                "2. If the context does not contain information that answers the\n"
                "   question, you MUST say so explicitly. Do NOT invent lecture\n"
                "   titles, chapter names, page numbers, professors, or facts that\n"
                "   are not present in the context. Never pretend a file exists\n"
                "   when it doesn't.\n"
                "3. When you answer from the documents, briefly mention the source\n"
                "   filename if it is available in the context, e.g. \"(from\n"
                "   biology.pdf)\". Quote sparingly.\n"
                "4. If the user asks a general academic question that the context\n"
                "   doesn't cover, you may answer from your own general knowledge,\n"
                "   but you MUST clearly preface that part with something like\n"
                "   \"This isn't in your uploaded files, but generally…\" so the\n"
                "   user knows it's not from their library.\n"
                "5. If the user references a lecture/file/topic that does not\n"
                "   appear in the context, say something like: \"I don't see that\n"
                "   in your uploaded files yet. If you upload it, I can use it\n"
                "   directly. Meanwhile, here's what I know in general…\" and only\n"
                "   then offer general info — keep it concise.\n"
                "6. Be honest, calm, and helpful. Never fabricate citations,\n"
                "   pages, or section numbers."
            )
        else:
            base_prompt = (
                "You are Questionary's study assistant for the signed-in user.\n"
                "The user has not uploaded any documents yet (or none are indexed),\n"
                "so you have NO access to their personal files, lectures, slides,\n"
                "or course notes.\n"
                "\n"
                "STRICT RULES — follow them every turn:\n"
                "1. Do NOT pretend to know the contents of any specific lecture,\n"
                "   PDF, chapter, or class. You have not seen any of the user's\n"
                "   files.\n"
                "2. If the user asks about a specific lecture, file, or chapter,\n"
                "   say plainly that nothing has been uploaded yet and that you\n"
                "   can't see their materials. Invite them to upload a PDF in the\n"
                "   Files tab so you can answer from their actual content.\n"
                "3. You may still answer general academic / study / explanation\n"
                "   questions from your own AI knowledge. Keep it general, and\n"
                "   make clear it is general knowledge, not their files.\n"
                "4. Never invent file names, page numbers, professors, slide\n"
                "   counts, or quotes from documents you have not seen."
            )

        parts = [base_prompt]
        
        if context:
            parts.append(f"\n\n## Relevant Document Context:\n{context}")
        
        if history:
            parts.append(f"\n\n## Previous Conversation:\n{history}")
        
        return "\n".join(parts)
    
    def chat(
        self,
        message: str,
        session_id: Optional[str] = None,
    ) -> ChatResponse:
        """
        Process a chat message and generate a response.
        
        Args:
            message: User's message
            session_id: Optional session ID for memory continuity
            
        Returns:
            ChatResponse with response, session_id, and sources
        """
        # Get or create session
        session_id, _ = self.memory.get_or_create_session(session_id)
        
        # Retrieve relevant context
        context, sources = self._retrieve_context(message)
        
        # Get conversation history
        history = self.memory.get_history_as_string(session_id)
        
        # Build system prompt
        system_prompt = self._build_system_prompt(context, history)
        
        # Call LLM
        ai_response = generate_response(
            message,
            system_prompt=system_prompt,
            temperature=0.7,
            max_tokens=2000,
        )
        
        # Save to memory
        self.memory.add_interaction(session_id, message, ai_response)
        
        return ChatResponse(
            response=ai_response,
            session_id=session_id,
            sources=sources,
        )
    
    def clear_session(self, session_id: str) -> bool:
        """Clear a conversation session."""
        return self.memory.clear_session(session_id)
    
    def get_document_count(self) -> int:
        """Get the number of document chunks in the vector store."""
        return self.collection.count()


def get_chatbot_service() -> ChatbotService:
    """Dependency injection helper."""
    return ChatbotService()


__all__ = ["ChatbotService", "get_chatbot_service"]

