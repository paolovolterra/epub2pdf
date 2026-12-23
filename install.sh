#!/usr/bin/env bash
# Install epub2pdf as a Linux command (script + support files + symlink).
# Usage: ./install.sh [PREFIX]     (default PREFIX=$HOME/.local)
set -euo pipefail
PREFIX="${1:-$HOME/.local}"
BIN="$PREFIX/bin"
SHARE="$PREFIX/share/epub2pdf"
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$BIN" "$SHARE"
install -m 755 "$HERE/epub2pdf.sh" "$SHARE/epub2pdf.sh"
install -m 644 "$HERE/epub2pdf_meta.yaml" "$SHARE/"
install -m 644 "$HERE/epub2pdf_style.typ" "$SHARE/"
install -m 644 "$HERE/epub2pdf_diagrams.lua" "$SHARE/"
install -m 644 "$HERE/epub2pdf_links.lua" "$SHARE/"
install -m 644 "$HERE/epub2pdf_mobi.lua" "$SHARE/"
install -m 644 "$HERE/mobi2epub.py" "$SHARE/"
install -m 644 "$HERE/epub2pdf.css" "$SHARE/"
ln -sf "$SHARE/epub2pdf.sh" "$BIN/epub2pdf"
echo "Installed in $BIN/epub2pdf (support files in $SHARE)."
echo "Make sure $BIN is on your PATH."
