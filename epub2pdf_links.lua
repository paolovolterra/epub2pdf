-- Link interni a etichette inesistenti (frequenti negli EPUB): typst li rifiuta con
-- "label ... does not exist in the document". Si tiene il testo e si toglie il link.
-- Il writer typst non emette label per gli identificatori dei Link (es. il rimando
-- di nota <a id="foot24" href="#rfoot24"> a cui punta il backlink della nota).
-- In typst si mette un'ancora #metadata(none)<id> prima del link (uno Span non basta:
-- la label seguente, es. il segnaposto di pagina <..._page-204>, la sovrascriverebbe);
-- negli altri formati l'identificatore passa a uno Span che avvolge il link.
function Pandoc(doc)
  local moved = 0
  doc = doc:walk({ Link = function(l)
    if l.identifier and l.identifier ~= "" then
      local id = l.identifier; l.identifier = ""; moved = moved + 1
      if FORMAT == "typst" then
        return { pandoc.RawInline("typst", "#metadata(none)<" .. id .. ">"), l }
      end
      return pandoc.Span({ l }, pandoc.Attr(id))
    end
  end })
  -- In typst anche gli Span con id diventano label in fila (<a/><b/> -> "a<x1><x2>b") e
  -- typst ne tiene una sola: frequente con le ancore vuote dell'indice analitico
  -- (<span id="idx-...-rs"/><span id="idx-...-re"/>). Ogni id di Span -> ancora metadata.
  if FORMAT == "typst" then
    doc = doc:walk({ Span = function(s)
      if s.identifier and s.identifier ~= "" then
        local id = s.identifier; s.identifier = ""; moved = moved + 1
        local out = { pandoc.RawInline("typst", "#metadata(none)<" .. id .. ">") }
        if #s.content > 0 then table.insert(out, s) end
        return out
      end
    end })
  end
  local ids = {}
  local function add(el) if el.identifier and el.identifier ~= "" then ids[el.identifier] = true end end
  local function raw(el)
    local id = el.format == "typst" and el.text:match("^#metadata%(none%)<(.+)>$")
    if id then ids[id] = true end
  end
  doc:walk({ Header = add, Div = add, Span = add, CodeBlock = add, Code = add,
             Table = add, Figure = add, Image = add, RawInline = raw })
  local dropped = 0
  doc = doc:walk({ Link = function(l)
    local t = l.target:match("^#(.+)$")
    if t and not ids[t] then dropped = dropped + 1; return l.content end
  end })
  if os.getenv("EPUB2PDF_DEBUG") then
    io.stderr:write("LINKS: " .. moved .. " id di Link trasformati in ancore, rimossi " .. dropped .. " link interni rotti\n")
  end
  return doc
end
