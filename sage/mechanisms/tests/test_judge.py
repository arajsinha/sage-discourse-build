"""Judge: offline behaviours (no AI Core) + parse. Live call is a separate marked test."""
import asyncio
from app import judge as J

def test_parse_final():
    assert J._parse_final("FINAL: [3, 1, 17]", 20) == [3,1,17]
    assert J._parse_final("FINAL: []", 20) == []
    assert J._parse_final("garbage", 20) == []
    assert J._parse_final("FINAL: [5,99,2]", 5) == [2]   # 99,5 out of range (n=5 -> 0..4)
    assert J._parse_final("FINAL: [0,1,2,3,4,5,6]", 20) == [0,1,2,3,4]  # max 5

def test_empty_candidates_abstains():
    r = asyncio.run(J.judge("q", []))
    assert r == {"abstained": True, "fail_safe": False, "kept": []}

def test_prompt_shape():
    p = J._build_prompt("how to bind xsuaa", [
        {"id":"ku_"+"0"*32,"summary":"Bind XSUAA","detail":"d"*300,"action":"a"*300,"domains":["cap","xsuaa","btp","x","y"]}])
    assert "USER QUESTION: how to bind xsuaa" in p
    assert "[0] Bind XSUAA | tags: cap, xsuaa, btp, x" in p  # domains[:4]
    assert "Q: "+"d"*200 in p and "A: "+"a"*220 in p  # truncations
