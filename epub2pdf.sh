#!/usr/bin/env bash
# EPUB -> PDF solo da bash, senza Calibre.
# Default: pandoc >= 3.1.2 (~/.local/bin/pandoc) + typst  -> segnalibri PDF, tabelle con bordi.
# Alternativa: --html  -> pandoc + wkhtmltopdf (CSS in epub2pdf.css), senza segnalibri.
# Uso: PY/epub2pdf.sh [--html] <file.epub> <out.pdf> ["Titolo"]
set -euo pipefail
MODE=typst; [[ "${1:-}" == "--html" ]] && { MODE=html; shift; }
IN="$(realpath "$1")"; OUT="$(realpath -m "$2")"; TITLE="${3:-}"
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
PANDOC="${PANDOC:-$HOME/.local/bin/pandoc}"; [[ -x "$PANDOC" ]] || PANDOC=pandoc
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
TT=(); [[ -n "$TITLE" ]] && TT=(--metadata title="$TITLE")
cd "$W"
if [[ $MODE == typst ]]; then
  "$PANDOC" "$IN" --toc --pdf-engine=typst --metadata-file="$HERE/epub2pdf_meta.yaml" \
    -H "$HERE/epub2pdf_style.typ" -L "$HERE/epub2pdf_diagrams.lua" -L "$HERE/epub2pdf_links.lua" "${TT[@]}" --extract-media=media -o "$OUT"
else
  cp "$HERE/epub2pdf.css" s.css
  "$PANDOC" "$IN" -s --toc --toc-depth=2 --css s.css -L "$HERE/epub2pdf_diagrams.lua" -L "$HERE/epub2pdf_links.lua" "${TT[@]}" --extract-media=media -o book.html
  wkhtmltopdf -q --enable-local-file-access --disable-smart-shrinking --page-size A4 \
    -T 20mm -B 20mm -L 20mm -R 20mm --footer-center "[page]" --footer-font-size 8 \
    book.html "$OUT" 2>&1 | grep -v XDG_RUNTIME_DIR || true
fi
pdfinfo "$OUT" 2>/dev/null | grep -E "Pages|File size"
