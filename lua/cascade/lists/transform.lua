---@module 'cascade.lists.transform'
--- Block / range list transforms: form rotation and A-Z sort.
---
--- Operates on a line range — either the contiguous list block at the cursor
--- (`block_range`) or an explicit visual selection. `rotate` advances every item
--- at the block's base indent through `lists.forms` (a form combines a marker
--- shape with optional checkbox presence), so e.g. `1.` -> `1. [ ]` -> `- [ ]`.
--- `sort` reorders item text (with its checkbox) alphabetically and renumbers,
--- counting on from the block's lowest number (its start, also when the items are
--- out of order); `reverse` does the same.
--- Items at a deeper indent are skipped so nested lists stay intact.

local letters = require("cascade.lists.letters")
local marker = require("cascade.lists.marker")
local shape = require("cascade.lists.shape")

local M = {}

---@class CascadeForm
---@field spec CascadeTypeSpec
---@field checkbox boolean # whether this form carries a `[ ]` checkbox

---@internal
--- Decode a form template, e.g. "1.", "1. [ ]", "- [ ]", "-".
---@param s string
---@return CascadeForm
local function parse_form(s)
  local checkbox = false
  local body = s:gsub("%s*%[%s?%]%s*$", "")
  if body ~= s then
    checkbox = true
  end
  body = vim.trim(body)
  return { spec = shape.spec_of(body), checkbox = checkbox }
end

---@internal
--- Decode every configured form once.
---@param forms string[]
---@return CascadeForm[]
local function parse_forms(forms)
  local out = {}
  for i = 1, #forms do
    out[i] = parse_form(forms[i])
  end
  return out
end

---@internal
--- Find the form index a marker currently has (shape + checkbox presence).
---@param m CascadeMarker
---@param parsed CascadeForm[]
---@return integer|nil
local function form_index(m, parsed)
  for i = 1, #parsed do
    local f = parsed[i]
    if shape.matches(m, f.spec) and ((m.checkbox ~= nil) == f.checkbox) then
      return i
    end
  end
  return nil
end

---@internal
--- Read a buffer line (0-based), or nil.
---@param bufnr integer
---@param r integer
---@return string|nil
local function line_at(bufnr, r)
  return vim.api.nvim_buf_get_lines(bufnr, r, r + 1, false)[1]
end

---@internal
--- The nearest marker row reachable from `row0` through list-continuation
--- content (see `cascade.lists.marker.is_continuation`) in either direction;
--- `row0` itself if it already is one. This is what lets `block_range` find
--- "the block at the cursor" per its own contract even when the cursor sits
--- on a wrapped continuation paragraph or a tolerated blank line rather than
--- on the marker line itself — every other block_range caller already
--- pre-checks its row is a marker before calling in, so this only widens
--- what a bare cursor position (`M.renumber`, `:Cascade renumber` with no
--- range) can resolve.
---@param bufnr integer
---@param row0 integer
---@param opts CascadeListOpts
---@param max_blank integer
---@return integer|nil
local function nearest_marker_row(bufnr, row0, opts, max_blank)
  local cur = line_at(bufnr, row0)
  if cur and marker.parse(cur, opts) then
    return row0
  end

  local up, ublanks = row0, 0
  while up - 1 >= 0 do
    local l = line_at(bufnr, up - 1)
    if l == nil then
      break
    end
    if marker.parse(l, opts) then
      return up - 1
    end
    local continues
    continues, ublanks = marker.is_continuation(l, ublanks, max_blank)
    if not continues then
      break
    end
    up = up - 1
  end

  local total = vim.api.nvim_buf_line_count(bufnr)
  local down, dblanks = row0, 0
  while down + 1 < total do
    local l = line_at(bufnr, down + 1)
    if l == nil then
      break
    end
    if marker.parse(l, opts) then
      return down + 1
    end
    local continues
    continues, dblanks = marker.is_continuation(l, dblanks, max_blank)
    if not continues then
      break
    end
    down = down + 1
  end

  return nil
end

