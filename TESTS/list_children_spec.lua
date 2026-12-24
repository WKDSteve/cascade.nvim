-- TESTS/list_children_spec.lua — sort and reverse take what belongs to an item along and keep the first number.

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

  -- The number the list starts with stays, whichever item comes first.
  for _, c in ipairs({
    { { "3. b", "4. c", "5. a" }, { "3. a", "4. b", "5. c" }, "a start at 3" },
    { { "3) b", "4) c", "5) a" }, { "3) a", "4) b", "5) c" }, "a parenthesis" },
    { { "0. b", "1. a" }, { "0. a", "1. b" }, "a start at 0" },
    { { "9. b", "10. a" }, { "9. a", "10. b" }, "one more digit" },
    { { "3. [x] b", "4. [ ] a" }, { "3. [ ] a", "4. [x] b" }, "checkboxes" },
    { { "3. b", "   7. b1", "4. a" }, { "3. a", "4. b", "   7. b1" }, "a nested list keeps its own numbers" },
    { { "b) b", "c) c", "d) a" }, { "b) a", "c) b", "d) c" }, "letters" },
    { { "c) b", "d) c", "e) a" }, { "c) a", "d) b", "e) c" }, "letters that are Roman numerals too" },
    { { "C) b", "D) c", "E) a" }, { "C) a", "D) b", "E) c" }, "capital letters" },
    { { "iii. b", "iv. c", "v. a" }, { "iii. a", "iv. b", "v. c" }, "Roman numerals" },
    { { "z) b", "z) a" }, { "a) a", "b) b" }, "letters never run past z" },
    -- Moved around before: the lowest number is the start.
    { { "5. b", "3. c", "4. a" }, { "3. a", "4. b", "5. c" }, "out of order" },
    { { "e) b", "c) c", "d) a" }, { "c) a", "d) b", "e) c" }, "letters out of order" },
    -- Same number throughout: counted up, like every other renumber here.
    { { "1. b", "1. c", "1. a" }, { "1. a", "2. b", "3. c" }, "1. 1. 1." },
    { { "3. b", "3. a" }, { "3. a", "4. b" }, "3. 3." },
  }) do
    check(transform.sort, c[1], c[2], "sort keeps the first number: " .. c[3])
  end
  for _, c in ipairs({
    { { "3. a", "4. b", "5. c" }, { "3. c", "4. b", "5. a" }, "a start at 3" },
    { { "0) a", "1) b" }, { "0) b", "1) a" }, "a start at 0" },
    { { "c) a", "d) b", "e) c" }, { "c) c", "d) b", "e) a" }, "letters" },
    { { "iii. a", "iv. b" }, { "iii. b", "iv. a" }, "Roman numerals" },
  }) do
    check(transform.reverse, c[1], c[2], "reverse keeps the first number: " .. c[3])
  end

  -- A selection in the middle goes on from its own first item.
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "1. x", "2. c", "3. b", "4. a" })
  transform.sort(buf, 1, 3, 1, opts)
  eq_lines(
    vim.api.nvim_buf_get_lines(buf, 0, -1, false),
    { "1. x", "2. a", "3. b", "4. c" },
    "sort: a selection mid-list follows the line above it"
  )
end
