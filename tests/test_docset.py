"""Run with python -B tests/test_docset.py (no Qt installation required)."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from docset import QtDocExtractor


def render(html, fragment=""):
    parser = QtDocExtractor(fragment) if fragment else QtDocExtractor()
    parser.feed(html)
    parser.close()
    return parser.text()


class DocsetTest(unittest.TestCase):
    def test_grouped_table(self):
        text = render("""<table><thead><tr><th colspan="2">Functions</th></tr></thead>
          <tbody><tr><td>Events</td><td>exec(), processEvents()</td></tr>
          <tr><td>System</td><td>setFont()</td></tr></tbody></table>""")
        for part in ("Functions", "Events ", "exec(), processEvents()", "System", "setFont()"):
            self.assertEqual(text.count(part), 1)

    def test_signature_and_summary(self):
        text = render("""<h3><span>QString</span> QString::arg(<span>int</span> <i>n</i>)</h3>
          <table class="alignedsummary"><tr><td>int</td><td>size()</td></tr>
          <tr><td>bool</td><td>isEmpty()</td></tr></table>""")
        self.assertIn("QString QString::arg(int n)", text)
        self.assertIn("int size()", text)
        self.assertNotIn("| ---", text)

    def test_table_code_and_images(self):
        text = render("""<table><tr><th colspan="2">32-bit</th></tr><tr>
          <td><img alt="Pixel grid" src="images/grid.png"></td>
          <td><div><pre class="cpp prettyprint"><code><span>if</span> (x &lt; 2) {

    f();
}</code></pre></div></td></tr></table>""")
        self.assertIn("Pixel grid", text)
        self.assertIn("```cpp\nif (x < 2) {\n\n    f();\n}\n```", text)

    def test_nested_tables_lists_and_chrome(self):
        text = render("""<div id="qds-toc-menu">On this page</div><img class="lang-icon">
          <ul><li><p>Visible</p></li></ul>
          <table><tr><td>Left<table><tr><td>Inner</td></tr></table></td><td>Right</td></tr></table>
          <aside class="b-sidebar__content__right">Contents</aside>""")
        self.assertIn("- Visible", text)
        for value in ("Left", "Inner", "Right"):
            self.assertIn(value, text)
        self.assertNotIn("On this page", text)
        self.assertNotIn("Contents", text)

    def test_regular_table(self):
        text = render("<table><tr><th>Flag</th><th>Value</th></tr>"
                      "<tr><td>A | B</td><td>3</td></tr></table>")
        self.assertIn("| Flag | Value |\n| --- | --- |\n| A \\| B | 3 |", text)

    def test_navigation_preserves_text_and_byte_columns(self):
        html = """<p>查看 <a href="qstring.html#size">长度</a> / <a href="#details">细节</a></p>
            <h2 id="details">Detailed Description</h2>
            <table class="alignedsummary"><tr><td>void</td><td><a href="qobject.html#move">move</a>()</td></tr></table>
            <pre><a href="qstring.html">QString</a> name;</pre>"""
        parser = QtDocExtractor(page="doc.qt.io/qt-6/qobject.html")
        parser.feed(html)
        parser.close()
        text = parser.text()
        self.assertEqual(text, render(html))
        lines = text.splitlines()
        self.assertEqual(lines[parser.anchors["details"] - 1], "## Detailed Description")
        actual = [(lines[r-1].encode()[a:b].decode(), path) for r, a, b, path in parser.links]
        self.assertEqual(actual, [("长度", "doc.qt.io/qt-6/qstring.html#size"),
                                  ("细节", "#details"), ("move", "#move")])

    def test_ignore_non_document_links(self):
        parser = QtDocExtractor(page="doc.qt.io/qt-6/qobject.html")
        for href in ("https://example.org/a.html", "//example.org/x.html", "file:///test.html",
                     "../../outside.html", "%2e%2e/%2e%2e/test.html", "tool.exe", "javascript:alert(1)"):
            parser.feed('<a href="' + href + '">label</a>')
        self.assertEqual(parser.text().count("label"), 7)
        self.assertEqual(parser.links, [])

    def test_exact_dash_anchor(self):
        parser = QtDocExtractor("//apple_ref/Function/size")
        parser.feed('<h3>QString::size_type</h3><a name="//apple_ref/Function/size"></a>'
                    '<h3 id="size">qsizetype QString::size()</h3><p>Text</p>')
        parser.close()
        lines = parser.text().splitlines()
        self.assertIn("QString::size()", lines[parser.target_line - 1])


if __name__ == "__main__":
    unittest.main()
