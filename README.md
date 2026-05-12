# Questionary

Questionary is an AI-powered learning platform. Upload PDFs (lectures, chapters, slides) and the app turns them into:

- AI-generated **multiple-choice quizzes** with start / submit / wrong-answer revision flow.
- **Flashcard decks** with a flip-card review UI, "known / again", shuffle and restart.
- **Summaries** with key points and read-time estimation.
- A **chatbot** with retrieval-augmented context over your own uploaded documents.

This repository contains two parts:

- `Backend/` — FastAPI service backed by Supabase Auth, PostgreSQL (asyncpg), ChromaDB (local vector store) and an OpenAI-compatible LLM endpoint.
- `Questionary_Mobile_App/` — Flutter app (iOS + Android) that consumes the backend, built with Riverpod, go_router and Dio.

> The legacy web frontend that used to live under `Frontend/` is intentionally not tracked in this repo. The Flutter mobile app is the active client.

---

## Repository layout

```
.
├── Backend/                 FastAPI service (auth, files, RAG chatbot, AI agents, quizzes, decks, summaries)
│   ├── api/                 HTTP routes (FastAPI routers)
│   ├── core/                Settings + shared AI client
│   ├── domain/              Business logic: chatbot, agents, files, flashcards, questions, summaries, sr, users
│   ├── migrations/          Alembic migrations
│   ├── tests/               Pytest suites
│   ├── alembic.ini
│   ├── main.py              FastAPI app factory (includes Swagger UI compat shim)
│   ├── req.txt              Python dependencies
│   └── schema.sql           Reference DB schema
│
└── Questionary_Mobile_App/  Flutter app
    ├── lib/
    │   ├── core/            theme / router / network / preferences / shared widgets
    │   ├── features/        auth, home, files, quiz, flashcards, summaries, chatbot, splash
    │   └── shell/           top bar, bottom nav, AI floating button, main shell
    ├── android/
    ├── ios/
    └── pubspec.yaml
```

---

## Backend

### Stack

- **Python 3.11+**, FastAPI, Uvicorn, asyncpg, Alembic
- **Supabase** for auth (GoTrue) — JWT access + refresh tokens
- **PostgreSQL** as the system of record
- **ChromaDB** as the local vector store for RAG
- **sentence-transformers** for embeddings, **pypdf** for PDF text extraction
- **OpenAI-compatible LLM endpoint** (e.g. GitHub Models) for chat, MCQ, flashcard, and summary generation

### Setup

```bash
cd Backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1     # PowerShell on Windows
# source .venv/bin/activate      # macOS / Linux

pip install -r req.txt
```

### Environment

Create `Backend/.env` (this file is gitignored — never commit it):

```dotenv
# PostgreSQL (asyncpg)
DATABASE_URL=postgresql://USER:PASSWORD@HOST:PORT/DBNAME

# Supabase Auth (GoTrue)
SUPABASE_URL=https://YOUR_PROJECT.supabase.co
SUPABASE_ANON_KEY=...
SUPABASE_SERVICE_ROLE_KEY=...
SUPABASE_JWT_SECRET=...

# LLM (OpenAI-compatible)
LLM_ENDPOINT=https://models.inference.ai.azure.com
LLM_MODEL=openai/gpt-4o-mini
GITHUB_TOKEN=...                  # used as the API key for GitHub Models

# Local data dirs
FILE_STORAGE_DIR=./user_files
CHROMA_DIR=./chroma_data
```

### Database migrations

```bash
cd Backend
alembic upgrade head
```

### Run

```bash
cd Backend
uvicorn main:app --reload --port 8000
```

Swagger UI is served at `http://localhost:8000/docs`.

A small OpenAPI compat shim in `Backend/main.py` rewrites array-of-binary upload schemas so Swagger UI renders correct file pickers for the `/agents/*` multipart endpoints.

### API surface (overview)

Auth (`/test/*`)

- `POST /test/signup` — create a Supabase user
- `POST /test/signin` — exchange email/password for access + refresh tokens
- `POST /test/refresh` — rotate the access token using a refresh token
- `POST /test/reset-password` — proxy Supabase recovery email (always returns generic 200)
- `GET  /test/me` — current user (used as the connection-health probe in the mobile app)

