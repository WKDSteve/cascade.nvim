-- TESTS/visual_mode_spec.lua — actions on a selection, through a real mapping.
--
-- A mapping runs with Visual mode still on. The other specs call the functions
-- from Normal mode, where `V` starts a selection; from a mapping it ends one.

return function(H)
  local cfg = require("cascade.config")
  local cascade = require("cascade")
  cfg.setup({})

  local MAPS = {
    ["<F13>"] = cascade.move_down_visual,
    ["<F14>"] = cascade.move_up_visual,
    ["<F15>"] = cascade.swap_left_visual,
    ["<F16>"] = cascade.swap_right_visual,
  }
  for lhs, rhs in pairs(MAPS) do
    vim.keymap.set("x", lhs, rhs)
  end

  --- Type `keys` into a fresh buffer; Visual mode stays on for `state`.
  ---@param lines string[]
  ---@param keys string
  ---@return integer bufnr
  local function typed(lines, keys)
    local b = H.editable("text")
    vim.api.nvim_buf_set_lines(b, 0, -1, false, lines)
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    vim.api.nvim_feedkeys(vim.keycode(keys), "mtx", false)
    return b
  end
  --- Mode and the two ends of the selection; ends Visual mode.
  ---@return string
  local function state()
    local s = ("%s %d-%d"):format(vim.fn.mode(), vim.fn.line("v"), vim.fn.line("."))
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "ntx", false)
    return s
  end
  local function lines_of(b)
    return vim.api.nvim_buf_get_lines(b, 0, -1, false)
  end

  -- ---------- move ----------

  local LINES = { "a", "b", "c", "d", "e" }
  for _, v in ipairs({ "V", "v" }) do
    local b = typed(LINES, v .. "j<F13>")
    H.eq_lines(lines_of(b), { "c", "a", "b", "d", "e" }, v .. ": the block moves down")
    H.eq(state(), "V 2-3", v .. ": the moved block is selected")

    b = typed(LINES, v .. "j<F13><F13>")
    H.eq_lines(lines_of(b), { "c", "d", "a", "b", "e" }, v .. ": a second press moves the same block")
    H.eq(state(), "V 3-4", v .. ": and it is still selected")

    b = typed(LINES, "3G" .. v .. "j<F14><F14>")
    H.eq_lines(lines_of(b), { "c", "d", "a", "b", "e" }, v .. ": up twice")
    H.eq(state(), "V 1-2", v .. ": selected at the top")
  end

  -- `=` works on the selection as well, where the buffer has a rule for it.
  do
    local b = H.editable("text")
    vim.bo[b].cindent = true
    vim.bo[b].expandtab = true
    vim.bo[b].shiftwidth = 2
    vim.api.nvim_buf_set_lines(b, 0, -1, false, { "x;", "y;", "if (a) {", "}" })
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    vim.api.nvim_feedkeys(vim.keycode("Vj<F13>"), "mtx", false)
    H.eq_lines(lines_of(b), { "if (a) {", "  x;", "  y;", "}" }, "move: the moved block is reindented")
    H.eq(state(), "V 2-3", "move: and selected after the reindent")
  end

  -- ---------- nothing to do: the selection stays ----------

  -- With an earlier selection in the buffer: `gv` jumped back to that one, and
  -- the next press moved the wrong lines.
  do
    typed(LINES, "4GVj<Esc>ggVj<F14>")
    H.eq(state(), "V 1-2", "move up at the first line: the selection stays")
    local b = typed(LINES, "4GVj<Esc>ggVj<F14><F13>")
    H.eq_lines(lines_of(b), { "c", "a", "b", "d", "e" }, "move: the next press moves the selected lines")
    state()

    b = typed({ "abc", "xyz" }, "2G0vl<Esc>gg0vl<F15><F16>")
    H.eq_lines(lines_of(b), { "cab", "xyz" }, "swap: at the line start nothing happens, then the selection moves")
    state()
  end

  for lhs in pairs(MAPS) do
    vim.keymap.del("x", lhs)
  end
end
