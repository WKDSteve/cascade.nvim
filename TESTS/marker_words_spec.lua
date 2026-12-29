-- TESTS/marker_words_spec.lua — a capitalized word is not a Roman numeral.
--
-- "Di." and "Mi." (Tuesday and Wednesday in German) are 501 and 1001 as Roman
-- numerals, "Mix." is 1009. Read as markers, they were rewritten on save.

return function(H)
  local cfg = require("cascade.config")
  local marker = require("cascade.lists.marker")
  local renumber = require("cascade.lists.renumber")
  local sequence = require("cascade.sequence.renumber")

  cfg.setup({})
  local lopts = cfg.get("lists")

  for _, line in ipairs({ "Di. Sport", "Mi. Kino", "Mix. two parts", "Civ) x", "iV. x" }) do
    H.eq(marker.parse(line, lopts), nil, "marker.parse: no marker in " .. line)
  end
  for _, line in ipairs({ "ii. x", "IV) x", "mi. x", "MI. x" }) do
    H.eq((marker.parse(line, lopts) or {}).kind, "roman", "marker.parse: still Roman: " .. line)
  end

  --- What a save (`renumber.all`) leaves of `lines`.
  ---@param lines string[]
  ---@param msg string
  local function unchanged_on_save(lines, msg)
    local b = H.editable("text")
    vim.api.nvim_buf_set_lines(b, 0, -1, false, lines)
    renumber.all(b, lopts)
    H.eq_lines(vim.api.nvim_buf_get_lines(b, 0, -1, false), lines, msg)
  end
  unchanged_on_save({ "Di. Sport", "Mi. Kino" }, "save: weekdays below each other stay")
  unchanged_on_save({ "Mi. 14 Uhr" }, "save: a single weekday keeps its capital")
  unchanged_on_save({ "1. Termine", "Di. 10 Uhr", "2. Rest" }, "save: a weekday under an item is its text")

  -- The selection renumber took the weekday for the first hit, locked the kind
  -- to Roman and passed over the numbers.
  local text = sequence.rewrite("Di. 5. eins, Mi. 5. zwei", cfg.get("sequence"), {})
  H.eq(text, "Di. 5. eins, Mi. 6. zwei", "sequence: weekdays are passed over, the numbers count")
end
