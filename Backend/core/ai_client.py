"""
Reusable AI client for the Questionary backend.

Single source of truth for talking to the GitHub Models inference API
(or any OpenAI-compatible endpoint configured through `LLM_ENDPOINT` /
`LLM_MODEL` / `GITHUB_TOKEN`).

The OpenAI SDK is used because GitHub Models exposes an OpenAI-compatible
chat-completions surface. Environment variables are loaded by
`core.config.settings` (which already invokes `python-dotenv`), so this
module only needs to read from `settings`.

Public surface:
    AIServiceError  — wrapper for any error raised by the upstream API
    get_ai_client() — returns a process-wide cached `OpenAI` instance
    generate_response(prompt, ...)  — convenience helper that returns
                                       only the generated text as a string
"""
from __future__ import annotations

import logging
from functools import lru_cache
from typing import Optional

from openai import (
    APIConnectionError,
    APIStatusError,
    APITimeoutError,
    AuthenticationError,
    OpenAI,
    OpenAIError,
    RateLimitError,
)

from core.config import settings

logger = logging.getLogger(__name__)


class AIServiceError(RuntimeError):
    """Raised when the AI provider fails or is misconfigured.

    Callers should treat this as a friendly, user-safe error message;
    the original exception (if any) is preserved as ``__cause__``.
    """


def _validate_settings() -> None:
    """Fail fast with a clear message if AI env vars are missing."""
    missing: list[str] = []
    if not settings.github_token:
        missing.append("GITHUB_TOKEN")
    if not settings.llm_endpoint:
        missing.append("LLM_ENDPOINT")
    if not settings.llm_model:
        missing.append("LLM_MODEL")
    if missing:
        raise AIServiceError(
            "AI service is not configured. Missing environment variable(s): "
            + ", ".join(missing)
        )


@lru_cache(maxsize=1)
def get_ai_client() -> OpenAI:
    """Return a process-wide cached `OpenAI` client.

    The client is constructed lazily so importing this module never fails
    when env vars happen to be missing — only `generate_response` /
    `get_ai_client` will raise.
    """
    _validate_settings()
    return OpenAI(
        base_url=settings.llm_endpoint,
        api_key=settings.github_token,
    )


def generate_response(
    prompt: str,
    *,
    system_prompt: Optional[str] = None,
    model: Optional[str] = None,
    temperature: float = 0.7,
    max_tokens: int = 1024,
) -> str:
    """Send `prompt` to the AI provider and return only the generated text.

    Args:
        prompt: User prompt / question.
        system_prompt: Optional system-role instruction. Defaults to a
            concise helpful-assistant persona.
        model: Override the configured `LLM_MODEL`.
        temperature: Sampling temperature (0.0–2.0).
        max_tokens: Cap on completion length.

    Returns:
        The model's response text, stripped.

    Raises:
        AIServiceError: If the AI service is misconfigured, the request
            fails, or the response is empty / malformed. The underlying
            cause is preserved on ``__cause__``.
    """
    if not isinstance(prompt, str) or not prompt.strip():
        raise AIServiceError("Prompt must be a non-empty string.")

    client = get_ai_client()

    messages = []
    if system_prompt:
        messages.append({"role": "system", "content": system_prompt})
    else:
        messages.append({
            "role": "system",
            "content": (
                "You are Questionary AI, a helpful and concise study "
                "assistant. Answer clearly and accurately."
            ),
        })
    messages.append({"role": "user", "content": prompt})

    chosen_model = model or settings.llm_model

    try:
        completion = client.chat.completions.create(
            model=chosen_model,
            messages=messages,
            temperature=temperature,
            max_tokens=max_tokens,
        )
    except AuthenticationError as exc:
        logger.exception("AI authentication failed.")
        raise AIServiceError(
            "AI provider rejected the credentials. Check GITHUB_TOKEN."
        ) from exc
    except RateLimitError as exc:
        logger.warning("AI rate-limited: %s", exc)
        raise AIServiceError(
            "AI provider rate limit reached. Please try again shortly."
        ) from exc
    except APITimeoutError as exc:
        logger.warning("AI request timed out: %s", exc)
        raise AIServiceError(
            "AI provider took too long to respond. Please try again."
        ) from exc
    except APIConnectionError as exc:
        logger.warning("AI connection error: %s", exc)
        raise AIServiceError(
            "Could not reach the AI provider. Check your network."
        ) from exc
    except APIStatusError as exc:
        logger.warning(
            "AI returned non-2xx (%s): %s", exc.status_code, exc.message
        )
        raise AIServiceError(
            f"AI provider returned an error ({exc.status_code})."
        ) from exc
    except OpenAIError as exc:
        logger.exception("AI request failed.")
        raise AIServiceError("AI request failed. Please try again.") from exc
    except Exception as exc:  # noqa: BLE001 — defensive last-resort
        logger.exception("Unexpected AI error.")
        raise AIServiceError("Unexpected AI error. Please try again.") from exc

    if not completion.choices:
        raise AIServiceError("AI provider returned no choices.")

    text = (completion.choices[0].message.content or "").strip()
    if not text:
        raise AIServiceError("AI provider returned an empty response.")
    return text


__all__ = [
    "AIServiceError",
    "get_ai_client",
    "generate_response",
]
