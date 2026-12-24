# Glossary

The words this repository uses, explained as far as they matter here. It is not
a manual: each entry says what the term means in cascade.nvim and where to read
more. How to use the commands is in [commands.md](commands.md).

- [Terms of this plugin](#terms-of-this-plugin)
- [Concepts and architecture](#concepts-and-architecture)
- [Neovim](#neovim)
- [Family libraries](#family-libraries)

## Terms of this plugin

| Term | Meaning here | More |
| --- | --- | --- |
| **Domain** | One of the five areas of the plugin: `lists`, `cycle`, `sequence`, `transpose`, `strings`. Each has its own `enable` switch in `setup()`. | [FEATURES](FEATURES/README.md) |
| **Marker** | The list sign at the start of a line: a bullet (`-`, `*`, `+`), a number, a letter or a Roman numeral. Which kinds are read is `lists.types`; all four are on by default. | [LISTS.md](FEATURES/LISTS.md#roman--alpha-markers) |
| **Ordered list** | A list whose markers count (number, letter, Roman). Only these are renumbered or stepped. | [LISTS.md](FEATURES/LISTS.md#renumber) |
| **Continuation** | `<CR>`, `o` or `O` on a list item start the next one. On an empty item `<CR>` removes the marker and ends the list; `<M-CR>` is a plain line break. | [LISTS.md](FEATURES/LISTS.md#continuation) |
| **Renumber** | Re-count an ordered list block from its first number. By default after an edit and on save. | [configuration.md](configuration.md#renumber-timing) |
| **Stepping** (shift) | `<C-y>` / `<C-x>` on an ordered marker move this item and the later ones of its level by the same amount, instead of renumbering the list from the start. | [LISTS.md](FEATURES/LISTS.md#stepping-a-numbered-list-c-y--c-x-and-the-whole-level) |
| **Type cycle** | Changes the marker shape of one line, following the ring in `lists.cycle`. | [LISTS.md](FEATURES/LISTS.md#cycle-list-type) |
| **Form rotation** | Changes a whole block or selection to the next *form*, a marker shape with or without a checkbox (`lists.forms`). | [LISTS.md](FEATURES/LISTS.md#form-rotation) |
| **Checkbox state** | The character inside `[ ]`. The cycle runs through `lists.checkbox.states` (default: blank, `x`, `~`). | [LISTS.md](FEATURES/LISTS.md#checkbox-cycle) |
| **Subtree** | A list item together with the deeper lines that follow it. Indent and dedent move them along. | [LISTS.md](FEATURES/LISTS.md#indent--dedent) |
| **Cycle group** | A set of values the cursor word or operator steps through, such as `true` / `false` or `==` / `!=`. | [CYCLE.md](FEATURES/CYCLE.md#word--boolean-cycle) |
| **Cycle pack** | A named bundle of cycle groups, for a language or for developer words. `cycle.packs` defaults to `en`, `de`, `dev`; a word belongs to the first group that holds it. | [configuration.md](configuration.md#cycle-packs) |
| **Ordinal** | A number, letter or Roman numeral followed by `.` or `)` anywhere in a selection. The `sequence` domain renumbers these, list marker or not; the first one found fixes the kind. | [SEQUENCE.md](FEATURES/SEQUENCE.md) |
| **Transpose** | Swap a character, a word or a one-line selection with its neighbor. | [TRANSPOSE.md](FEATURES/TRANSPOSE.md) |
| **Literal kind** | Which sort of string literal it is (quoted string, template string, f-string, `(...):format()`). The `strings` domain converts it when the contents ask for it; the Lua converter is off by default. | [STRINGS.md](FEATURES/STRINGS.md) |
| **Preset** (keymaps) | The plugin's default keys. Nothing is bound unless `keymaps.preset = true`. | [keymaps.md](keymaps.md) |

## Concepts and architecture

| Term | Meaning here | More |
| --- | --- | --- |
| **Detect, advance, fall back** | The chain behind the actions: recognize what is under the cursor, move it one step, otherwise let the key do what it does in plain Neovim. | [architecture.md](architecture.md#the-pattern) |
| **No-op** | Nothing happens and nothing changes, as a list command does on a line without a marker. | [LISTS.md](FEATURES/LISTS.md) |
| **Global / filetype-scoped** | Global domains work in every buffer; `lists` works only in `lists.filetypes`, `strings` only in its own filetype lists. | [configuration.md](configuration.md#scopes-global-vs-filetype-scoped) |
| **Precision** / **skip node** | With `lists.precision = "treesitter"` single-cursor list actions do nothing inside certain syntax nodes, by default fenced code blocks. | [LISTS.md](FEATURES/LISTS.md#treesitter-precision-opt-in) |
| **Hard / soft dependency** | Hard: needed for the plugin to work (lib.nvim). Soft: used when present, with a fallback otherwise (ui.nvim). | [architecture.md](architecture.md#the-libnvim-boundary) |

## Neovim

| Term | Meaning here | More |
| --- | --- | --- |
| **Dot-repeat** | `.` runs the last cascade action again. | [`:help single-repeat`](https://neovim.io/doc/user/repeat/#single-repeat) |
| **Hanging indent** (`formatlistpat`) | Set on the list filetypes so that `gq` and auto-wrap indent a wrapped item under its text. | [LISTS.md](FEATURES/LISTS.md#hanging-indent-formatting) |
| **Tree-sitter** | Parser that gives a syntax tree. The `strings` domain needs it; the list precision mode uses it when switched on. | [tree-sitter.github.io](https://tree-sitter.github.io/tree-sitter/) |
| **Health check** | `:checkhealth cascade`: dependencies, domain status, ignored options and words that a combination of packs makes unreachable. | [health.md](health.md) |

## Family libraries

| Term | Meaning here | More |
| --- | --- | --- |
| **lib.nvim** | Shared base of the plugins of this family; required, the `:Cascade` command is built on it. | [lib.nvim](https://github.com/WKDSteve/lib.nvim) |
| **ui.nvim** | Optional; provides the value chooser and the context-menu entry helpers. | [ui.nvim](https://github.com/WKDSteve/ui.nvim) |
| **testing.nvim** | Test runner of this family; runs the specs. | [testing.nvim](https://github.com/WKDSteve/testing.nvim) |
