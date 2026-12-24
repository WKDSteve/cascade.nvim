-- TESTS/letters_spec.lua — `c)` is a letter or Roman 100: the siblings decide, the same way everywhere.
---@diagnostic disable: missing-fields, need-check-nil, param-type-mismatch

return function(H)
  local eq_lines = H.eq_lines
  local cfg = require("cascade.config")
  cfg.setup({})
  local opts = cfg.get("lists")
  local Context = require("cascade.core.context")
  local continue = require("cascade.lists.continue")
  local cycle_type = require("cascade.lists.cycle_type")
  local move = require("cascade.lists.move")
  local renumber = require("cascade.lists.renumber")
  local shift = require("cascade.lists.shift")
  local transform = require("cascade.lists.transform")
  local buf = H.editable("markdown")

  local function get()
    return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  end
  ---@param markers string # "c) d)", one item each
  ---@return string[]
  local function items(markers)
    local out = {}
    for m in markers:gmatch("%S+") do
      out[#out + 1] = m .. " x"
    end
    return out
  end
  ---@param before string
  ---@param act fun(last: integer)
  ---@param after string
  ---@param msg string
  local function check(before, act, after, msg)
    local lines = items(before)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    act(#lines - 1)
    eq_lines(get(), items(after), ("%s: %s"):format(msg, before))
  end

  local function save()
    renumber.all(buf, opts)
  end
  local function first()
    renumber.run(buf, 0, opts)
  end
  local function last(l)
    renumber.run(buf, l, opts)
  end
  local function sort(l)
    transform.sort(buf, 0, l, 1, opts)
  end
  local function reverse(l)
    transform.reverse(buf, 0, l, 1, opts)
  end

  -- Lists that are in order stay as they are, whoever looks at them.
  for _, list in ipairs({
    "c) d)",
    "C) D)",
    "c. d.",
    "l) m)",
    "h) i)",
    "i) j)",
    "v) w)",
    "x) y)",
    "a) b) c) d)",
    "i) ii)",
    "I. II.",
    "v) vi)",
    "x) xi)",
    "iv) v) vi)",
    "c) ci)",
    "c)",
    "i)",
  }) do
    for name, act in pairs({ save = save, first = first, last = last, sort = sort, reverse = reverse }) do
      check(list, act, list, name .. " keeps it")
    end
    check(list, function(l)
      shift.shift(buf, 0, 1, "level", opts)
      shift.shift(buf, l, -1, "level", opts)
    end, list, "shift there and back")
  end

  -- The step goes through the right sequence.
  local function up(l)
    shift.shift(buf, l, 1, "level", opts)
  end
  check("c) d)", up, "d) e)", "shift")
  check("h) i)", up, "i) j)", "shift")
  check("i) ii)", up, "ii) iii)", "shift")
  check("v) vi)", up, "vi) vii)", "shift")

  -- An item was deleted, added or moved.
  for _, c in ipairs({
    { "c) e)", "c) d)" },
    { "c) c) d)", "c) d) e)" },
    { "c) d) d)", "c) d) e)" },
    { "C) D) D)", "C) D) E)" },
    { "v) x)", "v) w)" },
    { "h) i) l)", "h) i) j)" },
    { "i) iii)", "i) ii)" },
    { "i) ii) v)", "i) ii) iii)" },
    { "v) vii)", "v) vi)" },
    { "x) xii)", "x) xi)" },
  }) do
    check(c[1], save, c[2], "save")
    check(c[1], first, c[2], "renumber")
    check(c[1], last, c[2], "renumber at the end")
    check(c[1], sort, c[2], "sort")
  end
  local function down()
    move.selection(buf, 0, 0, 1, opts)
  end
  check("c) d)", down, "c) d)", "move")
  check("a) b) c)", function()
    move.selection(buf, 2, 2, -1, opts)
    move.selection(buf, 1, 1, -1, opts)
  end, "a) b) c)", "move the third letter to the top")

  -- A part of a list is read with the rest of it.
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "b) x", "c) z", "d) y" })
  transform.sort(buf, 1, 2, 1, opts)
  eq_lines(get(), { "b) x", "c) y", "d) z" }, "sort: a selection of c) d)")
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "- a", "  c) x", "  d) y", "- b", "  i) x", "  ii) y" })
  save()
  eq_lines(get(), { "- a", "  c) x", "  d) y", "- b", "  i) x", "  ii) y" }, "nested lists decide on their own")

  -- Continuing a list.
  ---@param before string[]
  ---@param row integer
  ---@param key "cr"|"o"|"O"
  ---@param after string[]
  local function press(before, row, key, after)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, before)
    vim.api.nvim_win_set_cursor(0, { row, 0 })
    local ctx = Context.new(buf)
    ctx.col0 = #ctx.line
    continue[key](ctx, opts)
    vim.cmd("stopinsert")
    eq_lines(get(), after, key .. " on " .. before[row])
  end
  press({ "c) x", "d) y" }, 2, "cr", { "c) x", "d) y", "e) " })
  press({ "c) x", "d) y" }, 1, "cr", { "c) x", "d) ", "e) y" })
  press({ "a) x", "b) y", "c) z" }, 3, "cr", { "a) x", "b) y", "c) z", "d) " })
  press({ "C) x", "D) y" }, 2, "o", { "C) x", "D) y", "E) " })
  press({ "c) x", "d) y" }, 2, "O", { "c) x", "d) ", "e) y" })
  press({ "h) x", "i) y" }, 2, "cr", { "h) x", "i) y", "j) " })
  press({ "i) x", "ii) y" }, 2, "cr", { "i) x", "ii) y", "iii) " })
  press({ "i) x" }, 1, "cr", { "i) x", "ii) " })
  -- Alone there is nothing to go by: the order of `types`, Roman first.
  press({ "c) x" }, 1, "cr", { "c) x", "ci) " })

  -- The type just picked stays, although the letters around it say otherwise.
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "a) x", "b) x", "d) x", "e) y" })
  vim.api.nvim_win_set_cursor(0, { 4, 0 })
  cycle_type.cycle(Context.new(buf), opts, 1)
  eq_lines(get(), { "a) x", "b) x", "d) x", "V. y" }, "cycle type: e) becomes V.")

  -- Another delimiter or case is another list, with a number of its own.
  local acts = { save = save, first = first, last = last, sort = sort, reverse = reverse }
  for _, list in ipairs({
    "a) b) c) d) V.",
    "a) b) V.",
    "a) b) III. d) e)",
    "a) b) c.",
    "a) b) C)",
    "I. b) c)",
    "1. a) b) 2. a) b)", -- answers typed without an indent
    "1. b) 3.",
  }) do
    for name, act in pairs(acts) do
      check(list, act, list, name .. " keeps it")
    end
  end
  -- Digits stay one list whatever their delimiter.
  for _, list in ipairs({ "1. 2) 3.", "1) 2. 3)" }) do
    check(list, save, list, "save keeps it")
    check(list, first, list, "renumber keeps it")
  end
  check("1. 2) 3.", sort, "1. 2. 3.", "sort: the delimiter of the first item")
  check("1. 2) 2. 3.", save, "1. 2) 3. 4.", "save")
  check("a) b) b) V. VI. VI.", save, "a) b) c) V. VI. VII.", "save")
  check("a) b) V.", function()
    shift.shift(buf, 0, 1, "following", opts)
  end, "b) c) V.", "shift")
  check("a) b) V.", function(l)
    shift.shift(buf, l, 1, "following", opts)
  end, "a) b) VI.", "shift")
  check("I. b) c)", down, "b) I. c)", "move: the start of I. is not that of b)")
  for name, c in pairs({
    sort = { transform.sort, { "a) p", "b) q", "1. m", "2. n" } },
    reverse = { transform.reverse, { "a) p", "b) q", "1. n", "2. m" } },
  }) do
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "a) q", "b) p", "1. m", "2. n" })
    c[1](buf, 0, 3, 1, opts)
    eq_lines(get(), c[2], name .. ": every list by itself")
  end

  -- Rotating the form keeps the numbering: kind, case and delimiter.
  local function rotate(dir)
    transform.rotate(buf, 0, vim.api.nvim_buf_line_count(buf) - 1, dir, opts)
  end
  for _, markers in ipairs({ "c) d) e)", "c) d)", "C. D.", "a) b)", "iv. v.", "I) II)", "3) 4)", "0) 1)", "3. 4." }) do
    local plain = items(markers)
    local boxed = vim.tbl_map(function(l)
      return (l:gsub(" x$", " [ ] x"))
    end, plain)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, plain)
    rotate(1)
    eq_lines(get(), boxed, "rotate: with a checkbox: " .. markers)
    rotate(-1)
    eq_lines(get(), plain, "rotate: and back: " .. markers)
    rotate(1)
    rotate(1)
    eq_lines(
      get(),
      vim.tbl_map(function()
        return "- [ ] x"
      end, plain),
      "rotate: then the task list: " .. markers
    )
  end
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "a) x", "b) x", "c) x", "d) x" })
  transform.rotate(buf, 2, 3, 1, opts)
  eq_lines(get(), { "a) x", "b) x", "c) [ ] x", "d) [ ] x" }, "rotate: a selection of c) d)")
  -- A numbering with a form of its own goes on to the next form as configured.
  opts = vim.tbl_extend("force", opts, { forms = { "1.", "a)", "-" } })
  check("3. 4.", function()
    rotate(1)
  end, "c) d)", "rotate: 1. to a)")
  check("c) d)", function()
    rotate(-1)
  end, "3. 4.", "rotate: a) back to 1.")
  check("C) D)", function()
    rotate(-1)
  end, "3. 4.", "rotate: A) back to 1.")
  opts = cfg.get("lists")

  -- With one of the two kinds there is no choice.
  cfg.setup({ lists = { types = { "digit", "roman" } } })
  opts = cfg.get("lists")
  check("c) d)", save, "c) ci)", "only Roman numerals enabled")
  cfg.setup({ lists = { types = { "digit", "ascii" } } })
  opts = cfg.get("lists")
  check("c) x)", save, "c) d)", "only letters enabled")
  cfg.setup({})
  opts = cfg.get("lists")

  -- Cycling the type of one item: a step and back again, and the whole ring in
  -- both directions (a bullet has no number, the siblings give it back).
  ---@param before string
  ---@param row integer
  ---@param dir integer
  ---@param next_marker string
  ---@param whole_ring boolean
  local function ring(before, row, dir, next_marker, whole_ring)
    local plain = items(before)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, plain)
    vim.api.nvim_win_set_cursor(0, { row, 0 })
    local msg = ("cycle type: row %d of %s, "):format(row, before)
    cycle_type.cycle(Context.new(buf), opts, dir)
    local stepped = vim.deepcopy(plain)
    stepped[row] = next_marker .. " x"
    eq_lines(get(), stepped, msg .. "one step")
    cycle_type.cycle(Context.new(buf), opts, -dir)
    eq_lines(get(), plain, msg .. "and back")
    for _, d in ipairs(whole_ring and { 1, -1 } or {}) do
      for _ = 1, #opts.cycle do
        cycle_type.cycle(Context.new(buf), opts, d)
      end
      eq_lines(get(), plain, msg .. "the whole ring, " .. d)
    end
  end
  ring("a) b) c)", 3, 1, "III.", true)
  ring("a) b) c)", 3, -1, "3.", true)
  ring("a) b) c)", 2, 1, "II.", true)
  ring("c) d)", 1, 1, "III.", false)
  ring("c) d)", 2, 1, "IV.", true)
  ring("h) i)", 2, 1, "IX.", true)
  ring("a) b) c) d) e)", 5, 1, "V.", true)
  ring("A) B) C)", 3, 1, "III.", true)
  ring("a) b) c) d) e)", 3, 1, "III.", true)
  ring("I. II.", 2, -1, "b)", true)
  ring("i. ii.", 2, -1, "b)", true)
  -- `i)` has no entry of its own, and a single `c)` is Roman: on from the first entry.
  check("i) ii)", function()
    cycle_type.cycle(Context.new(buf), opts, 1)
  end, "* ii)", "cycle type")
  check("c)", function()
    cycle_type.cycle(Context.new(buf), opts, 1)
  end, "*", "cycle type")
  -- Both cases in the ring: each entry is what it says.
  opts = vim.tbl_extend("force", opts, { cycle = { "-", "a)", "A." } })
  check("a) b)", function()
    cycle_type.cycle(Context.new(buf), opts, 1)
  end, "A. b)", "cycle type")
  opts = cfg.get("lists")
end
