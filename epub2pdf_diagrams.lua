-- Diagrammi ASCII negli EPUB.
-- Molti EPUB (esportati da Word/InDesign) disegnano alberi e schemi come paragrafi corti,
-- uno per riga, posizionati con `text-indent` nel CSS: pandoc perde il rientro e il disegno
-- si disfa. Questo filtro:
--   1. riconosce le sequenze di >= 3 righe corte che contengono >= 2 righe-connettore (| / \ + -);
--   2. rilegge l'EPUB (pandoc.zip) e recupera il text-indent originale di ogni riga;
--   3. le impagina in monospaziato, ciascuna col suo rientro originale.
-- Se il rientro non si trova (input non EPUB, testo non riconosciuto) ripiega su una
-- centratura riga per riga (alberi "+-- etichetta" allineati a sinistra).
-- Inoltre: paragrafi usati come sottotitoli (classe CSS in grassetto e font-size >= 1.2em,
-- testo <= 120 caratteri) diventano titoli di livello 2, così entrano in indice e segnalibri.
-- EPUB2PDF_DEBUG=1 elenca su stderr i diagrammi e i sottotitoli trovati.

local MAXLEN = 70
local DEBUG = os.getenv("EPUB2PDF_DEBUG")
local NBSP = "\u{00A0}"

