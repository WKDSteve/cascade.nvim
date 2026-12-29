-- TESTS/marker_keep_spec.lua — rewriting a number changes the number only.
--
-- Leading zeros, long numbers and a tab behind the marker used to be lost as
-- soon as a list was renumbered, which every save does.

return function(H)
  local cfg = require("cascade.config")
  local marker = require("cascade.lists.marker")
  local renumber = require("cascade.lists.renumber")
  local shift = require("cascade.lists.shift")
  local transform = require("cascade.lists.transform")
  local sequence = require("cascade.sequence.renumber")

  cfg.setup({})
  local lopts = cfg.get("lists")

  --- Run `fn` on a buffer with `lines` and compare what is left.
  ---@param lines string[]
  ---@param fn fun(bufnr: integer)
  ---@param want string[]
  ---@param msg string
  local function check(lines, fn, want, msg)
    local b = H.editable("text")
    vim.api.nvim_buf_set_lines(b, 0, -1, false, lines)
    fn(b)
    H.eq_lines(vim.api.nvim_buf_get_lines(b, 0, -1, false), want, msg)
  end
  local function save(b)
    renumber.all(b, lopts)
  end

  -- ---------- leading zeros ----------

  check({ "01. a", "02. b", "03. c" }, save, { "01. a", "02. b", "03. c" }, "save: a clean list with zeros stays")
  check({ "08. a", "09. b", "09. c" }, save, { "08. a", "09. b", "10. c" }, "save: the width stays past 9")
  check({ "0. a", "1. b" }, save, { "0. a", "1. b" }, "save: a list from 0 gets no zeros")
  check({ "9. a", "9. b" }, save, { "9. a", "10. b" }, "save: without zeros as before")
  check({ "01. a", "1. b" }, function(b)
    renumber.run(b, 1, lopts)
  end, { "01. a", "02. b" }, "run: a new item follows the first one")
  check({ "01. a", "02. b" }, function(b)
    shift.shift(b, 0, 1, "following", lopts)
  end, { "02. a", "03. b" }, "shift: zeros kept")
  check({ "01. b", "02. a" }, function(b)
    transform.sort(b, 0, 1, 1, lopts)
  end, { "01. a", "02. b" }, "sort: zeros kept")
  check({ "01. a", "02. b" }, function(b)
    transform.rotate(b, 0, 1, 1, lopts)
  end, { "01. [ ] a", "02. [ ] b" }, "rotate: zeros kept in a numbered form")
  local next_item = marker.advance(marker.parse("01. a", lopts), lopts)
  H.eq(marker.render(next_item), "02. ", "advance: 02. comes after 01.")
  H.eq((sequence.rewrite("### 01. a 01. b", cfg.get("sequence"), {})), "### 01. a 02. b", "sequence: zeros kept")

  -- ---------- long numbers ----------

  check({ "123456789012345. x" }, save, { "123456789012345. x" }, "save: 15 digits are not written as 1.2e+14")
  local barcode = "12345678901234567890. x"
  check({ barcode, barcode }, save, { barcode, barcode }, "save: a longer number is text, not a marker")

  -- ---------- tab behind the marker ----------

  check({ "1.\ta", "3.\tb" }, save, { "1.\ta", "2.\tb" }, "save: the tab stays")
  check({ "1.\tb", "2. a" }, function(b)
    transform.sort(b, 0, 1, 1, lopts)
  end, { "1. a", "2.\tb" }, "sort: the tab moves with its item")
  check({ "-\t[ ] a" }, function(b)
    transform.strip(b, 0, 0, 1, lopts)
  end, { "-\ta" }, "strip: the tab stays")
  next_item = marker.advance(marker.parse("1.\ta", lopts), lopts)
  H.eq(marker.render(next_item), "2.\t", "advance: the next item has the tab too")
  H.eq(marker.render(marker.parse("1.", lopts)), "1. ", "render: a bare marker still gets its space")
end
