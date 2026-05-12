from fastapi import FastAPI
from contextlib import asynccontextmanager
from fastapi.middleware.cors import CORSMiddleware
from fastapi.openapi.utils import get_openapi

from api.routes import router
from api.flashcard_routes import router as flashcard_router
from api.rls_test_routes import router as rls_test_router
from api.chatbot_routes import router as chatbot_router
from api.agent_routes import router as agent_router
from api.ai_routes import router as ai_router
from api.question_routes import router as question_router
from api.file_routes import router as file_router
from api.summary_routes import router as summary_router
from db.pool import close_pool, init_pool


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup
    pool = await init_pool()
    app.state.pool = pool

    yield

    # Shutdown
    await close_pool()
    app.state.pool = None


def create_app() -> FastAPI:
    application = FastAPI(
        title="Questionary Backend (FastAPI)",
        lifespan=lifespan
    )

    # Enable CORS
    application.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    application.include_router(flashcard_router)
    application.include_router(question_router)
    application.include_router(router)
    application.include_router(rls_test_router)
    application.include_router(chatbot_router)
    application.include_router(agent_router)
    application.include_router(ai_router)
    application.include_router(file_router)
    application.include_router(summary_router)

    _install_swagger_binary_compat(application)

    return application


def _install_swagger_binary_compat(application: FastAPI) -> None:
    """
    Compatibility shim for FastAPI 0.134 + Pydantic v2 multipart file uploads.

    The schema generator emits OpenAPI 3.1 binary syntax for `UploadFile` array
    items (`type: string, contentMediaType: application/octet-stream`), which
    the bundled Swagger UI does not recognize as a file input and therefore
    renders as a plain `array<string>`. This rewrites those items in-place to
    the OpenAPI 3.0 binary syntax (`type: string, format: binary`) that Swagger
    UI does render as file pickers. Runtime upload parsing is unaffected.
    """

    def _patch_binary(node: object) -> None:
        if isinstance(node, dict):
            if (
                node.get("type") == "string"
                and node.get("contentMediaType") == "application/octet-stream"
                and "format" not in node
            ):
                node["format"] = "binary"
                node.pop("contentMediaType", None)
            for value in node.values():
                _patch_binary(value)
        elif isinstance(node, list):
            for value in node:
                _patch_binary(value)

    def _custom_openapi() -> dict:
        if application.openapi_schema:
            return application.openapi_schema
        schema = get_openapi(
            title=application.title,
            version=application.version,
            openapi_version=application.openapi_version,
            description=application.description,
            routes=application.routes,
        )
        _patch_binary(schema)
        application.openapi_schema = schema
        return schema

    application.openapi = _custom_openapi  # type: ignore[assignment]


app = create_app()


__all__ = ["app", "create_app"]
