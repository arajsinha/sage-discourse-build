"""The embed recipe is the dedup-correctness lever — pin it exactly (ported from
sap_cq_ext/intake/embed_recipe.py). The actual bge-small call is infra; the recipe is C's."""
from app.embed import candidate_text, query_text, MAX_EMBED_CHARS, BGE_QUERY_PREFIX

def test_ku_joins_with_blank_lines_no_prefix():
    assert candidate_text("S", "D", "A") == "S\n\nD\n\nA"

def test_ku_drops_empty_parts():
    assert candidate_text("S", "", "A") == "S\n\nA"
    assert candidate_text("", "", "A") == "A"

def test_ku_strips_and_caps_2048():
    long = "x" * 5000
    out = candidate_text(long, "", "")
    assert len(out) == MAX_EMBED_CHARS == 2048

def test_query_prefix_applied():
    assert query_text("hello") == BGE_QUERY_PREFIX + "hello"
    assert query_text("hello").startswith("Represent this sentence for searching relevant passages: ")

def test_query_prefix_not_on_ku_side():
    assert not candidate_text("hello", "", "").startswith(BGE_QUERY_PREFIX)
