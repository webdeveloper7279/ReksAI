"""Claude o'rniga soxta javoblar."""
from types import SimpleNamespace as NS

import pytest

from app import factcheck
from app.ratelimit import RateLimiter

LEX = "https://lex.uz/uz/docs/123"
KUN = "https://kun.uz/news/2026/01/01/yangilik"


def fake_client(verdict, found_urls):
    response = NS(stop_reason="tool_use", content=[
        NS(type="web_search_tool_result", content=[NS(url=u) for u in found_urls]),
        NS(type="tool_use", name="submit_verdict", input=verdict),
    ])

    class Stream:
        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

        def get_final_message(self):
            return response

    return NS(beta=NS(messages=NS(stream=lambda **kwargs: Stream())))


@pytest.fixture
def enabled(monkeypatch):
    monkeypatch.setenv("REKS_FACTCHECK", "1")
    monkeypatch.setenv("ANTHROPIC_API_KEY", "test-kalit")
    monkeypatch.setattr(factcheck, "lex_rss", lambda: "")


def use(monkeypatch, category, evidence, found):
    verdict = {"claims": ["da'vo"], "category": category, "summary": "xulosa",
               "evidence": [{"url": u, "title": "t"} for u in evidence]}
    monkeypatch.setattr(factcheck, "get_client", lambda: fake_client(verdict, found))


def test_disabled_without_key(client, monkeypatch):
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    assert client.post("/factcheck", data={"text": "salom"}).status_code == 503


def test_verdict_and_link_filter(client, enabled, monkeypatch):
    bad = ["https://evil.com/a", "https://lex.uz/", "https://lex.uz.evil.com/x",
           "https://lex.uz/uz/docs/999"]
    use(monkeypatch, "Tasdiqlangan", [LEX, LEX + "/", KUN, *bad], [LEX, KUN, "https://lex.uz/"])
    body = client.post("/factcheck", data={"text": "xabar"}).json()
    assert [e["url"] for e in body["evidence"]] == [LEX, KUN]
    assert body["category"] == "Tasdiqlangan" and body["downgraded"] is False
    assert {"claims", "extractedText", "checkedAt"} <= body.keys()


def test_downgrade_without_official_source(client, enabled, monkeypatch):
    use(monkeypatch, "Asossiz yoki yolg'on", [KUN], [KUN])
    body = client.post("/factcheck", data={"text": "xabar"}).json()
    assert body["category"] == "Hozircha aniqlanmadi" and body["downgraded"] is True


def test_screenshot(client, enabled, monkeypatch, jpeg_bytes):
    use(monkeypatch, "Tasdiqlangan", [LEX], [LEX])
    monkeypatch.setattr(factcheck, "extract_text", lambda c, s: "ko'chirilgan matn")
    body = client.post("/factcheck", files={"image": ("s.jpg", jpeg_bytes)}).json()
    assert body["extractedText"] == "ko'chirilgan matn"


def test_input_limits(client, enabled):
    assert client.post("/factcheck", data={"text": "a" * 5001}).status_code == 400
    assert client.post("/factcheck", data={"text": "  "}).status_code == 400


def test_ip_limit(client, enabled, monkeypatch):
    use(monkeypatch, "Hozircha aniqlanmadi", [], [])
    codes = [client.post("/factcheck", data={"text": "x"}).status_code for _ in range(6)]
    assert codes == [200] * 5 + [429]


def test_daily_limits():
    limiter = RateLimiter()
    assert sum(limiter.allow("ip", now=i * 700) for i in range(40)) == 30
    limiter = RateLimiter()
    assert sum(limiter.allow(f"ip{i}", now=i) for i in range(310)) == 300


def test_domain_count():
    assert len(factcheck.DOMAINS) == 20
