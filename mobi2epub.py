#!/usr/bin/env python3
"""MOBI/AZW/AZW3 -> EPUB for epub2pdf: mobitool (libmobi) + heading reconstruction.

Usage: mobi2epub.py <file.mobi> <out.epub>
MOBI 6 has no <h1>: headings are plain paragraphs with <font size>. For each entry of the NCX
index, the paragraph after the anchor becomes <hN> when its text matches; otherwise an
<hN class="mobi-nav"> is inserted (with Typst: bookmark only, invisible).
<mbp:pagebreak/> -> <div class="mobi-pb">. Files that already have headings (KF8) keep them.
"""
import html, os, re, shutil, subprocess, sys, tempfile, zipfile
import xml.etree.ElementTree as ET

NCX = "{http://www.daisy.org/z3986/2005/ncx/}"


def norm(s):
    s = html.unescape(re.sub(r"<[^>]+>", "", s))
    return re.sub(r"\W+", "", s).lower()


def voci(ncx):
    def giro(nodo, liv):
        for p in nodo.findall(NCX + "navPoint"):
            t = p.find(f"{NCX}navLabel/{NCX}text")
            c = p.find(NCX + "content")
            if t is not None and t.text and c is not None:
                f, _, a = c.get("src", "").partition("#")
                yield liv, " ".join(t.text.split()), os.path.basename(f), a
            yield from giro(p, min(liv + 1, 6))
    nav = ET.fromstring(ncx).find(NCX + "navMap")
    return list(giro(nav, 1)) if nav is not None else []


def titoli(doc, elenco):
    """Apply the NCX entries to an HTML document; return (doc, promoted, inserted)."""
    modifiche, promossi, inseriti = [], 0, 0
    for liv, testo, a in elenco:
        m = re.search(r'<a id="%s"\s*(?:/>|>\s*</a>)' % re.escape(a), doc) if a else None
        if not m:
            continue
        trovato = None
        for i, p in enumerate(re.finditer(r"<p\b[^>]*>(.*?)</p>", doc[m.end():m.end() + 6000], re.S)):
            if i > 3:
                break
            if norm(p[1]) == norm(testo) and norm(testo):
                trovato = p
                break
        if trovato:
            dentro = re.sub(r"</?(?:font|blockquote|div|center|p)\b[^>]*>", "", trovato[1]).strip()
            modifiche.append((m.end() + trovato.start(), m.end() + trovato.end(), f"<h{liv}>{dentro}</h{liv}>"))
            promossi += 1
        else:
            modifiche.append((m.end(), m.end(), f'<h{liv} class="mobi-nav">{html.escape(testo)}</h{liv}>'))
            inseriti += 1
    visti = set()
    for i, f, nuovo in sorted(modifiche, reverse=True):
        if (i, f) in visti and f > i:
            continue  # two entries on the same paragraph
        visti.add((i, f))
        doc = doc[:i] + nuovo + doc[f:]
    return doc, promossi, inseriti


def main(src, out):
    if not shutil.which("mobitool"):
        sys.exit("mobitool not found: install libmobi (Debian/Ubuntu: sudo apt install libmobi-tools)")
    with tempfile.TemporaryDirectory() as w:
        r = subprocess.run(["mobitool", "-e", "-o", w, src], capture_output=True, text=True, errors="replace")
        epub = [f for f in os.listdir(w) if f.endswith(".epub")]
        if r.returncode or not epub:
            sys.exit("mobitool could not convert the file (DRM or invalid format?):\n" + (r.stdout + r.stderr)[-800:])
        with zipfile.ZipFile(os.path.join(w, epub[0])) as z:
            files = [(i.filename, z.read(i)) for i in z.infolist()]
    ncx = next((d for n, d in files if n.endswith(".ncx")), None)
    elenco = voci(ncx) if ncx else []
    pr = ins = 0
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for n, d in files:
            if n.endswith((".html", ".xhtml")):
                t = d.decode("utf-8", "replace")
                if not re.search(r"<h[1-6]\b", t):
                    base = os.path.basename(n)
                    t, a, b = titoli(t, [(l, x, k) for l, x, f, k in elenco if f == base])
                    pr += a; ins += b
                t = re.sub(r"<mbp:pagebreak\b[^>]*?(?:/>|>\s*</mbp:pagebreak>|>)", '<div class="mobi-pb"></div>', t)
                d = t.encode()
            elif n.endswith(".opf"):  # date without time
                d = re.sub(rb"(<dc:date\b[^>]*>\d{4}-\d\d-\d\d)T[^<]*", rb"\1", d)
            z.writestr(n, d, zipfile.ZIP_STORED if n == "mimetype" else zipfile.ZIP_DEFLATED)
    if os.getenv("EPUB2PDF_DEBUG"):
        print(f"MOBI: {len(elenco)} NCX entries, {pr} headings promoted, {ins} bookmarks inserted", file=sys.stderr)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
