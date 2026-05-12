"""
AI test / utility endpoints.

Exposes a thin pass-through to the shared `core.ai_client` so the AI
provider can be exercised without going through the full agent pipelines
(flashcards / MCQ / summary / chatbot).

Endpoints:
    POST /ai/test   — Send a prompt, get back the generated text.
"""
from __future__ import annotations

from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field

from core.ai_client import AIServiceError, generate_response

router = APIRouter(prefix="/ai", tags=["AI"])


class AITestRequest(BaseModel):
    prompt: str = Field(
        ...,
        min_length=1,
        max_length=8000,
        description="The user prompt to send to the AI provider.",
    )


class AITestResponse(BaseModel):
    response: str = Field(..., description="The generated text.")


@router.post(
    "/test",
    response_model=AITestResponse,
    summary="Smoke-test the configured AI provider",
)
async def ai_test(payload: AITestRequest) -> AITestResponse:
    """Send `prompt` to the configured AI provider and return the text only.

    Useful to verify `GITHUB_TOKEN`, `LLM_ENDPOINT`, and `LLM_MODEL` are
    correctly set and that the provider is reachable from the backend.
    """
    try:
        text = generate_response(payload.prompt)
    except AIServiceError as exc:
        # AIServiceError messages are already user-safe.
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc

    return AITestResponse(response=text)


__all__ = ["router"]