local function norm(s)
  return (s:gsub(NBSP, " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end
local function txt(b) return pandoc.utils.stringify(b) end
local function is_short(b)
  if b.t ~= "Para" and b.t ~= "Plain" then return false end
  local s = norm(txt(b))
  return utf8.len(s) and utf8.len(s) <= MAXLEN and not s:match("[%.:;]$")
end
local function is_connector(b)
  local s = norm(txt(b)):gsub("%s", "")
  return #s > 0 and not s:match("[%w]") and s:match("[|/\\%-%+v%^<>_=~]")
end

---------------------------------------------------------------- rientri dall'EPUB
local PARAS -- lista ordinata {n = testo normalizzato, ind = "18.5%" | "3.85em" | nil}
local HEADS = {} -- testi normalizzati dei paragrafi-sottotitolo

local function decode(s)
  s = s:gsub("<[^>]*>", "")
  s = s:gsub("&#x(%x+);", function(h) return utf8.char(tonumber(h, 16)) end)
  s = s:gsub("&#(%d+);", function(d) return utf8.char(tonumber(d)) end)
  local ent = { nbsp = NBSP, lt = "<", gt = ">", quot = '"', apos = "'", amp = "&" }
  return (s:gsub("&(%a+);", function(e) return ent[e] or ("&" .. e .. ";") end))
end

local function load_epub()
  if PARAS then return PARAS end
  PARAS = {}
  local input = PANDOC_STATE.input_files[1]
  if not input or not input:lower():match("%.epub$") then return PARAS end
  local fh = io.open(input, "rb"); if not fh then return PARAS end
  local ok, arch = pcall(pandoc.zip.Archive, fh:read("a")); fh:close()
  if not ok then return PARAS end
  local files, css, big = {}, {}, {}
  for _, e in ipairs(arch.entries) do files[e.path] = e end
  -- CSS: classe -> text-indent
  for path, e in pairs(files) do
    if path:match("%.css$") then
      for cls, body in e:contents():gmatch("%.([%w_%-]+)%s*{([^}]*)}") do
        local ti = body:match("text%-indent%s*:%s*([%d%.%-]+%a*%%?)")
        if ti then css[cls] = ti end
        local fs = tonumber(body:match("font%-size%s*:%s*([%d%.]+)em") or "")
        if fs and fs >= 1.2 and body:match("font%-weight%s*:%s*bold") then big[cls] = true end
      end
    end
  end
  -- ordine di lettura dallo spine dell'OPF
  local opfpath
  for path in pairs(files) do if path:match("%.opf$") then opfpath = path end end
  if not opfpath then return PARAS end
  local opf = files[opfpath]:contents()
  local base = opfpath:match("^(.*/)") or ""
  local href = {}
  for item in opf:gmatch("<item%s[^>]*>") do
    local id, h = item:match('id="([^"]*)"'), item:match('href="([^"]*)"')
    if id and h then href[id] = h end
  end
  for idref in opf:gmatch('<itemref[^>]-idref="([^"]*)"') do
    local e = href[idref] and files[base .. href[idref]]
    if e then
      for attrs, inner in e:contents():gmatch("<p(%s[^>]*)>(.-)</p>") do
        local ind = attrs:match('style="[^"]*text%-indent%s*:%s*([%d%.%-]+%a*%%?)')
        if not ind then
          for cls in (attrs:match('class="([^"]*)"') or ""):gmatch("%S+") do
            ind = ind or css[cls]
          end
        end
        local n = norm(decode(inner))
        PARAS[#PARAS + 1] = { n = n, ind = ind }
        for cls in (attrs:match('class="([^"]*)"') or ""):gmatch("%S+") do
          if big[cls] and not inner:match("<a%s[^>]*href") and n ~= "" and utf8.len(n) and utf8.len(n) <= 120 then HEADS[n] = true end
        end
      end
    end
  end
  return PARAS
end

local function find_indents(lines)
  local P, n = load_epub(), #lines
  local want = {}
  for i, l in ipairs(lines) do want[i] = norm(l) end
  for k = 1, #P - n + 1 do
    local hit = true
    for i = 1, n do if P[k + i - 1].n ~= want[i] then hit = false; break end end
    if hit then
      local ind = {}
      for i = 1, n do ind[i] = P[k + i - 1].ind or "0pt" end
      return ind
    end
  end
end

---------------------------------------------------------------- impaginazione
local function is_tree(lines)
  for _, l in ipairs(lines) do
    if l:gsub(NBSP, " "):match("^%s*[+|`\\]%-%-%s+%w") then return true end
  end
  return false
end
local function tstr(l) return '"' .. l:gsub('\\', '\\\\'):gsub('"', '\\"') .. '"' end
local function hesc(l) return (l:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function typ_len(v) return (v:gsub("^%-?0+%a*$", "0pt"):gsub("px$", "pt")) end

local function render(lines, fmt)
  local ind = find_indents(lines)
  local how = ind and "rientri EPUB" or (is_tree(lines) and "ripiego: albero" or "ripiego: centrato")
  if DEBUG then
    io.stderr:write("DIAGRAM (" .. how .. "):\n")
    for i, l in ipairs(lines) do io.stderr:write(string.format("  %-8s %s\n", ind and ind[i] or "", l)) end
  end
  if fmt:match("typst") then
    local head = '#block(breakable: false, width: 100%, inset: (y: 0.5em))[\n' ..
      '#set text(font: "DejaVu Sans Mono", size: 7.5pt)\n#set par(justify: false)\n'
    if ind then
      local rows = {}
      for i, l in ipairs(lines) do
        rows[i] = '#block(width: 100%, height: 1.3em, spacing: 0pt, inset: (left: ' .. typ_len(ind[i]) .. '))[#' .. tstr(l) .. ']'
      end
      return pandoc.RawBlock("typst", head .. table.concat(rows, "\n") .. "\n]")
    end
    local parts = {}
    for i, l in ipairs(lines) do parts[i] = tstr(l) end
    return pandoc.RawBlock("typst", head ..
      '#align(center)[#box[#align(' .. (is_tree(lines) and 'left' or 'center') .. ')[' ..
      '#(' .. table.concat(parts, ", ") .. ',).join(linebreak())]]]\n]')
  else
    local st = 'margin:0;font-family:monospace;font-size:8pt;line-height:1.3;white-space:pre;'
    local rows = {}
    for i, l in ipairs(lines) do
      local pos = ind and ('padding-left:' .. ind[i]) or (is_tree(lines) and 'padding-left:10%' or 'text-align:center')
      rows[i] = '<p style="' .. st .. pos .. '">' .. hesc(l) .. '</p>'
    end
    return pandoc.RawBlock("html", '<div style="margin:0.8em 0">' .. table.concat(rows, "\n") .. '</div>')
  end
end

local function promote_heads(blocks)
  load_epub()
  if next(HEADS) == nil then return blocks end
  local out, cnt = {}, 0
  for _, b in ipairs(blocks) do
    local has_link = false
    if b.t == "Para" or b.t == "Plain" then
      b:walk({ Link = function() has_link = true end })  -- voci dell'indice interno: restano testo
    end
    if (b.t == "Para" or b.t == "Plain") and not has_link and HEADS[norm(txt(b))] then
      out[#out + 1] = pandoc.Header(2, b.content); cnt = cnt + 1
      if DEBUG then io.stderr:write("  H2 " .. norm(txt(b)) .. "\n") end
    else
      out[#out + 1] = b
    end
  end
  if DEBUG and cnt > 0 then io.stderr:write("HEADS: " .. cnt .. " paragrafi promossi a titolo\n") end
  return out
end

function Blocks(blocks)
  blocks = promote_heads(blocks)
  local out, i, n = {}, 1, #blocks
  while i <= n do
    local j = i
    while j <= n and is_short(blocks[j]) do j = j + 1 end
    local run, conn = {}, 0
    for k = i, j - 1 do
      run[#run + 1] = txt(blocks[k])
      if is_connector(blocks[k]) then conn = conn + 1 end
    end
    if j - i >= 3 and conn >= 2 then
      out[#out + 1] = render(run, FORMAT)
      i = j
    else
      if j == i then j = i + 1 end
      for k = i, j - 1 do out[#out + 1] = blocks[k] end
      i = j
    end
  end
  return out
end
