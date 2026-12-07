# epub2pdf

Convert an EPUB to PDF from the command line, without Calibre.

- Works **only on DRM-free EPUBs**.
- Adds an **initial table of contents** (TOC).
- Two backends: **Typst** (default, with PDF bookmarks) or **HTML** via wkhtmltopdf.

## Requirements

- [pandoc](https://pandoc.org/) ≥ 3.1.2 (tested with 3.14)
- [Typst](https://typst.app/) 0.14.x (default backend)
- [wkhtmltopdf](https://wkhtmltopdf.org/) (only for `--html`)
- `pdfinfo` (poppler-utils) — optional, prints page count and file size at the end

## Usage

```bash
epub2pdf.sh [--html] <book.epub> <out.pdf> ["Title"]
```

`Title` is optional: when given it overrides the title in the EPUB metadata.

```bash
# Typst backend (default) — PDF with bookmarks and table borders
epub2pdf.sh book.epub book.pdf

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
- **HTML backend**: pandoc produces an intermediate HTML page, then
  wkhtmltopdf renders it to PDF (no bookmarks).

## Files

- `epub2pdf_meta.yaml` — page and typography settings (A4, 11 pt, DejaVu Serif, margins).
- `epub2pdf_style.typ` — Typst styling: table borders and header shading, code size, `divider` redefinition.
- `epub2pdf_diagrams.lua` — restores original indentation of ASCII diagrams from the EPUB CSS; promotes bold subtitle paragraphs to H2.
- `epub2pdf_links.lua` — drops internal links pointing to missing labels (common in EPUBs).
- `epub2pdf.css` — stylesheet for the `--html` backend.

## Notes

- DRM-protected EPUBs cannot be converted.
- pandoc 3.14 emits `#divider()` but Typst < 0.15 defines `divider` as content,
  so the style file redefines it — otherwise compilation fails with
  "expected function, found content".
- Typst rejects links to missing labels ("label … does not exist") — frequent
  in commercial EPUBs.
- wkhtmltopdf 0.12.6 from Ubuntu (unpatched Qt) does not create bookmarks.
- Typst PDFs are about 3× larger than wkhtmltopdf ones (images are not recompressed).
