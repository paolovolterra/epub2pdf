-- Only for files that went through mobi2epub.py.
-- Top-level Div.mobi-pb -> page break (Typst forbids it inside containers: dropped there).
-- Header.mobi-nav -> invisible heading, present only in the TOC and in the bookmarks.
if FORMAT ~= "typst" then return {} end
local function is(b, c) return b.classes and b.classes:includes(c) end
function Pandoc(doc)
  for i, b in ipairs(doc.blocks) do
    if b.t == "Div" and is(b, "mobi-pb") then
      doc.blocks[i] = pandoc.RawBlock("typst", "#pagebreak(weak: true)")
    end
  end
  return doc:walk({
    Div = function(d) if is(d, "mobi-pb") then return {} end end,
    Header = function(h)
      if is(h, "mobi-nav") then
        local t = pandoc.utils.stringify(h):gsub('[\\"]', "\\%0")
        return pandoc.RawBlock("typst", "#block(sticky: true, height: 0pt, above: 0pt, below: 0pt, hide(heading(level: " .. h.level .. ', "' .. t .. '")))')
      end
    end,
  })
end
