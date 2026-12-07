# GridLock Tetris

A playable, non-ASCII Tetris plugin implemented in Lua for the [GridLock IDE](https://github.com/bnorthern42/GridLock). It renders directly inside a floating retained-mode 2D canvas popup, providing a classic falling-block puzzle game while waiting for compilation jobs, long test suites, or remote Slurm queue allocations.

---
![Output](Tetris.png)
---

## Features

- Non-ASCII Retained-Mode Canvas: Built using GridLock's `gl.ui.create_canvas` and vector drawing primitives (`rect`, `line`, `text`).
- Standard 7-Bag Randomizer: Fair piece distribution preventing long droughts of any tetromino.
- Classic Tetromino Set: Standard implementations of I, O, T, S, Z, J, and L pieces with distinctive color styling, outline highlights, and 4-way rotation.
- Wall Kick Recovery: Simple horizontal kick checks during rotation to prevent pieces from getting trapped against walls or settled blocks.
- Ghost Piece Projection: Real-time landing silhouette showing the exact destination before dropping.
- Level and Gravity Scaling: Dynamic tick rate increases as lines are cleared, accelerating piece drop times from 520 ms down to 90 ms.
- Side HUD Panel:
  - Next Piece Preview box.
  - Live Score, Level, and Line statistics.
  - Interactive clickable touch/mouse buttons.
  - Modal overlay dialogs for Paused and Game Over states.
- Multiple Input Modalities: Full control support via on-canvas clicks, direct keyboard events when the popup has focus, and global editor normal-mode keybindings.

## Requirements

- GridLock IDE (Plugin ABI Version 2.0.0 or later)
- Lua / LuaJIT scripting runtime (provided by the GridLock host)

## Installation

### Method 1: GridLock Plugin Configuration

Add the plugin to your GridLock configuration file (`plugins.toml`):

```toml
[[plugins]]
id = "org.gridlock.tetris"
source = "github:bnorthern42/gridlock-tetris"
```

### Method 2: Manual Installation

Clone or symlink the repository into your local GridLock plugins directory:

```bash
# Clone directly into the user plugins directory
git clone https://github.com/bnorthern42/gridlock-tetris.git ~/.config/gridlock/plugins/gridlock-tetris
```

Once installed, start or reload GridLock. The plugin registers automatically via its `plugin.toml` manifest and launches the game canvas.

## Controls

The game can be controlled via on-screen buttons, direct keyboard input while the canvas popup is focused, or via Vim-style normal-mode editor bindings.

### Control Reference

| Action | Canvas Focus Keys | Editor Normal Mode | On-Screen Button |
|---|---|---|---|
| Move Left | Left Arrow / A / H | `h` (`tetris.left`) | `< Left` |
| Move Right | Right Arrow / D / L | `l` (`tetris.right`) | `Right >` |
| Rotate Clockwise | Up Arrow / W / K / X | `k` (`tetris.rotate`) | `Rotate` |
| Soft Drop | Down Arrow / S / J | `j` (`tetris.soft`) | `Drop v` |
| Hard Drop | Space | `<Space>` (`tetris.hard`) | `Hard Drop (Space)` |
| Pause / Resume | P | `p` (`tetris.pause`) | `Pause` / `Resume` |
| Restart Game | R | `r` (`tetris.restart`) | `Restart` |

### Registered Command Identifiers

You can bind custom keys to the registered commands in your GridLock keymap configuration:

- `tetris.left`: Move the current piece left by one cell.
- `tetris.right`: Move the current piece right by one cell.
- `tetris.rotate`: Rotate the current piece 90 degrees clockwise.
- `tetris.soft`: Soft drop the current piece by one cell (+1 score).
- `tetris.hard`: Instantly drop and lock the current piece (+2 score per dropped cell).
- `tetris.pause`: Toggle pause state.
- `tetris.restart`: Reset the board and begin a new game session.

## Mechanics and Scoring

### Scoring Rules

Points scale dynamically with the current level:

| Clear Type | Points Awarded |
|---|---|
| 1 Line (Single) | 100 x Level |
| 2 Lines (Double) | 300 x Level |
| 3 Lines (Triple) | 500 x Level |
| 4 Lines (Tetris) | 800 x Level |
| Soft Drop | 1 point per row |
| Hard Drop | 2 points per row |

### Level Progression

- Every 10 cleared lines advances the player to the next level: `Level = floor(Lines / 10) + 1`.
- The gravity delay decreases according to: `delay_ms = max(90, 520 - (level - 1) * 40)`.

## Project Structure

```
gridlock-tetris/
├── init.lua        # Main plugin script, game loop, renderer, and keymap hooks
├── plugin.toml     # GridLock plugin manifest (ABI v2.0.0 metadata)
└── README.md       # Documentation
```

## License

This project is licensed under the MIT License. See `plugin.toml` for metadata.