Files (`/files/*`)

- `POST   /files/upload` — multipart PDF upload; chunks the document and indexes it in ChromaDB
- `GET    /files` — list user files (optionally filtered by `folder_path`)
- `GET    /files/folders` — list logical folder paths
- `GET    /files/{file_id}` — metadata
- `GET    /files/{file_id}/download` — raw PDF bytes
- `PATCH  /files/{file_id}` — move (`folder_path`) or rename (`filename`)
- `DELETE /files/{file_id}` — delete the file and its RAG chunks

Chatbot (`/chat/*`)

- RAG over the user's indexed documents with session-scoped memory and a stricter "no hallucination about files I haven't seen" system prompt.

AI agents (`/agents/*`) — multipart upload of one or more PDFs

- `POST /agents/mcq` — generate a question set
- `POST /agents/flashcards` — generate a flashcard deck
- `POST /agents/summary` — generate a summary

Question sets / quizzes (`/question-sets/*`)

- List, create, update, soft-delete sets
- `POST /question-sets/{set_id}/quiz/start`
- `POST /question-sets/{set_id}/quiz/submit`
- `POST /question-sets/{set_id}/quiz/revision`

Flashcards (`/flashcards/*`)

- List decks, list cards in a deck, soft-delete a deck

Summaries (`/summaries/*`)

- List, retrieve, soft-delete a summary

---

## Flutter mobile app

### Stack

- **Flutter 3.22+ / Dart 3.3+**
- State: `flutter_riverpod`
- Routing: `go_router` (with a `StatefulShellRoute` bottom-nav shell + top-level routes for profile / quiz play / flashcard review / summary detail)
- Networking: `dio` with an auth interceptor that auto-refreshes expired tokens
- Storage: `flutter_secure_storage` for tokens, `shared_preferences` for theme / locale / activity log
- UX: `google_fonts`, `flutter_animate`, `file_picker`, glassmorphism / dark theme

### Setup

```bash
cd Questionary_Mobile_App
flutter pub get
```

### Pointing at your backend

Update the API base URL in `lib/core/config/api_config.dart`. It uses platform-aware defaults: `10.0.2.2` on Android emulator, `localhost` elsewhere. Set it to your machine's LAN IP (e.g. `http://192.168.1.10:8000`) when running on a physical phone.

### Run

```bash
# Android emulator / connected device
flutter run

# iOS simulator
flutter run -d ios
```

### What's in the app

- **Splash → Login / Register** (Supabase-backed via the backend's `/test/*` endpoints)
- **Bottom-nav shell**: Home, Quiz, Flashcards, Summaries, Files
- **Home**: greeting (`Hi, <username>`), real streak + cards reviewed, "Continue learning" deep-link, recent activity feed
- **Files**: folders (with local create / rename / delete via per-file `PATCH` for moves), upload progress, per-file three-dot menu
- **Quiz**: list / generate / play (start → answer → submit → revision for wrong answers) / delete with confirmation
- **Flashcards**: list / generate / flip-card review with "known / again" / delete deck
- **Summaries**: list / generate / read / delete (list & detail)
- **Profile** (top-bar avatar): identity, library stats (decks count, quiz sets count), connection probe, reset password (Supabase recovery), theme (system / light / dark), language (system / English / Arabic, with RTL), logout
- **Floating AI button** in the shell opens a chatbot sheet wired to the RAG endpoint

### Running analyzer

```bash
cd Questionary_Mobile_App
flutter analyze
```

---

## Local data & secrets

These directories are excluded from version control and are recreated on first run:

- `Backend/.env`
- `Backend/chroma_data/` — local Chroma vector store
- `Backend/user_files/` — uploaded PDFs, one folder per user
- `Backend/__pycache__/`, `**/__pycache__/`
- `.idea/`, `.vscode/`, `*.iml`
- `Frontend/` (legacy web client, intentionally untracked here)

---

## License

This project is currently unlicensed (all rights reserved). Add a `LICENSE` file if you want to open-source it.
