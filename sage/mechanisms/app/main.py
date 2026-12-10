"""SAGE mechanisms service — stateless FastAPI app (contract C1).

Status (C1 skeleton):
  /v1/health      implemented
  /v1/confidence  implemented (pure math, ported from governance.py)
  /v1/judge       501 — needs AI Core (task C3)
  /v1/intake/gate 501 — needs AI Core (task C4)
  /v1/intake/distill 501 — needs AI Core (task C4)
  /v1/intake/decide  501 — needs AI Core (task C4)
  /v1/edits/classify 501 — new code (task C6)

The 501s are deliberate: no fake LLM responses. Use the Prism mock
(contracts/mechanisms.mock.yaml) for the not-yet-implemented endpoints until the
real ports land and AI Core creds are wired.
"""
from __future__ import annotations

import asyncio
import os
import time
import uuid

import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

from . import aicore as _aicore
from . import confidence as _confidence
from . import decide as _decide
from . import distill as _distill
from . import edits as _edits
from . import embedder_client as _embedder
from . import gate as _gate
from . import judge as _judge
from .models import (
    ConfidenceRequest,
    ConfidenceResponse,
    DecideRequest,
    DecideResponse,
    DistillRequest,
    DistillResponse,
    EditClassifyRequest,
    EditClassifyResponse,
    EmbedBatchRequest,
    EmbedKuRequest,
    EmbedQueryRequest,
    GateRequest,
    GateResponse,
    Health,
    JudgeRequest,
    JudgeResponse,
)

CONTRACT_VERSION = "1.1.0-draft"

app = FastAPI(title="SAGE Mechanisms Service", version=CONTRACT_VERSION)


@app.get("/v1/health", response_model=Health)
def health() -> Health:
    return Health(
        contract_version=CONTRACT_VERSION,
        embed_model=os.environ.get("SAGE_EMBED_MODEL", "bge-small-en-v1.5"),
        judge_model=os.environ.get("AICORE_ORCH_MODEL", "gpt-5-mini"),
        judge_deployment=os.environ.get("AICORE_ORCH_DEPLOYMENT", ""),
    )


@app.post("/v1/embed")
def embed(req: EmbedQueryRequest | EmbedKuRequest | EmbedBatchRequest):
    try:
        if isinstance(req, EmbedBatchRequest):
            return {"vectors": _embedder.embed_batch([i.model_dump() for i in req.items])}
        return _embedder.embed_one(req.model_dump())
    except httpx.HTTPError as e:
        raise HTTPException(status_code=503, detail=f"embedder unavailable: {type(e).__name__}") from e


@app.post("/v1/confidence", response_model=ConfidenceResponse)
def confidence(req: ConfidenceRequest) -> ConfidenceResponse:
    return ConfidenceResponse(**_confidence.compute(req.model_dump()))


_NOT_YET = "Not implemented in the C1 skeleton; use the Prism mock. Lands with "


@app.post("/v1/judge", response_model=JudgeResponse)
async def judge(req: JudgeRequest) -> JudgeResponse:
    result = await _judge.judge(
        req.query,
        [c.model_dump() for c in req.candidates],
        top_n=req.top_n,
    )
    return JudgeResponse(**result)


@app.post("/v1/intake/gate", response_model=GateResponse)
async def intake_gate(req: GateRequest) -> GateResponse:
    return GateResponse(**await _gate.gate(req.text))


@app.post("/v1/intake/distill", response_model=DistillResponse)
async def intake_distill(req: DistillRequest) -> DistillResponse:
    return DistillResponse(**await _distill.distill(req.question, req.answer))


@app.post("/v1/intake/decide", response_model=DecideResponse)
async def intake_decide(req: DecideRequest) -> DecideResponse:
    result = await _decide.decide(
        req.draft.model_dump(),
        [c.model_dump() for c in req.neighbours],
        supersedes=req.supersedes,
    )
    return DecideResponse(**result)


@app.post("/v1/edits/classify", response_model=EditClassifyResponse)
async def edits_classify(req: EditClassifyRequest) -> EditClassifyResponse:
    result = await _edits.classify(req.before.model_dump(), req.after.model_dump())
    return EditClassifyResponse(**result)


# ── OpenAI-compatible chat/completions shim ────────────────────────────────
# Lets tools that speak the OpenAI Chat Completions API (e.g. discourse-ai's
# summarization) reach SAP AI Core through this service's existing orchestration
# client. AI Core already returns the chat.completion shape; this collapses the
# incoming messages[] into system + user and wraps the reply in the OpenAI
# envelope. Not a full OpenAI impl — single-turn, no streaming/tools/functions.
class _ChatMessage(BaseModel):
    role: str
    content: str = ""


class _ChatCompletionsRequest(BaseModel):
    model: str | None = None
    messages: list[_ChatMessage]
    max_tokens: int | None = None
    temperature: float | None = None  # accepted, not forwarded (orch has its own)
    stream: bool | None = None


@app.post("/v1/chat/completions")
async def chat_completions(req: _ChatCompletionsRequest):
    if req.stream:
        raise HTTPException(status_code=400, detail="streaming is not supported")
    # Collapse messages: concatenate system messages; the final user turn is the
    # prompt; earlier non-system turns are prepended to the prompt for context.
    system_parts = [m.content for m in req.messages if m.role == "system"]
    convo = [m for m in req.messages if m.role != "system"]
    if not convo:
        raise HTTPException(status_code=400, detail="no user/assistant message")
    system = "\n\n".join(p for p in system_parts if p).strip()
    if len(convo) == 1:
        prompt = convo[0].content
    else:
        prompt = "\n\n".join(f"{m.role}: {m.content}" for m in convo)

    try:
        text = await asyncio.to_thread(
            _aicore.call_orch, prompt, system, req.max_tokens or 0
        )
    except Exception as e:  # noqa: BLE001
        raise HTTPException(status_code=502, detail=f"AI Core call failed: {type(e).__name__}") from e

    model = req.model or os.environ.get("AICORE_ORCH_MODEL", "gpt-5-mini")
    return {
        "id": f"chatcmpl-{uuid.uuid4().hex[:24]}",
        "object": "chat.completion",
        "created": int(time.time()),
        "model": model,
        "choices": [
            {
                "index": 0,
                "message": {"role": "assistant", "content": text},
                "finish_reason": "stop",
            }
        ],
        "usage": {"prompt_tokens": 0, "completion_tokens": 0, "total_tokens": 0},
    }
