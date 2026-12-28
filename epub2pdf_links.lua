-- Link interni a etichette inesistenti (frequenti negli EPUB): typst li rifiuta con
-- "label ... does not exist in the document". Si tiene il testo e si toglie il link.
-- Il writer typst non emette label per gli identificatori dei Link (es. il rimando
-- di nota <a id="foot24" href="#rfoot24"> a cui punta il backlink della nota).
-- In typst si mette un'ancora #metadata(none)<id> prima del link (uno Span non basta:
-- la label seguente, es. il segnaposto di pagina <..._page-204>, la sovrascriverebbe);
-- negli altri formati l'identificatore passa a uno Span che avvolge il link.
-- Gli id possono contenere spazi (pandoc li ricava dai nomi dei file interni, es.
-- "01 - Epilogo.html"): <id> non li ammette, #label("id") accetta qualsiasi stringa.
local ids = {}
-- Il writer typst decodifica i %XX nel bersaglio dei link ma non negli id
-- ("03%20-%20Introduzione.html_fn-4-4"): in typst si decodificano anche gli id.
local function decode(s)
  if FORMAT ~= "typst" then return s end
  return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
local function anchor(id)
  id = decode(id)
  ids[id] = true
  local q = id:gsub("\\", "\\\\"):gsub('"', '\\"')
  return pandoc.RawInline("typst", '#metadata(none)#label("' .. q .. '")')
end

function Pandoc(doc)
  local moved = 0
  -- Id dentro un titolo (<h1><a id="_Toc1"/>...): un'ancora nel titolo verrebbe ricopiata
  -- dall'indice (--toc) e typst rifiuta i link ("label ... occurs multiple times").
  -- Si tolgono dal titolo e i link che vi puntano vanno all'etichetta del titolo.
  local alias, nh = {}, 0
  if FORMAT == "typst" then
    doc = doc:walk({ Header = function(h)
      local inner = {}
      local function take(el)
        if el.identifier and el.identifier ~= "" then
          table.insert(inner, decode(el.identifier)); el.identifier = ""; return el
        end
      end
      local content = h.content:walk({ Span = take, Link = take })
      if #inner == 0 then return end
      h.content = content
      if h.identifier == "" then nh = nh + 1; h.identifier = "epub2pdf-titolo-" .. nh end
      for _, id in ipairs(inner) do alias[id] = decode(h.identifier); moved = moved + 1 end
      return h
    end })
    doc = doc:walk({ Link = function(l)
      local t = l.target:match("^#(.+)$")
      if t and alias[decode(t)] then l.target = "#" .. alias[decode(t)]; return l end
    end })
  end
  doc = doc:walk({ Link = function(l)
    if l.identifier and l.identifier ~= "" then
      local id = l.identifier; l.identifier = ""; moved = moved + 1
      if FORMAT == "typst" then
        return { anchor(id), l }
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
        local out = { anchor(id) }
        if #s.content > 0 then table.insert(out, s) end
        return out
      end
    end })
  end
  local function add(el)
    if el.identifier and el.identifier ~= "" then
      local id = decode(el.identifier); ids[id] = true
      if id ~= el.identifier then el.identifier = id; return el end
    end
  end
  doc = doc:walk({ Header = add, Div = add, Span = add, CodeBlock = add, Code = add,
             Table = add, Figure = add, Image = add })
  local dropped = 0
  doc = doc:walk({ Link = function(l)
    local t = l.target:match("^#(.+)$")
    if t and not ids[decode(t)] then dropped = dropped + 1; return l.content end
  end })
  if os.getenv("EPUB2PDF_DEBUG") then
    io.stderr:write("LINKS: " .. moved .. " id di Link trasformati in ancore, rimossi " .. dropped .. " link interni rotti\n")
  end
  return doc
end
