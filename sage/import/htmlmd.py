# sap_cq_ext/src/sap_cq_ext/soimport/htmlmd.py
"""Focused, dependency-light HTML -> Markdown converter for SO bodies (#168).

SO question / answer / article bodies are **HTML** (verified live:
``<p><em>…</em></p>``, ``<strong>``, ``<pre><code>``, ``&quot;``). The SAGE UI
renders ``insight.detail`` with a **Markdown-only** renderer
(``cq/server/public-web/src/components/Markdown.tsx``) that injects no HTML, so
raw HTML renders as mangled text. This module converts the HTML to clean
Markdown **at import time** so the existing renderer displays it faithfully.

Design choices (per #168):
- **stdlib only** (``html.parser.HTMLParser`` + ``html.unescape``) — no new
  dependency, deterministic, no XSS/sanitizer surface.
- Covers SO's actual tag set: ``p, br, strong/b, em/i, code, pre>code (fenced),
  ul/ol/li, a[href], blockquote, h1-h6, hr`` + HTML-entity decode.
- **Deterministic + idempotent**: the same input always yields the same output,
  and feeding already-plain / already-Markdown text back through is a no-op
  (plain text with no tags passes through unchanged).

``to_plain_text`` is the summary helper: it returns tag-free, entity-decoded,
whitespace-collapsed text carrying **no** Markdown markers, so ``summary`` can
derive from the converted content instead of being a raw-HTML truncation.
"""
from __future__ import annotations

import re
from html import unescape
from html.parser import HTMLParser

_HEADING_TAGS = {"h1", "h2", "h3", "h4", "h5", "h6"}
# Tags that open/close a block: a boundary where we flush accumulated inline text.
_BLOCK_TAGS = _HEADING_TAGS | {
    "p", "pre", "ul", "ol", "li", "blockquote", "hr", "div",
}
_INLINE_WRAP = {
    "strong": "**", "b": "**",
    "em": "*", "i": "*",
}


