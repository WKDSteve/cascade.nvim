-- The keys only some terminals send, as the bytes a terminal writes for them, through Neovim's own terminal UI: what
-- they do to the buffer. The other sheets feed <C-S-y> and <C-M-y> below the terminal's decoder; here the decoder is
-- part of the check.
--
-- The bytes. The modifier field is 1 + shift 1 + alt 2 + ctrl 4: ctrl+shift is 6, ctrl+alt is 7.
--   kitty keyboard protocol   CSI <code> ; <mod> u      the code is the unshifted key, y = 121, x = 120, also with
--                                                       shift; `<mod>:3` is the release of the key
--                             (https://sw.kovidgoyal.net/kitty/keyboard-protocol/)
--   modifyOtherKeys (xterm)   CSI 27 ; <mod> ; <code> ~  the code is the character, with shift Y = 89, X = 88
--                             (https://invisible-island.net/xterm/modified-keys.html)
--   neither                   ctrl+alt is ESC and the control byte (:help map-alt-keys), y = 0x19, x = 0x18;
--                             ctrl+shift has no bytes of its own, the terminal sends those of ctrl
-- At its start Neovim asks the terminal `CSI ? u` and turns on one of the two protocols by the answer (:help tui-csiu).
-- The answer decides what the terminal sends, not what Neovim reads: it parses both forms at any time, so the sheet
-- has to give none (the terminal of the pty engine answers like one with the kitty protocol).
return {
  id = "cascade.raw-keys",
  title = "cascade.nvim: the bytes of <C-S-y>, <C-S-x>, <C-M-y>, <C-M-x> (kitty, modifyOtherKeys, ESC) do what the keys do",
  task = "cascade.nvim/manual-checklist-run",
  engine = "pty",
  requires = {
    {
      lua = [[vim.fn.has("win32") == 0]],
      reason = "ConPTY reads the keys itself before Neovim does: not the bytes of a terminal",
    },
  },
  steps = {
    { stream = [[\e[?u]], note = "Neovim asks the terminal for the kitty keyboard protocol" },
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      _G.setup()
      _G.fresh("markdown", "2. a", "3. b", "4. c")
      vim.api.nvim_win_set_cursor(0, { 2, 0 })]],
      note = "a list, the cursor on the second marker: there <C-y> and <C-S-y> do different things",
    },

    { send = [[\x19]], note = "<C-y>, also what ctrl+shift+y is in a terminal without either protocol" },
    { expect = [[_G.text() == "2. a\n4. b\n5. c"]], note = "the item and the later ones, not the level" },
    { send = [[\x18]], note = "<C-x>" },
    { expect = [[_G.text() == "2. a\n3. b\n4. c"]] },

    { send = [[\e[121;6u]], note = "<C-S-y>, kitty" },
    { expect = [[_G.text() == "3. a\n4. b\n5. c"]], note = "the whole level up" },
    { send = [[\e[121;6:3u]], note = "the key is released" },
    { expect = [[_G.text() == "3. a\n4. b\n5. c"]], note = "one step per key press" },
    { send = [[\e[120;6u]], note = "<C-S-x>, kitty" },
    { expect = [[_G.text() == "2. a\n3. b\n4. c"]], note = "the whole level down" },

    { send = [[\e[27;6;89~]], note = "<C-S-y>, modifyOtherKeys" },
    { expect = [[_G.text() == "3. a\n4. b\n5. c"]], note = "the whole level up" },
    { send = [[\e[27;6;88~]], note = "<C-S-x>, modifyOtherKeys" },
    { expect = [[_G.text() == "2. a\n3. b\n4. c"]], note = "the whole level down" },
    { send = [[\e[27;6;121~]], note = "<C-S-y> from a terminal that names the key without shift" },
    { expect = [[_G.text() == "3. a\n4. b\n5. c"]] },
    { send = [[\e[27;6;120~]], note = "and <C-S-x>" },
    { expect = [[_G.text() == "2. a\n3. b\n4. c"]] },

    { lua = [[_G.fresh("lua", "cat"); vim.api.nvim_win_set_cursor(0, { 1, 1 })]] },
    { send = [[\e\x19]], note = "<C-M-y>, ESC and the control byte" },
    { expect = [[_G.text() == "cbt"]], note = "the character under the cursor, inside the word" },
    { send = [[\e\x18]], note = "<C-M-x>" },
    { expect = [[_G.text() == "cat"]], note = "and back" },
    { send = [[3\e\x19]], note = "with a count" },
    { expect = [[_G.text() == "cdt"]], note = "three places" },
    { send = [[3\e\x18]] },
    { expect = [[_G.text() == "cat"]] },
    { send = [[\e[121;7u]], note = "<C-M-y>, kitty" },
    { expect = [[_G.text() == "cbt"]] },
    { send = [[\e[120;7u]], note = "<C-M-x>, kitty" },
    { expect = [[_G.text() == "cat"]] },
    { send = [[\e[27;7;121~]], note = "<C-M-y>, modifyOtherKeys" },
    { expect = [[_G.text() == "cbt"]] },
    { send = [[\e[27;7;120~]], note = "<C-M-x>, modifyOtherKeys" },
    { expect = [[_G.text() == "cat"]] },
  },
  -- once per terminal and keyboard; on a German layout Y is the key labelled Y, where a US keyboard has Z
  manual = {
    "In the own terminal, on a numbered list: ctrl+shift+Y and ctrl+shift+X step the whole level",
    "There too, on a word: ctrl+alt+Y and ctrl+alt+X step the character (no desktop shortcut or AltGr takes them)",
  },
}
