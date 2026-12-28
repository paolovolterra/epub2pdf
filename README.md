# epub2pdf

Convert an EPUB, MOBI or AZW3 e-book to PDF from the command line, without Calibre.

- Reads EPUB and, since 1.2.0, MOBI, AZW, AZW3 and PRC.
- Adds an initial table of contents (TOC).
- Preserves ASCII-diagram indentation read from the EPUB CSS.
- Styled tables (borders, shaded header) and code blocks.
- Tolerates broken internal links (common in commercial EPUBs).
- Two backends: Typst (default, PDF bookmarks) or HTML via wkhtmltopdf.

Note: works only on DRM-free files.

## Versions and news

**Next version (branch `python-port`): native Windows support**

- `epub2pdf.py`, one Python program for Windows, Linux and macOS, with the `epub2pdf.cmd` launcher.
- Automatic tests on the three systems.

**1.2.2 — 28 December 2026: anchors inside headings**

- Fixed the Typst error "label … occurs multiple times" on EPUBs whose headings
  contain anchors that are link targets (e.g. `<h1><a id="_Toc1"></a>Chapter</h1>`).

**1.2.1 — 26 December 2026: spaces in internal file names**

- Fixed the Typst errors "unclosed label" and "label … does not exist" on EPUBs
  whose internal files have spaces in their names (e.g. `01 - Epilogue.html`).

**1.2.0 — 23 December 2026: MOBI and AZW3 support**

- New input formats: `.mobi`, `.azw`, `.azw3`, `.prc`, converted through `mobitool` (libmobi).
- MOBI 6 files carry no real headings: they are rebuilt from the book's own
  index, so the PDF gets a table of contents and bookmarks.
- Page breaks of the original MOBI are kept (Typst backend and `--html`).
- Clear messages for missing arguments, missing files and unreadable MOBI files.

**1.1.0 — 20 December 2026: footnotes and book indexes**

- Fixed the Typst error "label … does not exist" on footnote back-links and on
  the links of back-of-book indexes.

**1.0.0 — 7 December 2026: first public release**

- EPUB to PDF with table of contents, bookmarks, styled tables and ASCII diagrams;
  Typst and wkhtmltopdf backends; install script; MIT license.

## Requirements

