-- TESTS/strings_spec.lua — the strings domain: JS/TS template strings,
-- Python f-strings, Lua format strings, and the per-buffer switch. Each
-- language block is skipped when its Tree-sitter parser is not available in
-- the test Neovim; the Lua block always runs (the parser is bundled).
---@diagnostic disable: missing-fields, need-check-nil, param-type-mismatch

return function(H)
  local eq = H.eq
  local ok = H.ok
  local strings = require("cascade.strings")
  local config = require("cascade.config")

  config.setup({ strings = { features = { lua_format = true } } })

  -- `language.add` answers true on Neovim 0.12 even with no parser file on
  -- the runtimepath, so the file is what is checked. The test Neovim runs on a
  -- throwaway NVIM_APPNAME, so the developer's own parsers are looked up where
  -- TESTS/sheets/_helpers.lua looks (`_G.parser`); without that the JS and
  -- Python blocks were skipped on every machine, not only on a runner.
  local function has_parser(lang)
    local function found()
      return #vim.api.nvim_get_runtime_file("parser/" .. lang .. ".*", false) > 0
    end
    if found() then
      return true
    end
    local home = vim.fs.normalize(vim.uv.os_homedir())
    for _, site in ipairs({ home .. "/AppData/Local/nvim-data/site", home .. "/.local/share/nvim/site" }) do
      if #vim.fn.glob(site .. "/parser/" .. lang .. ".*", true, true) > 0 then
        vim.opt.rtp:append(site)
      end
    end
    return found()
  end

  ---@param ft string
  ---@param line string
  ---@param col integer  0-based cursor column
  local function buffer_with(ft, line, col)
    local buf = H.editable(ft)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { line })
    vim.api.nvim_win_set_cursor(0, { 1, col })
    return buf
  end

  local function line1(buf)
    return vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1]
  end

  -- ============================================================ filetypes()

  local fts = strings.filetypes()
  ok(vim.tbl_contains(fts, "javascript"), "filetypes: javascript attached")
  ok(vim.tbl_contains(fts, "python"), "filetypes: python attached")
  ok(vim.tbl_contains(fts, "lua"), "filetypes: lua attached once enabled")
  eq(#fts, #vim.fn.uniq(vim.fn.sort(vim.deepcopy(fts))), "filetypes: no duplicates")
  eq(strings.converter_for("markdown"), nil, "converter_for: none for markdown")

  -- ============================================================ Lua

  local buf = buffer_with("lua", 'local s = "%s items"', 12)
  eq(strings.lua_format(buf), true, "lua: placeholder literal converts")
  eq(line1(buf), 'local s = ("%s items"):format()', "lua: wrapped in (…):format()")
  eq(vim.api.nvim_win_get_cursor(0)[2], 30, "lua: cursor inside the format() parens")

  -- Back: the literal lost its placeholder.
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'local s = ("items"):format()' })
  vim.api.nvim_win_set_cursor(0, { 1, 14 })
  eq(strings.lua_format(buf), true, "lua: placeholder-less format() collapses")
  local with_args = { "%5.2f", "hello", "%-10s|" }
  for _, literal in ipairs(with_args) do
    local src = ('local s = ("%s"):format(v)'):format(literal)
    local b = buffer_with("lua", src, 14)
    eq(strings.lua_format(b), false, "lua: format() with arguments is left alone: " .. src)
    eq(line1(b), src, "lua: arguments kept: " .. src)
  end
  vim.api.nvim_set_current_buf(buf)
  eq(line1(buf), 'local s = "items"', "lua: back to the plain literal")

  -- Pattern-looking literals and pattern-method arguments are left alone.
  buf = buffer_with("lua", 'local m = s:match("%s+")', 20)
  eq(strings.lua_format(buf), false, "lua: pattern literal untouched")
  buf = buffer_with("lua", 'local m = string.format("%s", n)', 26)
  eq(strings.lua_format(buf), false, "lua: string.format argument untouched")
  buf = buffer_with("lua", 'local s = ""', 11)
  eq(strings.lua_format(buf), false, "lua: empty literal untouched")

  -- Regression: a literal later used as a pattern-method argument through
  -- a local it was assigned to must be left alone, even though the
  -- declaration site alone shows no direct call.
  do
    local buf2 = H.editable("lua")
    vim.api.nvim_buf_set_lines(buf2, 0, -1, false, { 'local SEP = "a%sb"', "if line:find(SEP) then end" })
    vim.api.nvim_win_set_cursor(0, { 1, 15 })
    eq(strings.lua_format(buf2), false, "lua: literal later used as a pattern is left alone")

    -- A plain local with no later pattern-method use is still the
    -- documented, common case, and must still convert.
    local buf3 = H.editable("lua")
    vim.api.nvim_buf_set_lines(buf3, 0, -1, false, { 'local greeting = "Hello %s!"', "print(greeting)" })
    vim.api.nvim_win_set_cursor(0, { 1, 20 })
    eq(strings.lua_format(buf3), true, "lua: a plain local with no later pattern use still converts")
  end

  -- Regression: the post-conversion cursor placement for a multi-line
  -- long-bracket literal must land on the ROW the closing `]]` actually
  -- ends up on, not the row the opening `[[` started on.
  do
    local buf4 = H.editable("lua")
    vim.api.nvim_buf_set_lines(buf4, 0, -1, false, { "local q = [[", "SELECT * FROM t WHERE name = %s", "]]" })
    vim.api.nvim_win_set_cursor(0, { 2, 30 })
    eq(strings.lua_format(buf4), true, "lua: multi-line long-bracket literal converts")
    eq(vim.api.nvim_buf_get_lines(buf4, 0, 1, false)[1], "local q = ([[", "lua: opening row wraps with (")
    eq(vim.api.nvim_buf_get_lines(buf4, 2, 3, false)[1], "]]):format()", "lua: closing row wraps with ):format()")
    local cur = vim.api.nvim_win_get_cursor(0)
    eq(cur[1], 3, "lua: cursor row is the closing row")
    eq(cur[2], 11, "lua: cursor col lands inside format()")
  end

  -- Regression: the window used for the cursor must be the one the caller
  -- explicitly names, not vim.fn.bufwinid()'s first match -- two windows
  -- on the same buffer, parked on different lines.
  do
    local buf5 = H.editable("lua")
    vim.api.nvim_buf_set_lines(buf5, 0, -1, false, { 'x = "%s"', 'y = "no placeholder here"' })
    local winA = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_cursor(winA, { 2, 0 })
    vim.cmd("vsplit")
    local winB = vim.api.nvim_get_current_win()
    ok(winA ~= winB, "winid: two distinct windows")
    vim.api.nvim_win_set_buf(winB, buf5)
    vim.api.nvim_win_set_cursor(winB, { 1, 5 })
    -- bufwinid(buf5) would return winA (opened first); explicitly passing
    -- winB must still use winB's cursor position, not winA's.
    eq(strings.lua_format(buf5, winB), true, "winid: uses the passed window, not bufwinid's first match")
    eq(vim.api.nvim_buf_get_lines(buf5, 0, 1, false)[1], 'x = ("%s"):format()', "winid: converted the line under winB's cursor")
    vim.cmd("only")
  end

  -- convert() routes by filetype and respects the per-buffer switch.
  buf = buffer_with("lua", 'x = "%d"', 5)
  eq(strings.lua_format(buf), false, "lua: %d is a pattern class, not a placeholder")
  buf = buffer_with("lua", 'x = "%s"', 5)
  strings.set_buffer(false, buf)
  eq(strings.active(buf), false, "active: off per buffer")
  eq(strings.convert(buf), false, "convert: no-op when switched off")
  eq(strings.set_buffer(nil, buf), true, "set_buffer: toggle back on")
  eq(strings.convert(buf), true, "convert: routes to lua_format")
  eq(line1(buf), 'x = ("%s"):format()', "convert: converted")

  -- convert()'s pcall around the converter is broader than the Tree-sitter
  -- "no parser" guard the converters carry internally (see the module
  -- comment): a converter that throws for any other reason must not look
  -- identical to "nothing to convert here" (ERR-11) -- it is warned
  -- distinctly instead of silently returning `false` like a legitimate
  -- no-op.
  do
    buf = buffer_with("lua", 'x = "%s"', 5)
    local orig_fn = strings.lua_format
    strings.lua_format = function()
      error("simulated converter failure")
    end
    local warnings = {}
    local orig_notify = vim.notify
    ---@diagnostic disable-next-line: duplicate-set-field
    vim.notify = function(msg, level)
      warnings[#warnings + 1] = { msg = tostring(msg), level = level }
    end
    local changed = strings.convert(buf)
    vim.notify = orig_notify
    strings.lua_format = orig_fn
    eq(changed, false, "convert: a throwing converter still reports false, not an error")
    eq(#warnings, 1, "convert: a throwing converter warns exactly once")
    eq(warnings[1].level, vim.log.levels.WARN, "convert: the crash warning is WARN")
    ok(warnings[1].msg:find("simulated converter failure", 1, true) ~= nil, "convert: the warning names the underlying error")
  end

  -- The trigger's window decides where the literal is looked for, not the
  -- window that happens to be current when the debounce runs out (a second
  -- split on the same buffer, with its cursor somewhere else).
  do
    buf = buffer_with("lua", 'x = "%s"', 5)
    vim.api.nvim_buf_set_lines(buf, 1, -1, false, { 'y = "%s"' })
    local trigger_win = vim.api.nvim_get_current_win()
    vim.cmd("split")
    local other_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_cursor(other_win, { 2, 5 })
    eq(strings.convert(buf, trigger_win), true, "convert: converts with another split current")
    H.eq_lines(
      vim.api.nvim_buf_get_lines(buf, 0, -1, false),
      { 'x = ("%s"):format()', 'y = "%s"' },
      "convert: at the cursor of the given window"
    )
    vim.api.nvim_win_close(other_win, true)
  end

  -- A scratch buffer never converts.
  local scratch = H.scratch("lua")
  eq(strings.active(scratch), false, "active: nofile buffer is inactive")

  -- ============================================================ JS/TS

  if has_parser("javascript") then
    buf = buffer_with("javascript", 'const s = "hi ${name}";', 15)
    eq(strings.template_string(buf), true, "js: ${} converts to a template string")
    eq(line1(buf), "const s = `hi ${name}`;", "js: backticks")

    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "const s = `hi there`;" })
    vim.api.nvim_win_set_cursor(0, { 1, 14 })
    eq(strings.template_string(buf), true, "js: template without ${} converts back")
    eq(line1(buf), 'const s = "hi there";', "js: double quotes by default")

    config.setup({ strings = { quote = "'" } })
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "const s = `hi there`;" })
    vim.api.nvim_win_set_cursor(0, { 1, 14 })
    strings.template_string(buf)
    eq(line1(buf), "const s = 'hi there';", "js: quote option honoured")
    config.setup({ strings = { features = { lua_format = true } } })

    -- The body holds the quote the literal would get: swapping the outer ones
    -- would end it early.
    for _, src in ipairs({ 'const s = `say "hi"`;', 'const s = "a ` ${x}";' }) do
      buf = buffer_with("javascript", src, 12)
      eq(strings.template_string(buf), false, "js: no conversion into a syntax error: " .. src)
      eq(line1(buf), src, "js: left as it is: " .. src)
    end
    buf = buffer_with("javascript", 'const s = `say \\"hi\\"`;', 12)
    eq(strings.template_string(buf), true, "js: an escaped quote does not stop the conversion")

    buf = buffer_with("javascript", "const s = tag`hi there`;", 17)
    eq(strings.template_string(buf), false, "js: tagged template untouched")
    -- A line break in the quotes: the cursor sits in the ERROR child of the string.
    buf = buffer_with("javascript", 'const s = "a', 0)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'const s = "a', 'b";' })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    eq(strings.template_string(buf), true, "js: a string that gained a newline converts")
    eq(table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"), "const s = `a\nb`;", "js: backticks over both lines")

    buf = buffer_with("javascript", 'const s = "";', 11)
    eq(strings.template_string(buf), false, "js: empty string untouched")
  else
    print("      (skip) no javascript parser")
  end

  -- ============================================================ Python

  if has_parser("python") then
    -- The python ftplugin asks has('python3'), which starts a python3 process to
    -- probe the provider wherever one is on PATH (every CI runner): the process
    -- guard rejects that. The spec needs no provider.
    vim.g.loaded_python3_provider = 0
    buf = buffer_with("python", 's = "hi {name}"', 8)
    eq(strings.python_fstring(buf), true, "py: {name} converts to an f-string")
    eq(line1(buf), 's = f"hi {name}"', "py: f prefix")

    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 's = f"hi there"' })
    vim.api.nvim_win_set_cursor(0, { 1, 9 })
    eq(strings.python_fstring(buf), true, "py: f-string without braces converts back")
    eq(line1(buf), 's = "hi there"', "py: prefix dropped")

    for _, src in ipairs({ 's = "{x}".format(x=1)', 's = "{x}".format_map(d)' }) do
      buf = buffer_with("python", src, 6)
      eq(strings.python_fstring(buf), false, "py: a literal filled by .format is left alone: " .. src)
      eq(line1(buf), src, "py: left as it is: " .. src)
    end
    buf = buffer_with("python", 's = "{x}".upper()', 6)
    eq(strings.python_fstring(buf), true, "py: another method does not stop the conversion")

    buf = buffer_with("python", 's = "{}"', 6)
    eq(strings.python_fstring(buf), false, "py: bare {} is not a placeholder")
    buf = buffer_with("python", 's = "{0}"', 6)
    eq(strings.python_fstring(buf), false, "py: {0} is not a placeholder")
  else
    print("      (skip) no python parser")
  end

  -- ============================================================ autocmd wiring

  require("cascade").setup({ strings = { features = { lua_format = true } } })
  local autocmds = vim.api.nvim_get_autocmds({ group = "cascade_strings" })
  ok(#autocmds >= 1, "autocmds: FileType trigger registered")
  buf = buffer_with("lua", 'x = "%s"', 5)
  vim.api.nvim_exec_autocmds("FileType", { pattern = "lua" })
  local local_cmds = vim.api.nvim_get_autocmds({ buffer = buf, event = { "InsertLeave", "TextChanged" } })
  ok(#local_cmds >= 2, "autocmds: buffer-local triggers bound on FileType")

  -- Regression: one shared, bounded augroup carries every attached
  -- buffer's trigger, not one never-reclaimed augroup minted per buffer.
  do
    local ba = H.editable("lua")
    vim.api.nvim_exec_autocmds("FileType", { pattern = "lua" }) -- ba is current
    local bb = H.editable("lua")
    vim.api.nvim_exec_autocmds("FileType", { pattern = "lua" }) -- bb is current
    local grouped = vim.api.nvim_get_autocmds({ group = "cascade_strings_triggers" })
    local for_a, for_b = 0, 0
    for _, a in ipairs(grouped) do
      if a.buffer == ba then
        for_a = for_a + 1
      end
      if a.buffer == bb then
        for_b = for_b + 1
      end
    end
    ok(for_a > 0 and for_b > 0, "augroup: both buffers' triggers live in the one shared group")
  end

  -- Regression: a burst of trigger events on the same buffer must coalesce
  -- into a single conversion attempt (a real debounce), not fire once per
  -- event with its own independent timer.
  do
    local bc = buffer_with("lua", 'x = "%s"', 5)
    vim.api.nvim_exec_autocmds("FileType", { pattern = "lua" }) -- bc is current
    for _ = 1, 5 do
      vim.api.nvim_exec_autocmds("TextChanged", { buffer = bc })
    end
    vim.wait(60, function()
      return line1(bc) == 'x = ("%s"):format()'
    end)
    eq(line1(bc), 'x = ("%s"):format()', "debounce: a burst of triggers still converts exactly once")
  end

  -- After `u` the trigger leaves the buffer alone: converting the restored
  -- state again would take the redo history with it.
  do
    local bu = buffer_with("lua", "x = 1", 0)
    vim.api.nvim_exec_autocmds("FileType", { pattern = "lua" })
    local levels = vim.bo[bu].undolevels
    vim.api.nvim_buf_set_lines(bu, 0, -1, false, { 'x = "%s"' })
    vim.bo[bu].undolevels = levels -- close the undo block
    vim.api.nvim_buf_set_lines(bu, 0, -1, false, { 'x = "%s" -- y' })
    vim.cmd("silent undo")
    eq(line1(bu), 'x = "%s"', "undo: back on the plain literal")
    vim.api.nvim_win_set_cursor(0, { 1, 5 })
    vim.api.nvim_exec_autocmds("TextChanged", { buffer = bu })
    vim.wait(60)
    eq(line1(bu), 'x = "%s"', "undo: the undone state is not converted")
    vim.cmd("silent redo")
    eq(line1(bu), 'x = "%s" -- y', "undo: redo still works")
  end

  -- Off entirely: nothing registers.
  require("cascade").setup({ strings = { enable = false } })
  eq(#strings.filetypes(), 0, "disabled: no filetypes")
  eq(#vim.api.nvim_get_autocmds({ group = "cascade_strings" }), 0, "disabled: no FileType trigger")
  require("cascade").setup({})

  -- Python bytes and u"" cannot be f-strings. The converter reads one node, a stand-in does without the parser.
  do
    local ts = vim.treesitter
    local real_parser, real_node = ts.get_parser, ts.get_node
    local pybuf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_set_current_buf(pybuf)
    ts.get_parser = function()
      return { parse = function() end }
    end
    ts.get_node = function()
      local len = #vim.api.nvim_get_current_line()
      return {
        type = function()
          return "string"
        end,
        range = function(_, bytes)
          if bytes then
            return 0, 0, 0, 0, len, len
          end
          return 0, 0, 0, len
        end,
        start = function()
          return 0, 0, 0
        end,
        end_ = function()
          return 0, len, len
        end,
        parent = function() end,
      }
    end
    local got = {}
    local ok, err = pcall(function()
      for _, text in ipairs({ 'b"{a}"', 'rb"{a}"', 'Br"{a}"', 'u"{a}"', '"{a}"', 'r"{a}"' }) do
        vim.api.nvim_buf_set_lines(pybuf, 0, -1, false, { text })
        require("cascade.strings").python_fstring(pybuf)
        got[text] = vim.api.nvim_get_current_line()
      end
    end)
    ts.get_parser, ts.get_node = real_parser, real_node
    H.ok(ok, tostring(err))
    for _, text in ipairs({ 'b"{a}"', 'rb"{a}"', 'Br"{a}"', 'u"{a}"' }) do
      H.eq(got[text], text, "fstring: " .. text .. " stays")
    end
    H.eq(got['"{a}"'], 'f"{a}"', "fstring: a plain string is converted")
    H.eq(got['r"{a}"'], 'fr"{a}"', "fstring: a raw one, too")
  end
end
