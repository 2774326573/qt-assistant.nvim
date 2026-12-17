#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""docset.py -- Qt docset (Dash/Zeal format) query & render engine for qt-assistant.nvim

Subcommands:
  search <dsidx_path> <term> [limit]                 -> JSON array [{"name","type","path"}]
  render <docset_root> <relpath> [--fetch-online]    -> plain text (HTML converted)

Stdlib only (sqlite3 + html.parser + urllib.request). Exit code 0 on success.
"""

import gzip
import json
import os
import re
import sqlite3
import sys
from html.parser import HTMLParser
from html import unescape
from http.client import HTTPException
from urllib.parse import quote, unquote
from urllib.request import Request, urlopen
from urllib.error import URLError, HTTPError

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")


def search(dsidx, term, limit=50):
    term = term.strip()
    con = sqlite3.connect(dsidx)
    cur = con.cursor()
    esc = term.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
    rows = []
    seen = set()

    def add(sql, params):
        for name, typ, path in cur.execute(sql, params):
            key = (name, path)
            if key not in seen:
                seen.add(key)
                rows.append({"name": name, "type": typ, "path": path})

    add("SELECT name, type, path FROM searchIndex WHERE name = ? COLLATE NOCASE LIMIT ?",
        (term, limit))
    add("SELECT name, type, path FROM searchIndex WHERE name LIKE ? ESCAPE '\\' COLLATE NOCASE LIMIT ?",
        (term + "%", limit))
    add("SELECT name, type, path FROM searchIndex WHERE name LIKE ? ESCAPE '\\' COLLATE NOCASE LIMIT ?",
        ("%" + esc + "%", limit))
    con.close()
    out, n = [], 0
    for r in rows:
        out.append(r)
        n += 1
        if n >= limit:
            break
    print(json.dumps(out, ensure_ascii=False))


# ---------------- HTML -> text ----------------

SKIP_CLASSES = re.compile(
    r"qds-page-header|b-header|b-topbar|b-sidebar__sidebar|c-sidebar"
    r"|c-mobile-close|hamburger|theme-switch|lang-icon|c-navigation"
    r"|l-footer|breadcrumb|feedback|prevnext|pagination|c-copy-notice",
    re.IGNORECASE)


class QtDocExtractor(HTMLParser):
    """Extract readable markdown from a Qt documentation HTML page."""

    BLOCK = {"p", "div", "section", "article", "li", "tr", "h1", "h2", "h3",
             "h4", "h5", "h6", "br", "table", "ul", "ol", "dl", "dt", "dd",
             "pre", "blockquote", "figcaption", "hr"}
    HEADINGS = {"h1": "# ", "h2": "## ", "h3": "### ", "h4": "#### ",
                "h5": "##### ", "h6": "###### "}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts = []
        self.skip_tag = None
        self.skip_depth = 0
        self.pre = 0
        self.in_heading = None
        # table state
        self.in_table = 0
        self.row_cells = []
        self.cell = []
        self.cell_active = False
        self.header_cells = None   # captured first row if it used th
        self.header_done = False

    def _flush_row(self):
        if not self.row_cells:
            return
        if self.header_cells is None:
            # first row of the table: emit as header + GFM separator
            self.header_cells = list(self.row_cells)
            ncol = len(self.header_cells) or 1
            self.parts.append("\n| " + " | ".join(
                c.replace("|", "\\|") for c in self.header_cells) + " |")
            self.parts.append("\n|" + "|".join([" --- "] * ncol) + "|")
            self.header_done = True
        else:
            self._emit_row(self.row_cells)
        self.row_cells = []

    def _emit_row(self, cells):
        ncol = len(self.header_cells or cells) or 1
        cells = list(cells) + [""] * (ncol - len(cells))
        self.parts.append("\n| " + " | ".join(c.replace("|", "\\|") for c in cells[:ncol]) + " |")

    def _emit_table_end(self):
        if self.header_cells is None and self.row_cells:
            # table with no complete row flush (rare): emit what we have without separator
            self._emit_row(self.row_cells)
        self.header_cells = None
        self.header_done = False

    def handle_starttag(self, tag, attrs):
        if self.skip_tag:
            # track nested same-tag elements so we only stop at the matching end
            if tag == self.skip_tag:
                self.skip_depth += 1
            return
        if tag in ("script", "style", "svg", "iframe", "head"):
            self.skip_tag = tag
            self.skip_depth = 1
            return
        attrs_d = dict(attrs or {})
        cls = attrs_d.get("class", "") or ""
        if cls and SKIP_CLASSES.search(cls):
            self.skip_tag = tag
            self.skip_depth = 1
            return
        if tag == "table":
            self.in_table += 1
            self.header_cells = None
            self.header_done = False
            return
        if self.in_table:
            if tag == "tr":
                self._flush_row()
                return
            if tag in ("td", "th"):
                self.cell_active = True
                self.cell = []
                return
        if tag == "pre":
            self.pre += 1
            self.parts.append("\n```\n")
        elif tag in self.HEADINGS:
            self.in_heading = tag
            self.parts.append("\n" + self.HEADINGS[tag])
        elif tag == "li":
            self.parts.append("\n- ")
        elif tag in self.BLOCK:
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if self.skip_tag:
            if tag == self.skip_tag:
                self.skip_depth -= 1
                if self.skip_depth <= 0:
                    self.skip_tag = None
                    self.skip_depth = 0
            return
        if self.in_table:
            if tag in ("td", "th") and self.cell_active:
                self.cell_active = False
                self.row_cells.append(re.sub(r"\s+", " ", "".join(self.cell)).strip())
                self.cell = []
                return
            if tag == "tr":
                self._flush_row()
                return
            if tag == "table":
                self.in_table = max(0, self.in_table - 1)
                self._flush_row()
                self._emit_table_end()
                self.parts.append("\n")
                return
        if tag == "pre":
            self.pre = max(0, self.pre - 1)
            self.parts.append("\n```\n")
        elif tag in self.HEADINGS and self.in_heading == tag:
            self.in_heading = None
            self.parts.append("\n")
        elif tag in self.BLOCK:
            self.parts.append("\n")

    def handle_data(self, data):
        if self.skip_tag:
            return
        if self.cell_active:
            self.cell.append(data)
        elif self.pre:
            self.parts.append(data)
        elif data.strip():
            self.parts.append(re.sub(r"\s+", " ", data))

    def text(self):
        raw = "".join(self.parts)
        raw = raw.replace("\r", "")
        # drop the leading "On this page" TOC block
        raw = re.sub(r"\A\s*On this page\n\n", "", raw, count=1)
        # collapse 3+ blank lines
        raw = re.sub(r"\n[ \t]*\n[ \t\n]*\n+", "\n\n", raw)
        # trim trailing spaces
        raw = "\n".join(line.rstrip() for line in raw.split("\n"))
        return raw.strip() + "\n"


ALLOWED_ONLINE_PREFIXES = ("doc.qt.io/", "doc-snapshots.qt.io/")


def normalize_relpath(relpath):
    """Strip Dash entry prefixes, URL fragments (#...), and query strings (?...)."""
    s = (relpath or "").strip()
    s = re.sub(r"^(?:<dash_entry_[^>]*>)+", "", s)
    s = s.split("#", 1)[0].split("?", 1)[0]
    s = s.replace("\\", "/").lstrip("/")
    return s


def resolve_local_path(base, clean_relpath):
    """Resolve clean_relpath safely inside base; returns None if path escapes base."""
    base_real = os.path.realpath(base)
    full = os.path.normpath(os.path.join(base_real, clean_relpath))
    try:
        if os.path.commonpath([base_real, os.path.realpath(full)]) != base_real:
            return None
    except ValueError:
        return None
    return full


def fetch_online_page(clean_relpath, dest_path, timeout=20, attempts=3):
    """Download a missing Qt doc HTML page and cache it under the local docset."""
    if not any(clean_relpath.startswith(p) for p in ALLOWED_ONLINE_PREFIXES):
        raise ValueError("unsupported online doc host: %s" % clean_relpath)
    url = "https://" + quote(clean_relpath, safe="/:@-._~!$&'()*+,;=")
    headers = {
        "User-Agent": "qt-assistant.nvim/1.0",
        "Accept-Encoding": "gzip",
    }
    data = None
    last_err = None
    for _ in range(max(1, attempts)):
        try:
            req = Request(url, headers=headers)
            with urlopen(req, timeout=timeout) as resp:
                raw = resp.read()
                encoding = (resp.headers.get("Content-Encoding") or "").lower()
                if "gzip" in encoding:
                    raw = gzip.decompress(raw)
                data = raw
            if data:
                break
            last_err = ValueError("empty response from %s" % url)
        except HTTPError as exc:
            last_err = exc
            if 400 <= exc.code < 500:
                break
        except (URLError, HTTPException, OSError, ValueError) as exc:
            last_err = exc
    if not data:
        raise last_err or ValueError("empty response from %s" % url)
    os.makedirs(os.path.dirname(dest_path), exist_ok=True)
    tmp_path = "%s.tmp.%d" % (dest_path, os.getpid())
    try:
        with open(tmp_path, "wb") as f:
            f.write(data)
        os.replace(tmp_path, dest_path)
    finally:
        if os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass
    return data.decode("utf-8", errors="replace")


def render(docset_root, relpath, fetch_online=False):
    base = os.path.join(docset_root, "Contents", "Resources", "Documents")
    clean = normalize_relpath(relpath)
    if not clean:
        print("PAGE NOT FOUND: %s" % relpath, file=sys.stderr)
        sys.exit(2)

    full = resolve_local_path(base, clean)
    if full is None:
        print("INVALID PAGE PATH: %s" % relpath, file=sys.stderr)
        sys.exit(2)

    if not os.path.isfile(full):
        unquoted = unquote(clean)
        if unquoted != clean:
            alt = resolve_local_path(base, unquoted)
            if alt is not None and os.path.isfile(alt):
                full = alt

    html = None
    if os.path.isfile(full):
        with open(full, "r", encoding="utf-8", errors="replace") as f:
            html = f.read()
    elif fetch_online:
        try:
            html = fetch_online_page(clean, full)
        except (URLError, HTTPError, HTTPException, OSError, ValueError) as exc:
            print("PAGE NOT FOUND: %s (online fetch failed: %s)" % (clean, exc), file=sys.stderr)
            sys.exit(2)
    else:
        print("PAGE NOT FOUND: %s" % clean, file=sys.stderr)
        sys.exit(2)

    ex = QtDocExtractor()
    ex.feed(html)
    ex.close()
    print(ex.text())


def main():
    if len(sys.argv) < 3:
        print("usage: docset.py search <dsidx> <term> [limit] | "
              "docset.py render <docset_root> <relpath> [--fetch-online]", file=sys.stderr)
        sys.exit(1)
    cmd = sys.argv[1]
    if cmd == "search":
        limit = int(sys.argv[4]) if len(sys.argv) > 4 else 50
        search(sys.argv[2], sys.argv[3], limit)
    elif cmd == "render":
        if len(sys.argv) < 4:
            print("usage: docset.py render <docset_root> <relpath> [--fetch-online]", file=sys.stderr)
            sys.exit(1)
        fetch_online = "--fetch-online" in sys.argv[4:]
        render(sys.argv[2], sys.argv[3], fetch_online=fetch_online)
    else:
        print("unknown command: %s" % cmd, file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
