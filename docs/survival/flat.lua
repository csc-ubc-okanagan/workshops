-- flat.lua: reshape the slide deck into a web page like the other workshop pages.
-- Used only by the md_document output; the revealjs slides never see it.

-- Drop speaker notes; keep styled boxes (intro-box, aside-box) so their CSS
-- applies; unwrap every other div (e.g. .columns) so its contents render as
-- normal markdown on the website.
function Div(el)
  if el.classes:includes("notes") then
    return {}
  end
  if el.classes:includes("intro-box") or el.classes:includes("aside-box") then
    return el
  end
  return el.content
end

-- Pandoc strips markdown="1" from raw <details> tags, so add it back here:
-- it tells Jekyll (kramdown) to render the Markdown inside these boxes,
-- for this page only.
function RawBlock(el)
  if el.format == "html" then
    el.text = el.text:gsub('<details class="([^"]*)">', '<details class="%1" markdown="1">')
  end
  return el
end

-- Jekyll's Markdown converter (kramdown) only treats $$...$$ as math, and it
-- mangles underscores and backslashes inside single-dollar math. So write
-- inline math as $$...$$ too; kramdown then hands it to MathJax untouched.
function Math(el)
  if el.mathtype == "InlineMath" then
    return pandoc.RawInline("markdown", "$$" .. el.text .. "$$")
  end
end

-- Slide separators (---) become nothing instead of horizontal lines.
function HorizontalRule()
  return {}
end

-- Slide titles (#) become sections (##) under the page title.
function Header(el)
  el.level = el.level + 1
  return el
end

-- Put the YAML title at the top of the page as the single H1.
function Pandoc(doc)
  if doc.meta.title then
    table.insert(doc.blocks, 1,
      pandoc.Header(1, pandoc.utils.stringify(doc.meta.title)))
  end
  return doc
end