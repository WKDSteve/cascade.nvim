-- Live check: the marker type of one item, through all shapes and back: <leader>ct and <leader>cT. The other lines, the
-- text, the indent and the checkbox stay.
return {
  id = "cascade.cycle-type",
  feature = "cascade.list-cycle-type",
  title = "cascade.nvim: <leader>ct and <leader>cT change the marker type of the item under the cursor",
  steps = {
    { lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua"); _G.setup()]] },

    { lua = [[_G.fresh("markdown", "- one", "- two")]] },
    { keys = "<leader>ct" },
    { expect = [[_G.text() == "* one\n- two"]], note = "- to *, this item only" },
    { keys = "<leader>ct" },
    { expect = [[_G.text() == "+ one\n- two"]], note = "to +" },
    { keys = "<leader>ct" },
    { expect = [[_G.text() == "1. one\n- two"]], note = "to 1." },
    { keys = "<leader>ct" },
    { expect = [[_G.text() == "a) one\n- two"]], note = "to a)" },
    { keys = "<leader>ct" },
    { expect = [[_G.text() == "I. one\n- two"]], note = "to I." },
    { keys = "<leader>ct" },
    { expect = [[_G.text() == "- one\n- two"]], note = "and round to -" },
    { keys = "<leader>cT" },
    { expect = [[_G.text() == "I. one\n- two"]], note = "<leader>cT goes back" },
    { keys = "<leader>cT<leader>cT" },
    { expect = [[_G.text() == "1. one\n- two"]], note = "step by step" },

    { lua = [[_G.fresh("markdown", "- top", "  - [x] done: 1. a - b", "- end"); vim.api.nvim_win_set_cursor(0, { 2, 8 })]] },
    { keys = "<leader>ct" },
    {
      expect = [[_G.text() == "- top\n  * [x] done: 1. a - b\n- end"]],
      note = "a nested item with a checkbox keeps its indent, the box and the text",
    },
    { keys = "." },
    { expect = [[_G.text() == "- top\n  + [x] done: 1. a - b\n- end"]], note = "the dot repeats it" },
    { keys = "u" },
    { expect = [[_G.text() == "- top\n  * [x] done: 1. a - b\n- end"]], note = "one undo, one step" },

    { lua = [[_G.fresh("markdown", "prose")]] },
    { keys = "<leader>ct" },
    { expect = [[_G.text() == "prose"]], note = "a line that is no item stays" },
    { lua = [[_G.fresh("lua", "- one")]] },
    { expect = [[vim.fn.maparg("<leader>ct", "n") == ""]], note = "no key in a filetype without lists" },
    { expect = [[vim.v.errmsg == ""]], note = "no error" },
  },
}
