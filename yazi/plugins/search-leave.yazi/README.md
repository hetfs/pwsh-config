# search-leave.yazi

A [Yazi](https://github.com/sxyazi/yazi) plugin that leaves a search results page while preserving the currently hovered target.

Unlike the built-in `leave` command, `search-leave` reveals the hovered search result in its actual parent directory, so the same file remains hovered after leaving the search page. Outside a search page, it falls back to the normal `leave` command.

## Features

- Leave `fd` and `rg` search results without losing the hovered target
- Reveal the target in its actual parent directory
- Behave like Yazi's built-in `leave` command outside search pages
- Lightweight and dependency-free

## Requirements

- [Yazi](https://github.com/sxyazi/yazi) v26.8.15+

## Installation

Install with the Yazi package manager:

```sh
ya pkg add ownself/search-leave
```

Or clone the repository into your Yazi plugins directory:

```sh
git clone https://github.com/ownself/search-leave.yazi.git ~/.config/yazi/plugins/search-leave.yazi
```

## Configuration

For the most natural experience, map `h` to the plugin in `~/.config/yazi/keymap.toml`:

```toml
[mgr]
prepend_keymap = [
  { on = "h", run = "plugin search-leave", desc = "Leave and preserve the searched target" },
]
```

This replaces the default `h` behavior with `search-leave`. The plugin still performs the normal `leave` action when you are not on a search page.

If you already have a `[mgr]` section, add only the inline keymap entry to its existing `prepend_keymap` array.

## Usage

1. Start a search in Yazi using `fd` or `rg`.
2. Hover the result you want to locate.
3. Press `h` (or your configured key).
4. Yazi leaves the search page, opens the target's parent directory, and keeps the target hovered.

## License

MIT License. See [LICENSE](LICENSE) for details.