--- The contiguous run of list-item lines containing `row0` (0-based,
--- inclusive), even when `row0` itself isn't a marker line — a wrapped
--- continuation paragraph or note under an item (or a blank line within
--- tolerance) resolves to the block it belongs to (see
--- `nearest_marker_row`). A non-marker, non-blank line extends the block
--- instead of ending it, regardless of its own indent; a run of more than
--- `lists.renumber.blank_break` consecutive blank lines still does —
--- matching `cascade.lists.renumber`'s block detection. `nil` when `row0`
--- isn't reachable from any marker this way (plain prose, or no list at
--- all).
---@param bufnr integer
---@param row0 integer
---@param opts CascadeListOpts
---@return integer|nil srow, integer|nil erow
function M.block_range(bufnr, row0, opts)
  local total = vim.api.nvim_buf_line_count(bufnr)
  local max_blank = marker.blank_run(opts)

  local anchor = nearest_marker_row(bufnr, row0, opts, max_blank)
  if not anchor then
    return nil, nil
  end

  local s, blanks = anchor, 0
  while s - 1 >= 0 do
    local l = line_at(bufnr, s - 1)
    if l == nil then
      break
    end
    local continues
    continues, blanks = marker.is_continuation(l, blanks, max_blank)
    if not continues then
      break
    end
    s = s - 1
  end

  local e = anchor
  blanks = 0
  while e + 1 < total do
    local l = line_at(bufnr, e + 1)
    if l == nil then
      break
    end
    local continues
    continues, blanks = marker.is_continuation(l, blanks, max_blank)
    if not continues then
      break
    end
    e = e + 1
  end
  return s, e
end

---@internal
--- The first parsed item (and its row) within `[srow, erow]`.
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param opts CascadeListOpts
---@return CascadeMarker|nil base, integer|nil row
local function first_item(bufnr, srow, erow, opts)
  for r = srow, erow do
    local l = line_at(bufnr, r)
    local m = l and marker.parse(l, opts)
    if m then
      return m, r
    end
  end
  return nil, nil
end

---@internal
--- Type spec describing the block's ordered marker (kind/delim/case).
---@param base CascadeMarker
---@return CascadeTypeSpec
local function base_spec(base)
  return {
    kind = base.kind,
    delim = base.delim,
    upper = base.marker == base.marker:upper() and base.marker ~= base.marker:lower(),
    bullet = base.marker,
    ref = base.marker,
  }
end

---@internal
--- Let the numbered forms carry the numbering of the list. `1.` stands for "a
--- numbered item": a list with another numbering (`c)`, `iv.`, `3)`) that has no
--- form of its own keeps it, instead of its value turning into a digit.
---@param parsed CascadeForm[] # changed in place
---@param base CascadeMarker
local function adopt_numbering(parsed, base)
  if base.kind == "unordered" then
    return
  end
  local own = base_spec(base)
  local numbered = nil ---@type CascadeTypeSpec|nil
  for i = 1, #parsed do
    local spec = parsed[i].spec
    if shape.matches(base, spec) then
      if spec.upper == own.upper then
        return -- a form of its own
      end
      numbered = spec -- the same but for the case
    elseif spec.kind ~= "unordered" then
      numbered = numbered or spec
    end
  end
  if not numbered then
    return
  end
  for i = 1, #parsed do
    local spec = parsed[i].spec
    if spec.kind == numbered.kind and spec.delim == numbered.delim and spec.upper == numbered.upper then
      parsed[i].spec = own
    end
  end
end

