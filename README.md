![cascade-nvim](assets/icons/cascade-nvim/png/cascade-nvim-128.png)

> **Beta stage — active development.** This repository is past its first shape and in
> active use, but the surface is not frozen: breaking changes are still possible. Pin a
> commit or tag if you depend on it.

# cascade.nvim

```
                                       __
   _________ _______________ _____/ /__
  / ___/ __ `/ ___/ ___/ __ `/ __  / _ \
 / /__/ /_/ (__  ) /__/ /_/ / /_/ /  __/
 \___/\__,_/____/\___/\__,_/\__,_/\___/
        context-aware lists & cycling
```

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Neovim](https://img.shields.io/badge/Neovim-0.11%2B-57A143?logo=neovim&logoColor=white)](https://neovim.io)
[![Lua](https://img.shields.io/badge/Lua-5.1%2FLuaJIT-2C2D72?logo=lua&logoColor=white)](https://www.lua.org)
![Status](https://img.shields.io/badge/status-beta-orange)
[![CI](https://github.com/WKDSteve/cascade.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/WKDSteve/cascade.nvim/actions/workflows/ci.yml)
[![wkd](https://img.shields.io/badge/wkd-family-c6ff3d)](https://wkdsteve.github.io/wkd/p/cascade/)

> Part of the [wkd](https://wkdsteve.github.io/wkd/) family — see this plugin's [page](https://wkdsteve.github.io/wkd/p/cascade/) on the site.

Detects what is under the cursor, moves it one step on, and otherwise falls
back to Neovim's own behavior: Markdown lists as well as `true`/`false` toggles
in code.

---

## Around it

> **[markdown.nvim](https://github.com/WKDSteve/markdown.nvim)** — renders and
> structures the document (TOC, folding, tables) while cascade edits the list
> content inside it. One reads the file, the other rewrites lines in it.
>
> **[emojis.nvim](https://github.com/WKDSteve/emojis.nvim)** — has a direct
> bridge: `require("emojis").cascade_groups()` feeds its emoji checkbox glyphs
> into `cycle.groups`, so `:Emojis toggle` (line-scoped) and cascade's `<C-y>`
> (cursor-scoped) drive one shared vocabulary.
>
> Both are soft: without them everything else works unchanged.

---

## Documentation

Start at [docs/README.md](docs/README.md) — what's where, and which question
each page answers.

### The Basics

- [Installation](docs/installation.md) — requirements (Neovim 0.11+, the `lib.nvim` dependency), loading strategies, and every plugin manager.
- [Quickstart](docs/quickstart.md) — the first thing to run after installing.

### Configuration

- [What you get with the preset](docs/what-you-get.md) — the keys worth knowing on day one, if you turn `keymaps.preset` on.
- [All options](docs/configuration.md) — every `setup()` option and its default, the cycle packs, and the scope rules.
- [Command reference](docs/commands.md) — `:Cascade <subcommand>`, with usage and examples.
- [Bindings cheatsheet](docs/BINDINGS.md) — every keymap, user command and autocommand at a glance.
- [Keymaps](docs/keymaps.md) — the bindable action surface, for wiring your own keys.

### The Rest

- [What it does](docs/FEATURES/README.md) — one page per domain: cycling, lists, sequence renumbering, transposing, string-literal kinds, and what separates them.
- [Why it does it that way](docs/architecture.md) — the dispatch pattern, the five domains, and the `lib.nvim` boundary.
- [Workflow](docs/WORKFLOW.md) — which key to reach for when a line is *almost* the list item you want.
- [Integrations](docs/integrations.md) — the optional context-menu bridge, and why cycle/sequence/transpose are left out of it.
- [Health check](docs/health.md) — what `:checkhealth cascade` reports, line by line.
- [Contributing](docs/CONTRIBUTING.md) — ground rules and project layout.
- [Glossary](docs/GLOSSARY.md) — the words this plugin uses, with references.
- [Feedback](https://github.com/WKDSteve/cascade.nvim/issues) — bugs, features, usage questions; broader discussion fits the [discussions board](https://github.com/WKDSteve/cascade.nvim/discussions).

`:help cascade` is the same reference inside the editor.

---

## License

MIT — see [LICENSE](LICENSE).

<!-- connections:begin (written by the app-icons tool of the workshop; change integrations.json there, not this block) -->
## Connections

![cascade.nvim: what it uses and what uses it](assets/graphs/cascade.nvim.png)

**Uses**

- [markdown.nvim](https://github.com/WKDSteve/markdown.nvim): In markdown buffers, cascade.nvim consults the table mode of markdown.nvim (`markdown.core.table_mode`) before it acts. ([picture](assets/graphs/pair/cascade.nvim--markdown.nvim.png))
- [ui.nvim](https://github.com/WKDSteve/ui.nvim): cascade.nvim picks a value with `ui.kit.select` of ui.nvim when it is installed, and with `vim.ui.select` otherwise. ([picture](assets/graphs/pair/cascade.nvim--ui.nvim.png))
- [lib.nvim](https://github.com/WKDSteve/lib.nvim): the shared base of the plugins.

**Used by**

- [emojis.nvim](https://github.com/WKDSteve/emojis.nvim): emojis.nvim hands out `cascade_groups()` that can feed the cycle groups of cascade.nvim; its health check says whether cascade.nvim is there. ([picture](assets/graphs/pair/emojis.nvim--cascade.nvim.png))
- [tasks.nvim](https://github.com/WKDSteve/tasks.nvim): The task form of tasks.nvim cycles values with cascade.nvim when it is installed. ([picture](assets/graphs/pair/tasks.nvim--cascade.nvim.png))
- [ui.nvim](https://github.com/WKDSteve/ui.nvim): The right-click menu of ui.nvim shows a Cascade fly-out with the entries of cascade.nvim (`cascade.integrations.menu`) when it is installed. ([picture](assets/graphs/pair/ui.nvim--cascade.nvim.png))
<!-- connections:end -->
