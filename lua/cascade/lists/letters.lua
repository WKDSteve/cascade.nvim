---@module 'cascade.lists.letters'
--- Letters or Roman numerals? One rule for a marker that can be both.
---
--- `c d i l m v x` are letters and Roman numerals. `marker.parse` sees one line
--- and takes the first kind of `lists.types`, so the `c)` of a lettered list
--- alone reads as Roman 100. The siblings tell which one it is, and everything
--- that works on more than one line (renumber, shift, sort, reverse,
--- continue) asks here instead of having a rule of its own.
---
--- Siblings are the items of one indent up to a less indented item or a real
--- break. Those with the same delimiter and the same case decide together:
---
---   1. The first marker that can only be one kind: `h) i)` are letters,
---      `i) ii)` are Roman numerals.
---   2. Otherwise two neighbours that follow each other in the alphabet, in
---      either direction and with room for one deleted item: `c) d)`, `v) x)`.
---      No two single letters follow each other as Roman numerals (`v` to `x`
---      are five steps), so nothing speaks against it.
---   3. Otherwise the order of `lists.types`: a single `c)`.
---
--- What decides on its own also counts on its own: see `M.group`.

local alpha = require("cascade.lists.alpha")
local marker = require("cascade.lists.marker")
local roman = require("cascade.lists.roman")

local M = {}

---@internal
--- Delimiter and case of a letter marker.
---@param m CascadeMarker
---@return string
local function look(m)
  return m.delim .. (m.marker == m.marker:upper() and "A" or "a")
end

--- What an ordered item counts together with. A list goes on as long as this
--- stays the same from one item of its level to the next; the `V.` in
--- "a) b) V." and the `a)` in "1. a) 2." are lists of their own and keep their
--- number. Digits are one group whatever their delimiter (`1. 2) 3.`).
---@param m CascadeMarker # read with the kind of its list
---@return string
function M.group(m)
  if m.kind == "ascii" or m.kind == "roman" then
    return m.kind .. look(m)
  end
  return m.kind
end

---@internal
--- Whether both letter kinds are enabled, i.e. whether there is a choice.
---@param opts CascadeListOpts
---@return boolean
local function ambiguous(opts)
  return vim.tbl_contains(opts.types, "ascii") and vim.tbl_contains(opts.types, "roman")
end

---@internal
--- The kind of markers that belong together (rules 1 and 2), nil when open.
---@param tokens string[]
---@return CascadeMarkerKind|nil
local function decide(tokens)
  for i = 1, #tokens do
    if #tokens[i] > 1 then
      return "roman"
    elseif not roman.to_int(tokens[i]) then
      return "ascii"
    end
  end
  for i = 2, #tokens do
    local step = math.abs(alpha.to_int(tokens[i]) - alpha.to_int(tokens[i - 1]))
    if step == 1 or step == 2 then
      return "ascii"
    end
  end
  return nil
end

---@class CascadeLetterItem
---@field index integer # its line
---@field group string  # delimiter and case

---@class CascadeLetterRun
---@field items CascadeLetterItem[]
---@field tokens table<string, string[]> # markers per group

---@internal
--- Write the kind of every item of a finished run into `out`.
---@param run CascadeLetterRun
---@param out table<integer, CascadeMarkerKind>
local function settle(run, out)
  local kind_of = {} ---@type table<string, CascadeMarkerKind>
  for group, tokens in pairs(run.tokens) do
    kind_of[group] = decide(tokens)
  end
  for _, item in ipairs(run.items) do
    out[item.index] = kind_of[item.group]
  end
end

--- The kind to prefer for each of `lines` (`prefer_kind` of `marker.parse`),
--- nil for a line where the order of `lists.types` decides.
---@param lines string[]
---@param opts CascadeListOpts
---@return table<integer, CascadeMarkerKind>
function M.prefer(lines, opts)
  local out = {} ---@type table<integer, CascadeMarkerKind>
  if not ambiguous(opts) then
    return out
  end
  local max_blank = marker.blank_run(opts)
  local runs = {} ---@type table<integer, CascadeLetterRun>
  --- Finish the runs deeper than `width`.
  ---@param width integer
  local function close(width)
    for w, run in pairs(runs) do
      if w > width then
        settle(run, out)
        runs[w] = nil
      end
    end
  end

  local blanks = 0
  for i = 1, #lines do
    local m = marker.parse(lines[i], opts)
    if not m then
      local continues
      continues, blanks = marker.is_continuation(lines[i], blanks, max_blank)
      if not continues then
        close(-1)
      end
    else
      blanks = 0
      local w = #m.indent
      close(w)
      if m.kind == "ascii" or m.kind == "roman" then
        local group = look(m)
        local run = runs[w] or { items = {}, tokens = {} }
        runs[w] = run
        run.items[#run.items + 1] = { index = i, group = group }
        run.tokens[group] = run.tokens[group] or {}
        table.insert(run.tokens[group], m.marker)
      end
    end
  end
  close(-1)
  return out
end

--- A parser for the buffer rows around `[srow, erow]` (0-based, inclusive) that
--- knows the kinds of the whole list, also when the range is a part of it. It
--- reads the buffer as it is now: ask for a new one after an edit.
---@param bufnr integer
---@param srow integer
---@param erow integer
---@param opts CascadeListOpts
---@return fun(row0: integer): CascadeMarker|nil parse
function M.reader(bufnr, srow, erow, opts)
  local function line_at(r)
    return r >= 0 and vim.api.nvim_buf_get_lines(bufnr, r, r + 1, false)[1] or nil
  end
  local first, prefer = srow, {} ---@type integer, table<integer, CascadeMarkerKind>
  if ambiguous(opts) then
    local max_blank = marker.blank_run(opts)
    --- The last row of the list from `row` on in direction `dir`.
    local function edge(row, dir)
      local blanks = 0
      while true do
        local l = line_at(row + dir)
        local continues = false
        if l then
          continues, blanks = marker.is_continuation(l, blanks, max_blank)
        end
        if not continues then
          return row
        end
        row = row + dir
      end
    end
    first = edge(srow, -1)
    prefer = M.prefer(vim.api.nvim_buf_get_lines(bufnr, first, edge(erow, 1) + 1, false), opts)
  end
  return function(row0)
    local l = line_at(row0)
    return l and marker.parse(l, opts, prefer[row0 - first + 1]) or nil
  end
end

--- The marker of one row, read with the kind of its list.
---@param bufnr integer
---@param row0 integer
---@param opts CascadeListOpts
---@return CascadeMarker|nil
function M.parse_row(bufnr, row0, opts)
  local l = vim.api.nvim_buf_get_lines(bufnr, row0, row0 + 1, false)[1]
  local m = l and marker.parse(l, opts) or nil
  if m and (m.kind == "ascii" or m.kind == "roman") then
    return M.reader(bufnr, row0, row0, opts)(row0)
  end
  return m
end

return M