class _MarkdownParser(HTMLParser):
    """Streaming HTML walker that emits Markdown blocks.

    Inline runs (text + bold/italic/code/links) accumulate in ``self._inline``;
    block boundaries flush that run into ``self._blocks`` with the right prefix
    (``#`` for headings, ``- ``/``N. `` for list items, ``> `` for quotes). A
    ``<pre><code>`` run is captured verbatim (entities decoded) into a fenced
    block. The result is deterministic for a given input.
    """

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self._blocks: list[str] = []
        self._inline: list[str] = []
        # list context stack: each entry is ["ul"| "ol", counter]
        self._lists: list[list] = []
        # accumulated "- item"/"N. item" lines for the current list nest depth 1
        self._list_items: list[str] = []
        # heading / blockquote prefix for the current block (empty when none)
        self._block_prefix: str = ""
        # pre>code capture
        self._in_pre = False
        self._pre_buf: list[str] = []

    # -- inline buffer helpers ------------------------------------------------
    def _flush_inline(self, *, prefix: str = "") -> None:
        text = "".join(self._inline).strip()
        self._inline = []
        if text:
            self._blocks.append(prefix + text)

    # -- tag handlers ---------------------------------------------------------
    def handle_starttag(self, tag: str, attrs: list) -> None:
        if self._in_pre:
            # Inside <pre>, only </code></pre> matters; ignore nested start tags.
            return
        if tag in _INLINE_WRAP:
            self._inline.append(_INLINE_WRAP[tag])
        elif tag == "code":
            self._inline.append("`")
        elif tag == "a":
            href = dict(attrs).get("href")
            self._inline.append("\x00LINK\x00" + (href or "") + "\x00")
        elif tag == "br":
            self._inline.append("\n")
        elif tag == "hr":
            self._flush_inline()
            self._blocks.append("---")
        elif tag == "pre":
            self._flush_inline()
            self._in_pre = True
            self._pre_buf = []
        elif tag in _HEADING_TAGS:
            self._flush_inline()
            self._block_prefix = "#" * int(tag[1]) + " "
        elif tag == "blockquote":
            self._flush_inline()
            self._block_prefix = "> "
        elif tag in ("ul", "ol"):
            self._flush_inline()
            self._lists.append([tag, 0])
        elif tag == "li":
            self._flush_inline()
            if self._lists:
                self._lists[-1][1] += 1
                kind, n = self._lists[-1]
                self._block_prefix = f"{n}. " if kind == "ol" else "- "
            else:
                self._block_prefix = "- "
        elif tag in ("p", "div"):
            self._flush_inline()

    def handle_startendtag(self, tag: str, attrs: list) -> None:
        # self-closing <br/> and <hr/>; ignored inside a verbatim <pre> block.
        if self._in_pre:
            return
        if tag == "br":
            self._inline.append("\n")
        elif tag == "hr":
            self._flush_inline()
            self._blocks.append("---")

    def handle_endtag(self, tag: str) -> None:
        if tag == "pre":
            code = "".join(self._pre_buf)
            code = code.strip("\n")
            self._blocks.append("```\n" + code + "\n```")
            self._in_pre = False
            self._pre_buf = []
            return
        if self._in_pre:
            return
        if tag in _INLINE_WRAP:
            self._inline.append(_INLINE_WRAP[tag])
        elif tag == "code":
            self._inline.append("`")
        elif tag == "a":
            self._close_link()
        elif tag in _HEADING_TAGS or tag == "blockquote":
            self._flush_inline(prefix=self._block_prefix)
            self._block_prefix = ""
        elif tag == "li":
            # Route the item text into the current list block, not _blocks,
            # so list items join with single newlines.
            text = "".join(self._inline).strip()
            self._inline = []
            if text:
                self._list_items.append(self._block_prefix + text)
            self._block_prefix = ""
        elif tag in ("ul", "ol"):
            self._flush_inline()
            if self._lists:
                self._lists.pop()
            # When the outermost list closes, emit the whole list as one block.
            if not self._lists and self._list_items:
                self._blocks.append("\n".join(self._list_items))
                self._list_items = []
        elif tag in ("p", "div"):
            self._flush_inline()

    def handle_data(self, data: str) -> None:
        if self._in_pre:
            self._pre_buf.append(data)
        else:
            self._inline.append(data)

    def _close_link(self) -> None:
        # Rewind the inline buffer to the matching \x00LINK\x00href\x00 marker,
        # wrapping the enclosed text as [text](href) (or bare text if no href).
        joined = "".join(self._inline)
        idx = joined.rfind("\x00LINK\x00")
        if idx == -1:
            return
        rest = joined[idx + len("\x00LINK\x00"):]
        href, _, text = rest.partition("\x00")
        text = text.strip()
        if href and text:
            md = f"[{text}]({href})"
        else:
            md = text or href
        self._inline = [joined[:idx], md]

    # -- finalisation ---------------------------------------------------------
    def result(self) -> str:
        self._flush_inline(prefix=self._block_prefix)
        self._block_prefix = ""
        return "\n\n".join(b for b in self._blocks if b != "")


def html_to_markdown(html: str | None) -> str:
    """Convert an SO HTML body to clean Markdown.

    Deterministic and idempotent: plain text with no tags passes through
    unchanged, so re-converting already-converted content is a no-op. Returns
    ``""`` for ``None``/empty input (never raises on malformed markup).
    """
    if not html:
        return ""
    parser = _MarkdownParser()
    parser.feed(html)
    parser.close()
    out = parser.result()
    # Collapse 3+ blank lines that stray markup can introduce; trim edges.
    out = re.sub(r"\n{3,}", "\n\n", out)
    return out.strip()


_TAG_RE = re.compile(r"<[^>]+>")
_WS_RE = re.compile(r"\s+")
_SPACE_BEFORE_PUNCT_RE = re.compile(r"\s+([.,;:!?)\]}])")


def to_plain_text(html: str | None) -> str:
    """Return tag-free, entity-decoded, whitespace-collapsed text for ``summary``.

    Strips HTML tags and decodes entities (``&quot;`` -> ``"``) and collapses
    runs of whitespace to single spaces. The output carries **no** Markdown
    markers (``*``, backticks, ``#``, ``>``), so a summary derived from it is
    clean prose rather than a raw-HTML truncation. ``""`` for empty input.
    """
    if not html:
        return ""
    text = _TAG_RE.sub(" ", html)
    text = unescape(text)
    text = _WS_RE.sub(" ", text).strip()
    # Drop whitespace that a stripped inline tag inserted before punctuation
    # (e.g. "XSUAA </em>." -> "XSUAA ." -> "XSUAA.").
    return _SPACE_BEFORE_PUNCT_RE.sub(r"\1", text)