- [pandoc](https://pandoc.org/) ≥ 3.1.2 (tested with 3.14)
- [Typst](https://typst.app/) 0.14.x (default backend)
- [wkhtmltopdf](https://wkhtmltopdf.org/) (only for `--html`)
- `mobitool` from [libmobi](https://github.com/bfabiszewski/libmobi) and Python 3 (only for MOBI/AZW/AZW3;
  Debian/Ubuntu: `sudo apt install libmobi-tools`)
- `pdfinfo` (poppler-utils) — optional, prints page count and file size at the end

## Install

Tested on Linux. On macOS install GNU coreutils (`brew install coreutils`) for
`readlink -f` and `realpath -m`.

### Windows (Python version)

`epub2pdf.py` is a port of the Bash script that runs natively on Windows, Linux
and macOS; it needs Python 3.9 or later and no extra Python packages.

1. Install [Python](https://www.python.org/downloads/), [pandoc](https://pandoc.org/installing.html)
   ≥ 3.1.2 and [Typst](https://github.com/typst/typst/releases) 0.14.x, all on your `PATH`.
2. Download this repository and keep its files together.
3. From PowerShell or `cmd`, in that folder:

```bat
.\epub2pdf.cmd "C:\Books\my book.epub" "C:\Books\my book.pdf"
```

Without the second argument the PDF goes to the current folder. Add the folder to
`PATH` to call `epub2pdf` from anywhere. On Linux and macOS: `python3 epub2pdf.py book.epub`.

- EPUB conversion is tested automatically on Windows, Linux and macOS.
- MOBI and AZW3 also need `mobitool`, for which libmobi publishes no ready-made
  Windows program: on Windows convert them to EPUB first, or use
  [WSL](https://learn.microsoft.com/windows/wsl/install) (not tested).
- If the DejaVu Serif font is not installed, Typst uses its built-in serif font.

For the Bash script there are two options.

### Run directly

```bash
chmod +x epub2pdf.sh
./epub2pdf.sh book.epub book.pdf
```

The script must stay in the same directory as its support files.

### Install as a command

```bash
./install.sh                 # installs to ~/.local (bin + share/epub2pdf)
epub2pdf book.epub book.pdf  # once ~/.local/bin is on your PATH
```

`install.sh [PREFIX]` installs the script and its support files under `PREFIX`
and links the `epub2pdf` command into `PREFIX/bin`. The command follows the
symlink, so it works from anywhere.

## Usage

```bash
epub2pdf.sh [--html] <book.epub|.mobi|.azw|.azw3|.prc> <out.pdf> ["Title"]
```

`Title` is optional: when given it overrides the title in the book metadata.

```bash
# Typst backend (default) — PDF with bookmarks and table borders
epub2pdf.sh book.epub book.pdf

# MOBI or AZW3 input
epub2pdf.sh book.mobi book.pdf

# Custom output path and title
epub2pdf.sh book.epub out/book.pdf "My Book"

# HTML backend — lighter PDF, no bookmarks
epub2pdf.sh --html book.epub book.pdf

# Debug: lists ASCII diagrams, promoted subtitles, dropped links
EPUB2PDF_DEBUG=1 epub2pdf.sh book.epub book.pdf
```

## How it works

- **Typst backend**: pandoc converts the EPUB with `--toc` (table of contents)
  and the Typst PDF engine, using `--extract-media` to pull out images.
- **MOBI/AZW3 input**: `mobitool` turns the file into an EPUB, `mobi2epub.py` rebuilds
  headings and page breaks, then the conversion continues as for any EPUB.
- **HTML backend**: pandoc produces an intermediate HTML page, then
  wkhtmltopdf renders it to PDF (no bookmarks).

## Files

- `epub2pdf.sh` — the converter.
- `epub2pdf.py` — the converter in Python, for Windows, Linux and macOS.
- `epub2pdf.cmd` — Windows launcher for `epub2pdf.py`.
- `epub2pdf_meta.yaml` — page and typography settings (A4, 11 pt, DejaVu Serif, margins).
- `epub2pdf_style.typ` — Typst styling: table borders and header shading, code size, `divider` redefinition.
- `epub2pdf_diagrams.lua` — restores original indentation of ASCII diagrams from the EPUB CSS; promotes bold subtitle paragraphs to H2.
- `epub2pdf_links.lua` — drops internal links pointing to missing labels (common in EPUBs);
  in the Typst backend turns the ids of links (footnote references) and spans
  (index anchors) into `#metadata(none)#label("id")` anchors, so back-links and index links resolve.
- `mobi2epub.py` — MOBI/AZW/AZW3 to EPUB: headings from the NCX index, page breaks.
- `epub2pdf_mobi.lua` — page breaks and bookmark-only headings of MOBI files (Typst backend).
- `epub2pdf.css` — stylesheet for the `--html` backend.
- `install.sh` — installs the command and its support files.

## Notes

- DRM-protected files cannot be converted.
- MOBI 6 font sizes and centring are not preserved.
- Headings made only of an image produce an empty bookmark.
- pandoc 3.14 emits `#divider()` but Typst < 0.15 defines `divider` as content,
  so the style file redefines it — otherwise compilation fails with
  "expected function, found content".
- Typst rejects links to missing labels ("label … does not exist") — frequent
  in commercial EPUBs.
- pandoc's Typst writer emits no label for a link's id (`<a id="fn1" href="#rfn1">`),
  so footnote back-links fail; and consecutive empty anchors, typical of
  back-of-book indexes (`<span id="a"/><span id="b"/>`), become adjacent labels
  (`text<a><b>`) of which Typst keeps only one. Both are rewritten as
  `#metadata(none)#label("id")` anchors.
- pandoc builds ids from the internal file names: `<id>` does not accept spaces,
  `#label("id")` does; and the Typst writer decodes `%20` in link targets but not
  in ids, so the filter decodes the ids too.
- wkhtmltopdf 0.12.6 from Ubuntu (unpatched Qt) does not create bookmarks.
- Typst PDFs are about 3× larger than wkhtmltopdf ones (images are not recompressed).

## Roadmap

Possible future features (not implemented yet):

- DRM detection — block early on `encryption.xml` / `rights.xml` with a clear message.
- Default output name — `<title>.pdf` next to the book when no output is given.
- Configurable TOC depth (`--toc-depth N`).
- Dependency check (`--check`).
- Page-number footer in the Typst backend.
- Configurable margins, font and paper size from the CLI.
- Cover extraction (`--cover`).
- Batch conversion (multiple books in one run).
- PDF compression (ghostscript) to shrink the ~3× larger Typst output.
- `epub2md` — Markdown extraction instead of PDF.

## License

[MIT](LICENSE) © 2026 Paolo Volterra