--- Rotate every base-indent item in `[srow, erow]` to the next/prev form. An
--- ordered list keeps its numbering, see `adopt_numbering`.
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param dir integer # 1 forward, -1 backward.
---@param opts CascadeListOpts
---@return boolean changed
function M.rotate(bufnr, srow, erow, dir, opts)
  local forms = opts.forms
  if type(forms) ~= "table" or #forms == 0 then
    return false
  end
  local parsed = parse_forms(forms)

  local _, first = first_item(bufnr, srow, erow, opts)
  if not first then
    return false
  end
  local base = letters.reader(bufnr, srow, erow, opts)(first)
  ---@cast base CascadeMarker
  local base_indent = #base.indent
  adopt_numbering(parsed, base)

  local cur = form_index(base, parsed)
  local target_idx
  if cur then
    target_idx = ((cur - 1 + dir) % #parsed) + 1
  else
    target_idx = dir >= 0 and 1 or #parsed
  end
  local target = parsed[target_idx]
  if base.kind == "digit" then
    target.spec.ref = base.marker
  end
  local states = opts.checkbox.states

  -- Rewrite the whole range in memory and commit once (same rationale as
  -- `cascade.lists.renumber.tree`/`cascade.lists.indent.shift_range`): a
  -- rotated block can span many items, and one `nvim_buf_set_lines` call is
  -- both cheaper and leaves the highlighter a single clean edit.
  local lines = vim.api.nvim_buf_get_lines(bufnr, srow, erow + 1, false)
  local out = {} ---@type string[]
  local changed = false
  -- A selection in the middle of an ordered list goes on from its first item's value (a digit, a
  -- letter or a roman numeral), so the result still follows the line above it; 1 when unordered.
  local counter = shape.value_of(base)
  for i = 1, #lines do
    local l = lines[i]
    local m = marker.parse(l, opts)
    if m and #m.indent == base_indent then
      local new_m = {
        indent = m.indent,
        kind = target.spec.kind,
        marker = shape.token_for(target.spec, counter),
        delim = target.spec.delim,
        sep = m.sep,
        text = m.text,
      }
      if target.checkbox then
        new_m.checkbox = m.checkbox or states[1]
      end
      local new = marker.render(new_m) .. (m.text or "")
      out[i] = new
      if new ~= l then
        changed = true
      end
      counter = counter + 1
    else
      out[i] = l
    end
  end
  if changed then
    vim.api.nvim_buf_set_lines(bufnr, srow, erow + 1, false, out)
  end
  return changed
end

---@internal
--- Collect the base-indent items in `[srow, erow]` together with their rows.
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param opts CascadeListOpts
---@return CascadeMarker|nil base, integer[] rows, CascadeMarker[] items, integer count
local function collect(bufnr, srow, erow, opts)
  local _, first = first_item(bufnr, srow, erow, opts)
  if not first then
    return nil, {}, {}, 0
  end
  local item_at = letters.reader(bufnr, srow, erow, opts)
  local base = item_at(first)
  ---@cast base CascadeMarker
  local base_indent = #base.indent
  local rows, items = {}, {}
  local k = 0
  for r = srow, erow do
    local m = item_at(r)
    if m and #m.indent == base_indent then
      k = k + 1
      rows[k] = r
      items[k] = m
    end
  end
  return base, rows, items, k
end

---@internal
--- The number the first item gets: the lowest one of the block. That is the
--- number it starts with, and it still is when the items were moved around
--- before (`3. 1. 2.` is a list from 1). A run that would leave the range of its
--- kind (past `z`, where the marker is no marker any more) starts at 1.
---@param base CascadeMarker
---@param items CascadeMarker[]
---@return integer
local function start_value(base, items)
  local start = shape.value_of(base)
  for i = 1, #items do
    if items[i].kind == base.kind then
      start = math.min(start, shape.value_of(items[i]))
    end
  end
  local last = start + #items - 1
  if (base.kind == "ascii" and last > 26) or (base.kind == "roman" and last > 3999) then
    return 1
  end
  return start
end

---@internal
--- Re-emit items following `order`, renumbering ordered markers by position,
--- from the number the block starts at. An item takes everything below it
--- along, up to the next item: nested items and wrapped lines belong to it, not
--- to the place it had. Blank lines before the next item, and what follows a
--- less indented item, stay where they are.
---@param bufnr integer
---@param base CascadeMarker
---@param rows integer[]
---@param items CascadeMarker[]
---@param order integer[]
---@param erow integer
---@param opts CascadeListOpts
---@return boolean changed
local function apply_order(bufnr, base, rows, items, order, erow, opts)
  local spec = base_spec(base)
  local start = start_value(base, items)
  -- One `nvim_buf_set_lines` over the whole span, see
  -- `cascade.lists.renumber.tree` for the reason.
  local first_row = rows[1]
  local old = vim.api.nvim_buf_get_lines(bufnr, first_row, erow + 1, false)

  local below, gaps = {}, {} ---@type string[][], string[][]
  for pos = 1, #rows do
    local from = rows[pos] - first_row + 2
    local to = (rows[pos + 1] or (erow + 1)) - first_row
    local last = from - 1
    for i = from, to do
      local m = marker.parse(old[i], opts)
      if m and #m.indent < #base.indent then
        break
      end
      if not marker.is_blank_line(old[i]) then
        last = i
      end
    end
    below[pos] = vim.list_slice(old, from, last)
    gaps[pos] = vim.list_slice(old, last + 1, to)
  end

  local out = {} ---@type string[]
  for pos = 1, #rows do
    local src = items[order[pos]]
    out[#out + 1] = marker.render({
      indent = base.indent,
      kind = base.kind,
      marker = shape.token_for(spec, start + pos - 1),
      delim = base.delim,
      sep = src.sep,
      checkbox = src.checkbox,
      text = src.text,
    }) .. (src.text or "")
    vim.list_extend(out, below[order[pos]])
    vim.list_extend(out, gaps[pos])
  end
  if vim.deep_equal(out, old) then
    return false
  end
  vim.api.nvim_buf_set_lines(bufnr, first_row, erow + 1, false, out)
  return true
