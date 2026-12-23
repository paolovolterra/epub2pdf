#!/usr/bin/env bash
# EPUB/MOBI/AZW3 -> PDF from the shell, without Calibre.
# Default: pandoc >= 3.1.2 (~/.local/bin/pandoc) + typst  -> PDF bookmarks, table borders.
# Alternative: --html  -> pandoc + wkhtmltopdf (CSS in epub2pdf.css), no bookmarks.
# Usage: epub2pdf.sh [--html] <book.epub|.mobi|.azw|.azw3|.prc> <out.pdf> ["Title"]
#   EPUB2PDF_DEBUG=1 -> list diagrams, promoted titles, dropped links
set -euo pipefail
MODE=typst; [[ "${1:-}" == "--html" ]] && { MODE=html; shift; }
[[ $# -ge 2 ]] || { sed -n '2,6p' "$0" >&2; exit 1; }
[[ -f "$1" ]] || { echo "File not found: $1" >&2; exit 1; }
IN="$(realpath "$1")"; OUT="$(realpath -m "$2")"; TITLE="${3:-}"
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
PANDOC="${PANDOC:-$HOME/.local/bin/pandoc}"; [[ -x "$PANDOC" ]] || PANDOC=pandoc
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
MB=()
case "${IN,,}" in *.mobi|*.azw|*.azw3|*.prc)   # MOBI -> EPUB with mobitool, headings from the NCX index
  python3 "$HERE/mobi2epub.py" "$IN" "$W/book.epub"; IN="$W/book.epub"; MB=(-L "$HERE/epub2pdf_mobi.lua");;
esac
TT=(); [[ -n "$TITLE" ]] && TT=(--metadata title="$TITLE")
cd "$W"
if [[ $MODE == typst ]]; then
  "$PANDOC" "$IN" --toc --pdf-engine=typst --metadata-file="$HERE/epub2pdf_meta.yaml" \
    -H "$HERE/epub2pdf_style.typ" "${MB[@]}" -L "$HERE/epub2pdf_diagrams.lua" -L "$HERE/epub2pdf_links.lua" "${TT[@]}" --extract-media=media -o "$OUT"
else
  cp "$HERE/epub2pdf.css" s.css
  "$PANDOC" "$IN" -s --toc --toc-depth=2 --css s.css -L "$HERE/epub2pdf_diagrams.lua" -L "$HERE/epub2pdf_links.lua" "${TT[@]}" --extract-media=media -o book.html
  wkhtmltopdf -q --enable-local-file-access --disable-smart-shrinking --page-size A4 \
    -T 20mm -B 20mm -L 20mm -R 20mm --footer-center "[page]" --footer-font-size 8 \
    book.html "$OUT" 2>&1 | grep -v XDG_RUNTIME_DIR || true
fi
pdfinfo "$OUT" 2>/dev/null | grep -E "Pages|File size"
