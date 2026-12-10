"""Pydantic models for the SAGE mechanisms service — mirror contracts/mechanisms.openapi.yaml.

STATELESS: every field a mechanism needs arrives in the request. No DB, no vectors.
Field names and constants are copied from SAGE source (sap_cq_ext/, mcp/governance.py),
not from memory. See contracts/C1-constants-from-source.md.
"""
from __future__ import annotations

from typing import Literal
from pydantic import BaseModel, Field

# ---- shared ----------------------------------------------------------------

KU_ID = r"^ku_[0-9a-f]{32}$"

DetectedProduct = Literal[
    "BTP", "CAP", "ABAP", "LeanIX", "S/4HANA", "HANA", "Fiori", "UI5", "Datasphere",
    "Integration Suite", "Build", "Gateway", "IAS", "XSUAA", "SuccessFactors", "Ariba",
    "Concur", "SAC", "Kyma", "Cloud Foundry", "Joule", "AI Core", "Cloud SDK",
    "Hyperspace", "SAP",
]
EvidenceTier = Literal["tested", "applied", "reasoned"]
FlagReason = Literal["stale", "incorrect", "duplicate"]


class Insight(BaseModel):
    summary: str = Field(max_length=500)
    detail: str = Field(max_length=8000)
    action: str = Field(max_length=2000)


# ---- /v1/embed -------------------------------------------------------------
# C owns the embed COMPUTE (recipe); B stores the vectors + runs native HNSW.

Vector = list[float]  # 384 floats (validated at the embedder boundary)


class EmbedQueryRequest(BaseModel):
    kind: Literal["query"]
    text: str


class EmbedKuRequest(BaseModel):
    kind: Literal["ku"]
    ku: Insight


class EmbedBatchRequest(BaseModel):
    items: list[EmbedQueryRequest | EmbedKuRequest] = Field(min_length=1)


class EmbedBatchResponse(BaseModel):
    vectors: list[Vector]


class Candidate(BaseModel):
    """A retrieved neighbour. distance = cosine distance, lower = closer."""
    id: str = Field(pattern=KU_ID)
    summary: str
    detail: str
    action: str
    domains: list[str]
    distance: float


# ---- /v1/health ------------------------------------------------------------

class Health(BaseModel):
    ok: Literal[True] = True
    contract_version: str = ""
    embed_model: str = ""
    judge_model: str = ""
    judge_deployment: str = ""


# ---- /v1/judge -------------------------------------------------------------

class JudgeRequest(BaseModel):
    query: str
    candidates: list[Candidate] = Field(max_length=20)
    top_n: int = 20


class Kept(BaseModel):
    id: str = Field(pattern=KU_ID)
    rank: int = Field(ge=0)


class JudgeResponse(BaseModel):
    abstained: bool
    fail_safe: bool
    kept: list[Kept] = Field(max_length=5)


# ---- /v1/intake/gate -------------------------------------------------------

class GateRequest(BaseModel):
    text: str


class GateResponse(BaseModel):
    sap_relevant: bool
    reason: str = ""
    detected_products: list[DetectedProduct] = []
    escalated: bool = False


# ---- /v1/intake/distill ----------------------------------------------------

class DistillRequest(BaseModel):
    question: str = Field(min_length=1)
    answer: str = Field(min_length=1)
    tags: list[str] | None = None


class DistillResponse(BaseModel):
    insight: Insight
    detected_products: list[DetectedProduct] = []


# ---- /v1/intake/decide -----------------------------------------------------

class DecideRequest(BaseModel):
    draft: Insight
    neighbours: list[Candidate]
    supersedes: str | None = Field(default=None, pattern=KU_ID)


class DecideResponse(BaseModel):
    action: Literal["create", "duplicate", "rejected_non_sap"]
    band: Literal["near_dup", "gray", "novel", "n/a"]
    duplicate_of: str | None = None
    distance: float | None = None
    judge_used: bool = False
    react_steps: int = 0
    reason: str | None = None


# ---- /v1/edits/classify ----------------------------------------------------

class FieldChange(BaseModel):
    summary: str | None = None
    detail: str | None = None
    action: str | None = None
    domains: list[str] | None = None
    languages: list[str] | None = None
    frameworks: list[str] | None = None
    pattern: str | None = None


class EditClassifyRequest(BaseModel):
    before: FieldChange
    after: FieldChange


class EditClassifyResponse(BaseModel):
    overall: Literal["cosmetic", "substantive"]
    per_field: dict[str, Literal["cosmetic", "substantive", "scope-narrow", "metadata"]]


# ---- /v1/confidence --------------------------------------------------------

class EvidenceItem(BaseModel):
    tier: EvidenceTier
    by: str = ""
    env: str = ""
    at: str | None = None  # ISO datetime


class Flag(BaseModel):
    reason: FlagReason
    detail: str | None = Field(default=None, max_length=1000)
    duplicate_of: str | None = Field(default=None, pattern=KU_ID)


class Usage(BaseModel):
    accepted: int = 0
    applications: int = 0
    rejected: int = 0


class ConfidenceRequest(BaseModel):
    stored: float = Field(ge=0.0, le=1.0)
    confirmations: int = 1
    first_observed: str | None = None
    last_confirmed: str | None = None
    evidence: list[EvidenceItem] = []
    flags: list[Flag] = []
    usage: Usage | None = None
    now: str  # ISO datetime


class Verification(BaseModel):
    distinct_submitters: int = 0
    distinct_envs: int = 0
    tier_counts: dict[str, int] = {}
    total: int = 0


class ContestedDetail(BaseModel):
    evidence_count: int = 0
    flag_count: int = 0
    flag_reasons: dict[str, int] = {}


class ConfidenceResponse(BaseModel):
    effective: float = Field(ge=0.0, le=1.0)
    freshness: Literal["fresh", "aging", "stale"]
    age_days: float | None = None
    decay_factor: float = 0.0
    provenance_bonus: float = 0.0
    usage_term: float = 0.0
    contested: bool = False
    verification: Verification = Verification()
    contested_detail: ContestedDetail = ContestedDetail()
