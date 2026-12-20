#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""docset.py -- Qt docset (Dash/Zeal format) query & render engine for qt-assistant.nvim

Subcommands:
  search <dsidx_path> <term> [limit]                 -> JSON array [{"name","type","path"}]
  render <docset_root> <relpath> [--fetch-online] [--json] -> Markdown or JSON with anchor

Stdlib only (sqlite3 + html.parser + urllib.request). Exit code 0 on success.
"""

import gzip
import json
import os
import posixpath
import re
import sqlite3
import sys
from html.parser import HTMLParser
from pathlib import Path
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


class Element:
    def __init__(self, tag, attrs):
        self.tag = tag
        self.attrs = dict(attrs)
        self.children = []

    def elements(self, *tags):
        for child in self.children:
            if isinstance(child, Element) and child.tag in tags:
                yield child


class QtDocExtractor(HTMLParser):
    """Render Qt's article, retaining nested cell content and Dash anchors."""

    VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link",
            "meta", "param", "source", "track", "wbr"}
    SKIP = {"head", "style", "script", "svg", "iframe", "nav", "footer"}
    BLOCK = {"p", "div", "section", "article", "blockquote", "figcaption", "dl",
             "dt", "dd", "hr", "figure", "main", "address"}
    MARK = "\x01"

    def __init__(self, fragment="", page="", base=None):
        super().__init__(convert_charrefs=True)
        self.stack = [Element("root", [])]
        self.fragment = unquote(fragment)
        self.page = page
        self.base = base
        self.target_line = None

    def handle_starttag(self, tag, attrs):
        node = Element(tag, attrs)
        cls = node.attrs.get("class") or ""
        if not (tag in self.SKIP or SKIP_CLASSES.search(cls)
                or "b-sidebar__content__right" in cls or "copy-notice" in cls
                or node.attrs.get("id") == "qds-toc-menu"):
            self.stack[-1].children.append(node)
        # A skipped subtree is unattached. Void elements never swallow siblings.
        if tag not in self.VOID:
            self.stack.append(node)

    def handle_endtag(self, tag):
        for i in range(len(self.stack) - 1, 0, -1):
            if self.stack[i].tag == tag:
                del self.stack[i:]
                return

    def handle_data(self, data):
        self.stack[-1].children.append(re.sub(r"[\x00-\x04]", "", data))

    def _destination(self, href, image=False):
        # Keep navigation inside the current docset. Only local raster images
        # may be handed to the desktop viewer.
        path, _, fragment = href.strip().partition("#")
        path = unquote(path.split("?", 1)[0])
        if path.startswith("/") or re.search(r"[:\\#?\x00-\x1f]", path):
            return None
        target = posixpath.normpath(posixpath.join(posixpath.dirname(self.page), path)) if path else self.page
        if target.startswith("../") or target.split("/")[0] != self.page.split("/")[0]:
            return None
        if image:
            if self.base and target.lower().endswith((".png", ".jpg", ".jpeg", ".gif", ".webp")):
                full = resolve_local_path(self.base, target)
                if full and os.path.isfile(full):
                    return Path(full).as_uri()
            return None
        if not target.lower().endswith((".html", ".htm")):
            return None
        if target == self.page and fragment:
            return "#" + unquote(fragment)
        return target + ("#" + fragment if fragment else "")

    def _link(self, text, href, image=False):
        if not self.page or not href or not text.strip() or "\n" in text or "\x02" in text:
            return text
        dest = self._destination(href, image)
        if not dest:
            return text
        self.destinations.append(dest)
        return "\x02%d\x03%s\x04" % (len(self.destinations) - 1, text)

    # Keep source URLs out of the prose. Compute Neovim's byte columns only
    # after table formatting, whitespace normalization and code restoration.
    LINK = re.compile(r"\x02(\d+)\x03([^\x04]*)\x04")
    ANCHOR = re.compile(r"\x02a(\d+)\x03")

    def _locations(self, raw):
        lines = raw.split("\n")
        for row, line in enumerate(lines, 1):
            if "\x02" not in line:
                continue
            for match in self.ANCHOR.finditer(line):
                self.anchors.setdefault(self.ids[int(match[1])], row)
            line = self.ANCHOR.sub("", line)
            pos, col, parts = 0, 0, []
            for match in self.LINK.finditer(line):
                prefix, label = line[pos:match.start()], match[2]
                start = col + len(prefix.encode())
                col = start + len(label.encode())
                self.links.append([row, start, col, self.destinations[int(match[1])]])
                parts.extend((prefix, label))
                pos = match.end()
            lines[row - 1] = "".join(parts) + line[pos:]
        return "\n".join(lines)

    def _table(self, node):
        rows = []
        for group in node.elements("thead", "tbody", "tfoot", "tr"):
            for tr in ([group] if group.tag == "tr" else group.elements("tr")):
                cells = list(tr.elements("td", "th"))
                if cells:
                    rows.append(cells)
        caption = [self._render(c).strip() for c in node.elements("caption")]
        values = [[self._render(c).strip() for c in row] for row in rows]
        classes = (node.attrs.get("class") or "").split()
        out = list(caption)
        if "alignedsummary" in classes or "propsummary" in classes:
            # Qt splits return types and signatures into separate layout cells.
            for row in values:
                if "propsummary" in classes:
                    out.extend(v for v in row if v)
                else:
                    out.append("- " + " ".join(v for v in row if v).replace("\n", "\n  "))
        elif rows:
            # Only a genuine, rectangular header belongs in a Markdown table.
            width = len(rows[0])
            regular = (all(c.tag == "th" for c in rows[0])
                       and all(len(r) == width for r in rows)
                       and all((c.attrs.get(k) or "1").strip() == "1" for r in rows for c in r
                               for k in ("colspan", "rowspan"))
                       and not any("\n" in v or "\x00" in v for r in values for v in r))
            if regular and max(sum(len(self.LINK.sub(r"\2", c)) + 3 for c in r) for r in values) <= 76:
                values.insert(1, ["---"] * width)
                for row in values:
                    out.append("| " + " | ".join(c.replace("|", "\\|") for c in row) + " |")
            else:
                # Grouped headers (e.g. QApplication), wide descriptions and code
                # samples (QImage) need blocks that can wrap without losing cells.
                for cells, row in zip(rows, values):
                    if all(c.tag == "th" for c in cells):
                        out.append("**" + " · ".join(row) + "**")
                    elif any("\n" in v or "\x00" in v for v in row):
                        out.append("\n\n".join(v for v in row if v))
                    else:
                        out.append("- " + "  |  ".join(v for v in row if v))
        return "\n\n" + "\n".join(out) + "\n\n"

    def _render(self, node, pre=False):
        if isinstance(node, str):
            return node if pre else re.sub(r"\s+", " ", node)
        tag, attrs = node.tag, node.attrs
        if tag == "br":
            return "\n"
        if tag == "img":
            src = attrs.get("src") or ""
            label = attrs.get("alt") or attrs.get("title")
            if not label and not src.startswith("data:"):
                label = src.rsplit("/", 1)[-1]
            return self._link("[图 · " + label + "]", src, True) if label else ""
        if tag == "table":
            return self._table(node)
        if tag in ("ul", "ol"):
            items = []
            for i, child in enumerate(node.elements("li"), 1):
                prefix = "- " if tag == "ul" else str(i) + ". "
                items.append(prefix + self._render(child).strip().replace("\n", "\n" + " " * len(prefix)))
            return "\n\n" + "\n".join(items) + "\n\n"
        mark = ""
        if self.fragment and any(unquote(attrs.get(k) or "") == self.fragment for k in ("name", "id")):
            mark = self.MARK
        text = "".join(self._render(child, pre or tag == "pre") for child in node.children)
        if tag == "a" and not pre:
            text = self._link(text, attrs.get("href"))
        if tag == "pre":
            lang = next((s for s in (attrs.get("class") or "").split()
                         if s in {"cpp", "qml", "js", "xml", "python", "cmake", "json", "bash"}), "")
            fence = "`" * max([3] + [len(t) + 1 for t in re.findall(r"`+", text)])
            self.code.append(fence + lang + "\n" + text.strip("\n") + "\n" + fence)
            return "\n\n" + mark + "\x00%d\x00" % (len(self.code) - 1) + "\n\n"
        if tag in ("h1", "h2", "h3", "h4", "h5", "h6"):
            if self.page and attrs.get("id"):
                self.ids.append(unquote(attrs["id"]))
                mark += "\x02a%d\x03" % (len(self.ids) - 1)
            return "\n\n" + mark + "#" * int(tag[1]) + " " + text.strip() + "\n\n"
        if tag in self.BLOCK:
            return "\n\n" + mark + text.strip() + "\n\n"
        return mark + text

    def text(self):
        self.code = []
        self.links, self.anchors = [], {}
        self.destinations, self.ids = [], []
        raw = self._render(self.stack[0])
        # Normalize prose before restoring examples so indentation and empty
        # lines inside fenced code survive, including examples inside tables.
        raw = re.sub(r"[ \t]*\n(?:[ \t]*\n)+", "\n\n", raw).strip()
        raw = re.sub(r"\x00(\d+)\x00", lambda m: self.code[int(m[1])], raw)
        if self.MARK in raw:
            before, after = raw.split(self.MARK, 1)
            if not before.rsplit("\n", 1)[-1].strip():
                before = before.rstrip(" \t")
                after = after.lstrip()
            self.target_line = before.count("\n") + 1
            raw = (before + after).replace(self.MARK, "")
        return self._locations(raw.strip()) + "\n"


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


def render(docset_root, relpath, fetch_online=False, as_json=False):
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

    fragment = relpath.partition("#")[2]
    ex = QtDocExtractor(fragment, clean if as_json else "", base)
    ex.feed(html)
    ex.close()
    text = ex.text()
    if as_json:
        url = None
        if full.lower().endswith((".htm", ".html")):
            url = Path(full).resolve().as_uri()
            if fragment:
                url += "#" + quote(fragment, safe="/%")
        print(json.dumps({"text": text, "line": ex.target_line, "url": url, "path": clean,
                          "links": ex.links, "anchors": ex.anchors}, ensure_ascii=False))
    else:
        print(text, end="")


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
        render(sys.argv[2], sys.argv[3], fetch_online=fetch_online, as_json="--json" in sys.argv[4:])
    else:
        print("unknown command: %s" % cmd, file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