end

---@class CascadeListPart
---@field rows integer[]
---@field items CascadeMarker[]
---@field erow integer # last row that belongs to it

---@internal
--- Reorder every list in `[srow, erow]` by itself. Items of another
--- `letters.group` (letters with another delimiter or case, digits next to
--- letters) are another list and are never mixed; bullets join the list they
--- stand in.
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param opts CascadeListOpts
---@param order_of fun(items: CascadeMarker[]): integer[]
---@return boolean changed
local function reorder(bufnr, srow, erow, opts, order_of)
  local _, rows, items, k = collect(bufnr, srow, erow, opts)
  local parts = {} ---@type CascadeListPart[]
  local group = nil ---@type string|nil
  for i = 1, k do
    local own = items[i].kind ~= "unordered" and letters.group(items[i]) or group
    if i == 1 or (group and own ~= group) then
      if i > 1 then
        parts[#parts].erow = rows[i] - 1
      end
      parts[#parts + 1] = { rows = {}, items = {}, erow = erow }
    end
    group = own
    local part = parts[#parts]
    part.rows[#part.rows + 1] = rows[i]
    part.items[#part.items + 1] = items[i]
  end

  local changed = false
  for _, part in ipairs(parts) do
    -- The rows of the other parts stay valid: no line is added or removed.
    if #part.items > 1 and apply_order(bufnr, part.items[1], part.rows, part.items, order_of(part.items), part.erow, opts) then
      changed = true
    end
  end
  return changed
end

--- Sort base-indent items in `[srow, erow]` by text; renumber ordered markers.
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param dir integer # 1 ascending (A-Z), -1 descending.
---@param opts CascadeListOpts
---@return boolean changed
function M.sort(bufnr, srow, erow, dir, opts)
  return reorder(bufnr, srow, erow, opts, function(items)
    local order = {}
    for i = 1, #items do
      order[i] = i
    end
    table.sort(order, function(a, b)
      local ta, tb = (items[a].text or ""):lower(), (items[b].text or ""):lower()
      if ta == tb then
        return a < b -- stable
      end
      if dir < 0 then
        return ta > tb
      end
      return ta < tb
    end)
    return order
  end)
end

--- Reverse the order of base-indent items in `[srow, erow]`; renumber.
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param _dir integer # unused (kept for a uniform transform signature).
---@param opts CascadeListOpts
---@return boolean changed
function M.reverse(bufnr, srow, erow, _dir, opts)
  return reorder(bufnr, srow, erow, opts, function(items)
    local order = {}
    for i = 1, #items do
      order[i] = #items - i + 1
    end
    return order
  end)
end

--- Remove checkboxes from base-indent items in `[srow, erow]` (markers kept).
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param _dir integer # unused (kept for a uniform transform signature).
---@param opts CascadeListOpts
---@return boolean changed
function M.strip(bufnr, srow, erow, _dir, opts)
  local base, rows, items, k = collect(bufnr, srow, erow, opts)
  if not base or k < 1 then
    return false
  end
  -- Same batching rationale as `apply_order`: one `nvim_buf_set_lines` call
  -- spanning the first to the last touched row instead of one per item.
  local first_row, last_row = rows[1], rows[k]
  local out = vim.api.nvim_buf_get_lines(bufnr, first_row, last_row + 1, false)
  local changed = false
  for i = 1, k do
    local m = items[i]
    if m.checkbox ~= nil then
      m.checkbox = nil
      local new = marker.render(m) .. (m.text or "")
      local idx = rows[i] - first_row + 1
      if new ~= out[idx] then
        out[idx] = new
        changed = true
      end
    end
  end
  if changed then
    vim.api.nvim_buf_set_lines(bufnr, first_row, last_row + 1, false, out)
  end
  return changed
end

return M
