#!/usr/bin/env python3
"""Convert an EPUB, MOBI or AZW3 e-book to PDF, without Calibre.

One program for Windows, Linux and macOS (standard library only).
Default: pandoc >= 3.1.2 + Typst -> PDF bookmarks, table borders.
--html:  pandoc + wkhtmltopdf    -> lighter PDF, no bookmarks.
Set EPUB2PDF_DEBUG=1 to list diagrams, promoted titles and dropped links.
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
MOBI = {".mobi", ".azw", ".azw3", ".prc"}


def find_tool(name, hint):
    """Path of an external program: environment variable (e.g. PANDOC), PATH, ~/.local/bin."""
    local = Path.home() / ".local" / "bin" / name
    override = os.environ.get(name.upper())
    if override:
        path = shutil.which(override)
    elif name == "pandoc" and shutil.which(str(local)):  # same precedence as epub2pdf.sh
        path = str(local)
    else:
        path = shutil.which(name) or shutil.which(str(local))
    if not path:
        sys.exit(f"{name} not found: {hint}")
    return path


def run(cmd, cwd):
    code = subprocess.run([str(c) for c in cmd], cwd=cwd).returncode
    if code:
        sys.exit(f"{Path(str(cmd[0])).stem} failed (exit code {code})")


def has_drm(epub):
    with zipfile.ZipFile(epub) as z:
        names = set(z.namelist())
    return bool(names & {"META-INF/encryption.xml", "META-INF/rights.xml"})


def convert(source, target, title=None, html=False):
    pandoc = find_tool("pandoc", "https://pandoc.org/installing.html")
    if html:
        engine = find_tool("wkhtmltopdf", "https://wkhtmltopdf.org/")
    else:
        engine = find_tool("typst", "https://github.com/typst/typst/releases")
    with tempfile.TemporaryDirectory(prefix="epub2pdf-") as tmp:
        work = Path(tmp)
        # Plain names inside the work folder: accents and spaces in the user's paths
        # never reach pandoc, the Lua filters or the PDF engine.
        book, pdf = work / "book.epub", work / "out.pdf"
        mobi = source.suffix.lower() in MOBI
        if mobi:
            run([sys.executable, HERE / "mobi2epub.py", source, book], work)
        else:
            shutil.copyfile(source, book)
        if not zipfile.is_zipfile(book):
            sys.exit(f"Not a valid EPUB: {source}")
        if has_drm(book):
            print("Warning: encryption.xml/rights.xml found, the book may be DRM-protected", file=sys.stderr)

        cmd = [pandoc, book.name, "--toc", "--extract-media=media"]
        if title:
            cmd += ["--metadata", f"title={title}"]
        if mobi and not html:
            cmd += ["-L", HERE / "epub2pdf_mobi.lua"]
        cmd += ["-L", HERE / "epub2pdf_diagrams.lua", "-L", HERE / "epub2pdf_links.lua"]
        if html:
            shutil.copyfile(HERE / "epub2pdf.css", work / "s.css")
            run(cmd + ["-s", "--toc-depth=2", "--css", "s.css", "-o", "book.html"], work)
            # wkhtmltopdf may return an error for a missing resource and still write a good PDF
            subprocess.run([engine, "-q", "--enable-local-file-access", "--disable-smart-shrinking",
                            "--page-size", "A4", "-T", "20mm", "-B", "20mm", "-L", "20mm", "-R", "20mm",
                            "--footer-center", "[page]", "--footer-font-size", "8", "book.html", pdf.name], cwd=work)
        else:
            # Two explicit steps: image paths stay relative to the work folder on every system
            run(cmd + ["-s", "-t", "typst", f"--metadata-file={HERE / 'epub2pdf_meta.yaml'}",
                       "-H", HERE / "epub2pdf_style.typ", "-o", "book.typ"], work)
            run([engine, "compile", "--root", ".", "book.typ", pdf.name], work)
        if not pdf.is_file() or pdf.stat().st_size == 0:
            sys.exit("No PDF was produced")
        target.parent.mkdir(parents=True, exist_ok=True)
        try:
            shutil.copyfile(pdf, target)
        except PermissionError:
            sys.exit(f"Cannot write {target}: is it open in a PDF reader?")
    print(f"{target} ({target.stat().st_size / 1e6:.1f} MB)")


def main(argv=None):
    for stream in (sys.stdout, sys.stderr):  # Windows consoles may not use UTF-8
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="replace")
    ap = argparse.ArgumentParser(prog="epub2pdf", description="Convert an EPUB, MOBI or AZW3 e-book to PDF.")
    ap.add_argument("book", type=Path, help="input .epub, .mobi, .azw, .azw3 or .prc (DRM-free)")
    ap.add_argument("pdf", type=Path, nargs="?", help="output file (default: book name, current folder)")
    ap.add_argument("title", nargs="?", help="overrides the title in the book metadata")
    ap.add_argument("--html", action="store_true", help="use wkhtmltopdf instead of Typst (no bookmarks)")
    a = ap.parse_args(argv)
    if not a.book.is_file():
        sys.exit(f"File not found: {a.book}")
    source = a.book.resolve()
    target = (a.pdf or Path(a.book.stem + ".pdf")).resolve()
    if source == target:
        sys.exit("Input and output are the same file")
    convert(source, target, a.title, a.html)


if __name__ == "__main__":
    main()
