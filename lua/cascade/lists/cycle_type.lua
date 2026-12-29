---@module 'cascade.lists.cycle_type'
--- Cycle one item's marker shape through `lists.cycle`.
---
--- Rotates a single list item between configured marker templates, e.g.
--- `-` -> `*` -> `+` -> `1.` -> `a)` -> `I.`. Ordered targets carry the item's
--- current sequence value when possible (else start at 1); checkbox and text are
--- preserved. Shape decoding lives in `cascade.lists.shape`. Dot-repeatable via
--- the central operatorfunc helper.

local letters = require("cascade.lists.letters")
local marker = require("cascade.lists.marker")
local notify = require("lib.nvim.notify").create("[cascade]")
local renumber = require("cascade.lists.renumber")
local shape = require("cascade.lists.shape")
local transform = require("cascade.lists.transform")

local M = {}

---@internal
--- Whether letters written for `spec` are capitals: as in the nearest sibling
--- of that shape, so `C)` comes back as `C)` into "A) B)". The template
--- decides without one, or when `cycle` has both cases.
---@param ctx CascadeContext
---@param opts CascadeListOpts
---@param indent string
---@param spec CascadeTypeSpec
---@return boolean
local function upper_for(ctx, opts, indent, spec)
  if spec.kind ~= "ascii" and spec.kind ~= "roman" then
    return spec.upper
  end
  for _, tpl in ipairs(opts.cycle) do
    local other = shape.spec_of(tpl)
    if other.kind == spec.kind and other.delim == spec.delim and other.upper ~= spec.upper then
      return spec.upper
    end
  end
  local first, last = transform.block_range(ctx.bufnr, ctx.row0, opts)
  if not first or not last then
    return spec.upper
  end
  local item_at = letters.reader(ctx.bufnr, ctx.row0, ctx.row0, opts)
  for _, scan in ipairs({ { ctx.row0 - 1, first, -1 }, { ctx.row0 + 1, last, 1 } }) do
    for r = scan[1], scan[2], scan[3] do
      local m = item_at(r)
      if m and #m.indent < #indent then
        break
      end
      if m and #m.indent == #indent and shape.matches(m, spec) then
        return m.marker == m.marker:upper()
      end
    end
  end
  return spec.upper
end

--- Cycle the marker type on the cursor line forward (dir 1) or backward (-1).
---@param ctx CascadeContext
---@param opts CascadeListOpts
---@param dir integer
---@return boolean handled
function M.cycle(ctx, opts, dir)
  local cycle = opts.cycle
  if type(cycle) ~= "table" or #cycle == 0 then
    return false
  end
  -- The `c)` of "a) b) c)" is a letter, which the line alone does not tell.
  local m = letters.parse_row(ctx.bufnr, ctx.row0, opts)
  if not m then
    return false
  end

  local idx
  for i = 1, #cycle do
    if shape.matches(m, shape.spec_of(cycle[i])) then
      idx = i
      break
    end
  end
  if not idx then
    idx = 1 -- current shape not in cycle; jump to the first entry
  end

  local nxt = ((idx - 1 + dir) % #cycle) + 1
  local spec = shape.spec_of(cycle[nxt])
  spec.upper = upper_for(ctx, opts, m.indent, spec)
  local value = shape.value_of(m)

  local new_m = {
    indent = m.indent,
    kind = spec.kind,
    marker = shape.token_for(spec, value),
    delim = spec.delim,
    sep = m.sep,
    checkbox = m.checkbox,
    text = m.text,
  }
  local new = marker.render(new_m) .. (m.text or "")
  if new == ctx.line then
    return false
  end
  vim.api.nvim_buf_set_lines(ctx.bufnr, ctx.row0, ctx.row0 + 1, false, { new })
  if renumber.at(opts, "edit") and spec.kind ~= "unordered" then
    local ok, err = pcall(renumber.run, ctx.bufnr, ctx.row0, opts, spec.kind)
    if not ok then
      notify.warn("renumber failed: " .. tostring(err))
    end
  end
  return true
end

return M
