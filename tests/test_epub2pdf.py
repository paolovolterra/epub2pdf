"""End-to-end tests on a small EPUB written here, so no third-party book is needed.

Requires pandoc, typst and pypdf. Run: python -m unittest discover -s tests -v
"""
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import zipfile
import zlib
from pathlib import Path

from pypdf import PdfReader

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import mobi2epub  # noqa: E402

CSS = """.t0 { text-indent: 0em } .t1 { text-indent: 4em } .t2 { text-indent: 2em }
.sub { font-weight: bold; font-size: 1.3em }"""
CH1 = """<h1 id="c1">Perché è così</h1>
<p>Accented text: città, naïve, Ελλάδα. A note<a id="rfn1" href="#fn1">1</a>.</p>
<p class="t1">Root</p><p class="t2">/ \\</p><p class="t0">Left Right</p><p class="t2">| |</p>
<p>A sentence that closes the diagram and is long enough to be ordinary text in the book.</p>
<table><tr><th>Name</th><th>Value</th></tr><tr><td>alpha</td><td>42</td></tr></table>
<p><img src="dot.png" alt="dot"/></p><hr/>
<p>Index anchors<span id="x1"></span><span id="x2"></span> in a row.</p>
<p><a id="fn1" href="#rfn1">1</a> Footnote text.</p>"""
CH2 = """<h1 id="c2">Second chapter</h1><h2 id="s1">A section</h2>
<p><a href="ch1.xhtml#x1">one</a>, <a href="ch1.xhtml#x2">two</a>, <a href="#missing">broken link</a>.</p>
<p class="sub">Styled subtitle</p><p>Closing words.</p>"""


def png():
    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))
    head = struct.pack(">IIBBBBB", 8, 8, 8, 2, 0, 0, 0)
    rows = (b"\0" + b"\x00\x7a\x53" * 8) * 8
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


def write_epub(path, ch1="ch1.xhtml", ch2=CH2):
    link = ch1.replace(" ", "%20")
    page = ('<?xml version="1.0" encoding="utf-8"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>t</title>'
            '<link rel="stylesheet" type="text/css" href="s.css"/></head><body>{}</body></html>')
    opf = """<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="i">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="i">test</dc:identifier>
<dc:title>Test book</dc:title><dc:language>en</dc:language></metadata><manifest>
<item id="a" href="CH1NAME" media-type="application/xhtml+xml"/><item id="b" href="ch2.xhtml" media-type="application/xhtml+xml"/>
<item id="c" href="s.css" media-type="text/css"/><item id="d" href="dot.png" media-type="image/png"/></manifest>
<spine><itemref idref="a"/><itemref idref="b"/></spine></package>""".replace("CH1NAME", ch1)
    box = """<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
<rootfiles><rootfile full-path="O/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>"""
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("mimetype", "application/epub+zip")
        for name, data in (("META-INF/container.xml", box), ("O/content.opf", opf), ("O/s.css", CSS),
                           ("O/" + ch1, page.format(CH1.replace('href="#', f'href="{link}#'))),
                           ("O/ch2.xhtml", page.format(ch2.replace("ch1.xhtml", link))), ("O/dot.png", png())):
            z.writestr(name, data)


def titles(outline):
    for item in outline:
        if isinstance(item, list):
            yield from titles(item)
        else:
            yield item.title


class Convert(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)

    def call(self, *args, program=None, **env):
        cmd = program or [sys.executable, str(ROOT / "epub2pdf.py")]
        return subprocess.run([*cmd, *map(str, args)], cwd=self.dir, capture_output=True, text=True,
                              encoding="utf-8", errors="replace", env={**os.environ, **env})

    def check_pdf(self, path):
        pdf = PdfReader(path)
        text = "\n".join(p.extract_text() for p in pdf.pages)
        found = list(titles(pdf.outline))
        for t in ("Perché è così", "Second chapter", "A section", "Styled subtitle"):
            self.assertIn(t, found)
        for t in ("città", "alpha", "42", "broken link", "Left Right"):
            self.assertIn(t, text)
        self.assertTrue(any(p.images for p in pdf.pages), "image missing")

    def test_epub_with_spaces_and_accents_in_the_path(self):
        folder = self.dir / "I miei libri è"
        folder.mkdir()
        write_epub(folder / "libro di città.epub")
        out = folder / "sub" / "risultato è.pdf"
        r = self.call(folder / "libro di città.epub", out, EPUB2PDF_DEBUG="1")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.check_pdf(out)
        self.assertIn("DIAGRAM (rientri EPUB)", r.stderr)

    def test_default_output_name(self):
        write_epub(self.dir / "book.epub")
        r = self.call("book.epub")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.check_pdf(self.dir / "book.pdf")

    def test_spaces_in_internal_file_names(self):
        write_epub(self.dir / "book.epub", ch1="01 - Chapter.xhtml")
        r = self.call("book.epub", EPUB2PDF_DEBUG="1")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.check_pdf(self.dir / "book.pdf")

    def test_anchors_inside_headings(self):
        ch2 = CH2.replace('<h1 id="c2">', '<h1><span id="t1"></span><a id="t2"></a>')
        ch2 += '<p><a href="#t1">Jump one</a>, <a href="#t2">jump two</a>.</p>'
        write_epub(self.dir / "book.epub", ch2=ch2)
        r = self.call("book.epub", EPUB2PDF_DEBUG="1")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.check_pdf(self.dir / "book.pdf")
        self.assertIn("rimossi 1 link", r.stderr)  # only the deliberately broken one

    @unittest.skipUnless(os.name == "nt", "Windows only")
    def test_windows_launcher(self):
        write_epub(self.dir / "my book.epub")
        r = self.call("my book.epub", program=[str(ROOT / "epub2pdf.cmd")])
        self.assertEqual(r.returncode, 0, r.stderr)
        self.check_pdf(self.dir / "my book.pdf")
        self.assertNotEqual(self.call("missing.epub", program=[str(ROOT / "epub2pdf.cmd")]).returncode, 0)

    @unittest.skipUnless(shutil.which("wkhtmltopdf"), "wkhtmltopdf not installed")
    def test_html_backend(self):
        write_epub(self.dir / "book.epub")
        r = self.call("--html", "book.epub", "h.pdf")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("alpha", "".join(p.extract_text() for p in PdfReader(self.dir / "h.pdf").pages))

    def test_errors(self):
        self.assertIn("File not found", self.call("missing.epub").stderr)
        (self.dir / "bad.epub").write_text("not a book")
        r = self.call("bad.epub")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("Not a valid EPUB", r.stderr)
        self.assertFalse((self.dir / "bad.pdf").exists())
        write_epub(self.dir / "book.epub")
        self.assertIn("pandoc not found", self.call("book.epub", PANDOC="no-such-program").stderr)

    def test_bad_mobi(self):
        (self.dir / "bad.mobi").write_text("not a book")
        r = self.call("bad.mobi")
        self.assertNotEqual(r.returncode, 0)
        self.assertRegex(r.stderr, "mobitool (not found|could not convert)")


class MobiHeadings(unittest.TestCase):
    def test_heading_wrapped_in_blockquote(self):
        doc = '<a id="1"></a><p><blockquote><font size="5">One</font></blockquote></p><a id="2"></a><p>text</p>'
        out, promoted, inserted = mobi2epub.titoli(doc, [(1, "One", "1"), (1, "Two", "2")])
        self.assertIn("<h1>One</h1>", out)
        self.assertIn('<h1 class="mobi-nav">Two</h1>', out)
        self.assertEqual((promoted, inserted), (1, 1))


if __name__ == "__main__":
    unittest.main()
