-- TESTS/list_children_spec.lua — sort and reverse take what belongs to an item along.

return function(H)
  local eq_lines = H.eq_lines
  local cfg = require("cascade.config")
  cfg.setup({})
  local opts = cfg.get("lists")
  local transform = require("cascade.lists.transform")
  local buf = H.scratch("markdown")

  ---@param fn function
  ---@param lines string[]
  ---@param want string[]
  ---@param msg string
  local function check(fn, lines, want, msg)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    fn(buf, 0, #lines - 1, 1, opts)
    eq_lines(vim.api.nvim_buf_get_lines(buf, 0, -1, false), want, msg)
  end

  check(
    transform.sort,
    { "- b", "  - b1", "  wrapped b", "- a", "  - a1" },
    { "- a", "  - a1", "- b", "  - b1", "  wrapped b" },
    "sort: nested items and wrapped lines go with their item"
  )
  check(
    transform.reverse,
    { "1. a", "   - a1", "2. b", "3. c", "   more c" },
    { "1. c", "   more c", "2. b", "3. a", "   - a1" },
    "reverse: the same"
  )
  check(
    transform.sort,
    { "- b", "  - b1", "", "- a" },
    { "- a", "", "- b", "  - b1" },
    "sort: the blank line between two items stays between them"
  )
  check(
    transform.sort,
    { "  - d", "  - c", "- x", "  - b", "  - a" },
    { "  - a", "  - b", "- x", "  - c", "  - d" },
    "sort: a less indented item is nobody's child"
  )
  check(transform.sort, { "- a", "  - a1", "- b" }, { "- a", "  - a1", "- b" }, "sort: sorted already")
end
