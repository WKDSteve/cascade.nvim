---@module 'cascade.transpose.char'
--- Swap a character, or a same-line selection, with its immediate
--- left/right neighbor.
---
--- UTF-8 safe: counts in characters (`charidx`/`byteidx`), not bytes, so a
--- multibyte character (e.g. "ä") moves as one unit instead of being torn
--- apart, and a combining mark stays with its base (`strcharpart` would count it
--- on its own, unlike those two). A pure line-rewrite, unlike the classic
--- `xp`/`xhP` trick — it never touches the unnamed register. No-op at a line
--- boundary (nothing to swap with) or, for `selection`, across multiple
--- lines: there is no single well-defined neighbor there.

local M = {}

---@internal
--- Characters `[from, to)` of `line` (0-based), counted like `charidx` does.
---@param line string
---@param from integer
---@param to integer # at most the number of characters in `line`.
---@return string
local function slice(line, from, to)
  return line:sub(vim.fn.byteidx(line, from) + 1, vim.fn.byteidx(line, to))
end

--- Swap the character at `ctx`'s cursor with its right (`dir = 1`) or left
--- (`dir = -1`) neighbor on the same line. Moves the cursor to follow it.
---@param ctx CascadeContext
---@param dir integer
---@return boolean handled
function M.char(ctx, dir)
  local line = ctx.line
  local total = vim.fn.strchars(line, 1)
  local idx = vim.fn.charidx(line, ctx.col0)
  if idx < 0 or idx >= total then
    return false
  end

  local new_line, new_idx
  if dir > 0 then
    if idx + 1 >= total then
      return false
    end
    local before = slice(line, 0, idx)
    local cur = slice(line, idx, idx + 1)
    local nxt = slice(line, idx + 1, idx + 2)
    local after = slice(line, idx + 2, total)
    new_line = before .. nxt .. cur .. after
    new_idx = idx + 1
  else
    if idx < 1 then
      return false
    end
    local before = slice(line, 0, idx - 1)
    local prev = slice(line, idx - 1, idx)
    local cur = slice(line, idx, idx + 1)
    local after = slice(line, idx + 1, total)
    new_line = before .. cur .. prev .. after
    new_idx = idx - 1
  end

  vim.api.nvim_buf_set_lines(ctx.bufnr, ctx.row0, ctx.row0 + 1, false, { new_line })
  vim.api.nvim_win_set_cursor(0, { ctx.row0 + 1, vim.fn.byteidx(new_line, new_idx) })
  return true
end

--- Swap a same-line selection with the single character immediately to its
--- right (`dir = 1`) or left (`dir = -1`). No-op across multiple lines or at
--- the line boundary. The swapped-in neighbor moves to the selection's old
--- slot, so the selected text itself shifts by the neighbor's byte width —
--- callers that need to keep the same *text* selected afterwards should
--- reselect `new_scol`/`new_ecol`, not the original `scol0`/`ecol0`.
---@param bufnr integer
---@param row0 integer # 0-based line.
---@param scol0 integer # 0-based byte column, selection start.
---@param ecol0 integer # 0-based byte column, selection end (inclusive).
---@param dir integer
---@return boolean changed, integer|nil new_scol, integer|nil new_ecol
--- new_scol/new_ecol: 0-based inclusive byte columns of the (moved)
--- selection, only set when changed.
function M.selection(bufnr, row0, scol0, ecol0, dir)
  local line = vim.api.nvim_buf_get_lines(bufnr, row0, row0 + 1, false)[1]
  if not line then
    return false
  end
  local sc, ec = vim.fn.charidx(line, scol0), vim.fn.charidx(line, ecol0)
  if sc < 0 or ec < 0 then
    return false
  end
  if sc > ec then
    sc, ec = ec, sc
  end
  local total = vim.fn.strchars(line, 1)
  if sc >= total then
    return false
  end

  local new_line, new_scol, new_ecol
  if dir > 0 then
    if ec + 1 >= total then
      return false
    end
    local before = slice(line, 0, sc)
    local sel = slice(line, sc, ec + 1)
    local nxt = slice(line, ec + 1, ec + 2)
    local after = slice(line, ec + 2, total)
    new_line = before .. nxt .. sel .. after
    new_scol = #before + #nxt
    new_ecol = new_scol + #sel - 1
  else
    if sc < 1 then
      return false
    end
    ec = math.min(ec, total - 1) -- `$` selects one past the last character
    local before = slice(line, 0, sc - 1)
    local prev = slice(line, sc - 1, sc)
    local sel = slice(line, sc, ec + 1)
    local after = slice(line, ec + 1, total)
    new_line = before .. sel .. prev .. after
    new_scol = #before
    new_ecol = new_scol + #sel - 1
  end

  vim.api.nvim_buf_set_lines(bufnr, row0, row0 + 1, false, { new_line })
  return true, new_scol, new_ecol
end

return M
