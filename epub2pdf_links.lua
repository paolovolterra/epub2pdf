-- Link interni a etichette inesistenti (frequenti negli EPUB): typst li rifiuta con
-- "label ... does not exist in the document". Si tiene il testo e si toglie il link.
function Pandoc(doc)
  local ids = {}
  local function add(el) if el.identifier and el.identifier ~= "" then ids[el.identifier] = true end end
  doc:walk({ Header = add, Div = add, Span = add, CodeBlock = add, Code = add,
             Table = add, Figure = add, Image = add, Link = add })
  local dropped = 0
  doc = doc:walk({ Link = function(l)
    local t = l.target:match("^#(.+)$")
    if t and not ids[t] then dropped = dropped + 1; return l.content end
  end })
  if os.getenv("EPUB2PDF_DEBUG") then io.stderr:write("LINKS: rimossi " .. dropped .. " link interni rotti\n") end
  return doc
end
