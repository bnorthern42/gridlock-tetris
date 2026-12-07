-- tetris_canvas_popup.lua
-- Graphical Non-ASCII Tetris in a Floating 2D Canvas Popup

local core = gl.api or gl.core
local canvas_id = nil
local game_gen = 0
local alive = true

-- Board dimensions & pixel layout
local COLS = 10
local ROWS = 20
local CELL = 24
local BOARD_X = 20
local BOARD_Y = 20
local BOARD_W = COLS * CELL
local BOARD_H = ROWS * CELL
local HUD_X = BOARD_X + BOARD_W + 20
local HUD_W = 165

-- Colors (0xRRGGBBAA)
local C_BG        = 0x131620FF
local C_WELL_BG   = 0x191D2BFF
local C_GRID      = 0x23283BFF
local C_PANEL_BG  = 0x1C2030FF
local C_BORDER    = 0x3B4252FF
local C_TEXT      = 0xECEFF4FF
local C_MUTED     = 0x8892A6FF
local C_ACCENT    = 0x8BE9FDFF
local C_GHOST     = 0x4C566AFF
local C_BTN_BG    = 0x262C40FF
local C_BTN_BDR   = 0x4C566AFF
local C_OVER_BG   = 0x131620DD
local C_OVER_BDR  = 0xFF5555FF

-- Classic tetromino shapes (4 rotations each) + colors
local PIECES = {
  I = {
    color = 0x00E5FFFF,
    border = 0x80F2FFFF,
    rot = {
      { {0,1},{1,1},{2,1},{3,1} },
      { {2,0},{2,1},{2,2},{2,3} },
      { {0,2},{1,2},{2,2},{3,2} },
      { {1,0},{1,1},{1,2},{1,3} },
    },
  },
  O = {
    color = 0xFFD600FF,
    border = 0xFFEA80FF,
    rot = {
      { {1,0},{2,0},{1,1},{2,1} },
      { {1,0},{2,0},{1,1},{2,1} },
      { {1,0},{2,0},{1,1},{2,1} },
      { {1,0},{2,0},{1,1},{2,1} },
    },
  },
  T = {
    color = 0xBD93F9FF,
    border = 0xDEC9FCFF,
    rot = {
      { {1,0},{0,1},{1,1},{2,1} },
      { {1,0},{1,1},{2,1},{1,2} },
      { {0,1},{1,1},{2,1},{1,2} },
      { {1,0},{0,1},{1,1},{1,2} },
    },
  },
  S = {
    color = 0x50FA7BFF,
    border = 0xA8FDBDFF,
    rot = {
      { {1,0},{2,0},{0,1},{1,1} },
      { {1,0},{1,1},{2,1},{2,2} },
      { {1,1},{2,1},{0,2},{1,2} },
      { {0,0},{0,1},{1,1},{1,2} },
    },
  },
  Z = {
    color = 0xFF5555FF,
    border = 0xFFAAAAFF,
    rot = {
      { {0,0},{1,0},{1,1},{2,1} },
      { {2,0},{1,1},{2,1},{1,2} },
      { {0,1},{1,1},{1,2},{2,2} },
      { {1,0},{0,1},{1,1},{0,2} },
    },
  },
  J = {
    color = 0x4D88FFFF,
    border = 0xA6C4FFFF,
    rot = {
      { {0,0},{0,1},{1,1},{2,1} },
      { {1,0},{2,0},{1,1},{1,2} },
      { {0,1},{1,1},{2,1},{2,2} },
      { {1,0},{1,1},{0,2},{1,2} },
    },
  },
  L = {
    color = 0xFFB86CFF,
    border = 0xFFDCB6FF,
    rot = {
      { {2,0},{0,1},{1,1},{2,1} },
      { {1,0},{1,1},{1,2},{2,2} },
      { {0,1},{1,1},{2,1},{0,2} },
      { {0,0},{1,0},{1,1},{1,2} },
    },
  },
}

local PIECE_KEYS = { "I", "O", "T", "S", "Z", "J", "L" }

-- Game state
local board = {}
local cur = { kind = "T", r = 1, x = 3, y = 0 }
local next_kind = "I"
local score = 0
local lines = 0
local level = 1
local paused = false
local game_over = false
local bag = {}
local buttons = {}

math.randomseed(os.time())

local function next_from_bag()
  if #bag == 0 then
    for _, k in ipairs(PIECE_KEYS) do
      bag[#bag + 1] = k
    end
    for i = #bag, 2, -1 do
      local j = math.random(1, i)
      bag[i], bag[j] = bag[j], bag[i]
    end
  end
  return table.remove(bag)
end

local function clear_board()
  board = {}
  for y = 1, ROWS do
    board[y] = {}
    for x = 1, COLS do
      board[y][x] = nil
    end
  end
end

local function collides(kind, r, px, py)
  local shape = PIECES[kind].rot[r]
  for _, c in ipairs(shape) do
    local gx = px + c[1]
    local gy = py + c[2]
    if gx < 0 or gx >= COLS or gy >= ROWS then
      return true
    end
    if gy >= 0 and board[gy + 1][gx + 1] ~= nil then
      return true
    end
  end
  return false
end

local function spawn_piece()
  cur = { kind = next_kind, r = 1, x = 3, y = 0 }
  next_kind = next_from_bag()
  if collides(cur.kind, cur.r, cur.x, cur.y) then
    game_over = true
  end
end

local function lock_piece()
  local shape = PIECES[cur.kind].rot[cur.r]
  for _, c in ipairs(shape) do
    local gx = cur.x + c[1]
    local gy = cur.y + c[2]
    if gy >= 0 and gy < ROWS and gx >= 0 and gx < COLS then
      board[gy + 1][gx + 1] = cur.kind
    end
  end

  local cleared = 0
  local y = ROWS
  while y >= 1 do
    local full = true
    for x = 1, COLS do
      if board[y][x] == nil then
        full = false
        break
      end
    end
    if full then
      cleared = cleared + 1
      for pull = y, 2, -1 do
        board[pull] = board[pull - 1]
      end
      board[1] = {}
      for x = 1, COLS do
        board[1][x] = nil
      end
    else
      y = y - 1
    end
  end

  if cleared > 0 then
    local pts = { 100, 300, 500, 800 }
    score = score + (pts[cleared] or 800) * level
    lines = lines + cleared
    level = math.floor(lines / 10) + 1
  end

  spawn_piece()
end

local function ghost_y()
  local gy = cur.y
  while not collides(cur.kind, cur.r, cur.x, gy + 1) do
    gy = gy + 1
  end
  return gy
end

local function ensure_canvas()
  if not canvas_id then
    canvas_id = gl.ui.create_canvas("Tetris", "popup")
  end
  return canvas_id
end

local function draw_cell(cmds, px, py, size, kind)
  local p = PIECES[kind]
  local pad = 1
  cmds[#cmds + 1] = {
    op = "rect",
    x0 = px + pad, y0 = py + pad,
    x1 = px + size - pad, y1 = py + size - pad,
    rgba = p.color, filled = true,
  }
  cmds[#cmds + 1] = {
    op = "rect",
    x0 = px + pad, y0 = py + pad,
    x1 = px + size - pad, y1 = py + size - pad,
    rgba = p.border, filled = false, stroke_width = 1.5,
  }
end

local function render()
  local cid = ensure_canvas()
  local total_w = HUD_X + HUD_W + 20
  local total_h = BOARD_Y + BOARD_H + 20

  local cmds = {
    { op = "clear", rgba = C_BG },
    { op = "rect", x0 = 6, y0 = 6, x1 = total_w - 6, y1 = total_h - 6, rgba = C_BORDER, filled = false, stroke_width = 1.0 },
    { op = "rect", x0 = BOARD_X, y0 = BOARD_Y, x1 = BOARD_X + BOARD_W, y1 = BOARD_Y + BOARD_H, rgba = C_WELL_BG, filled = true },
  }

  for x = 1, COLS - 1 do
    local gx = BOARD_X + x * CELL
    cmds[#cmds + 1] = { op = "line", x0 = gx, y0 = BOARD_Y, x1 = gx, y1 = BOARD_Y + BOARD_H, rgba = C_GRID, stroke_width = 1.0 }
  end
  for y = 1, ROWS - 1 do
    local gy = BOARD_Y + y * CELL
    cmds[#cmds + 1] = { op = "line", x0 = BOARD_X, y0 = gy, x1 = BOARD_X + BOARD_W, y1 = gy, rgba = C_GRID, stroke_width = 1.0 }
  end

  for y = 1, ROWS do
    for x = 1, COLS do
      local k = board[y][x]
      if k then
        draw_cell(cmds, BOARD_X + (x - 1) * CELL, BOARD_Y + (y - 1) * CELL, CELL, k)
      end
    end
  end

  if not game_over then
    local gy = ghost_y()
    local shape = PIECES[cur.kind].rot[cur.r]
    for _, c in ipairs(shape) do
      local bx = cur.x + c[1]
      local by = gy + c[2]
      if by >= 0 then
        local px = BOARD_X + bx * CELL
        local py = BOARD_Y + by * CELL
        cmds[#cmds + 1] = {
          op = "rect",
          x0 = px + 3, y0 = py + 3, x1 = px + CELL - 3, y1 = py + CELL - 3,
          rgba = C_GHOST, filled = false, stroke_width = 1.5,
        }
      end
    end

    for _, c in ipairs(shape) do
      local bx = cur.x + c[1]
      local by = cur.y + c[2]
      if by >= 0 then
        draw_cell(cmds, BOARD_X + bx * CELL, BOARD_Y + by * CELL, CELL, cur.kind)
      end
    end
  end

  cmds[#cmds + 1] = {
    op = "rect", x0 = BOARD_X, y0 = BOARD_Y, x1 = BOARD_X + BOARD_W, y1 = BOARD_Y + BOARD_H,
    rgba = C_ACCENT, filled = false, stroke_width = 1.5,
  }

  -- Right HUD: Next Piece box
  local next_box_y = BOARD_Y
  local next_box_h = 112
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = next_box_y, x1 = HUD_X + HUD_W, y1 = next_box_y + next_box_h, rgba = C_PANEL_BG, filled = true }
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = next_box_y, x1 = HUD_X + HUD_W, y1 = next_box_y + next_box_h, rgba = C_BORDER, filled = false, stroke_width = 1.0 }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = next_box_y + 20, rgba = C_MUTED, text = "NEXT PIECE" }

  local nshape = PIECES[next_kind].rot[1]
  local pcell = 20
  local preview_ox = HUD_X + 42
  local preview_oy = next_box_y + 36
  for _, c in ipairs(nshape) do
    draw_cell(cmds, preview_ox + c[1] * pcell, preview_oy + c[2] * pcell, pcell, next_kind)
  end

  -- Right HUD: Score / Level / Lines
  local stat_y = next_box_y + next_box_h + 12
  local stat_h = 128
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = stat_y, x1 = HUD_X + HUD_W, y1 = stat_y + stat_h, rgba = C_PANEL_BG, filled = true }
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = stat_y, x1 = HUD_X + HUD_W, y1 = stat_y + stat_h, rgba = C_BORDER, filled = false, stroke_width = 1.0 }

  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 22, rgba = C_MUTED, text = "SCORE" }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 40, rgba = C_TEXT, text = tostring(score) }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 64, rgba = C_MUTED, text = "LEVEL" }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 82, rgba = C_ACCENT, text = tostring(level) }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 106, rgba = C_MUTED, text = "LINES: " .. tostring(lines) }

  -- Right HUD: Clickable Control Pad
  buttons = {}
  local pad_y = stat_y + stat_h + 12
  local bw = math.floor((HUD_W - 6) / 2)
  local bh = 30

  local function add_btn(bx, by, w, h, label, action_id)
    cmds[#cmds + 1] = { op = "rect", x0 = bx, y0 = by, x1 = bx + w, y1 = by + h, rgba = C_BTN_BG, filled = true }
    cmds[#cmds + 1] = { op = "rect", x0 = bx, y0 = by, x1 = bx + w, y1 = by + h, rgba = C_BTN_BDR, filled = false, stroke_width = 1.0 }
    cmds[#cmds + 1] = { op = "text", x0 = bx + 10, y0 = by + 20, rgba = C_TEXT, text = label }
    buttons[#buttons + 1] = { x0 = bx, y0 = by, x1 = bx + w, y1 = by + h, action = action_id }
  end

  add_btn(HUD_X,          pad_y,            bw, bh, "< Left",  "left")
  add_btn(HUD_X + bw + 6, pad_y,            bw, bh, "Right >", "right")
  add_btn(HUD_X,          pad_y + bh + 6,   bw, bh, "Rotate",  "rotate")
  add_btn(HUD_X + bw + 6, pad_y + bh + 6,   bw, bh, "Drop v",  "soft")
  add_btn(HUD_X,          pad_y + (bh+6)*2, HUD_W, bh, "Hard Drop (Space)", "hard")
  add_btn(HUD_X,          pad_y + (bh+6)*3, bw, bh, paused and "Resume" or "Pause", "pause")
  add_btn(HUD_X + bw + 6, pad_y + (bh+6)*3, bw, bh, "Restart", "restart")

  if paused and not game_over then
    cmds[#cmds + 1] = { op = "rect", x0 = BOARD_X + 24, y0 = BOARD_Y + 190, x1 = BOARD_X + BOARD_W - 24, y1 = BOARD_Y + 250, rgba = C_OVER_BG, filled = true }
    cmds[#cmds + 1] = { op = "rect", x0 = BOARD_X + 24, y0 = BOARD_Y + 190, x1 = BOARD_X + BOARD_W - 24, y1 = BOARD_Y + 250, rgba = C_ACCENT, filled = false, stroke_width = 2.0 }
    cmds[#cmds + 1] = { op = "text", x0 = BOARD_X + 76, y0 = BOARD_Y + 225, rgba = C_ACCENT, text = "PAUSED" }
  elseif game_over then
    cmds[#cmds + 1] = { op = "rect", x0 = BOARD_X + 16, y0 = BOARD_Y + 175, x1 = BOARD_X + BOARD_W - 16, y1 = BOARD_Y + 265, rgba = C_OVER_BG, filled = true }
    cmds[#cmds + 1] = { op = "rect", x0 = BOARD_X + 16, y0 = BOARD_Y + 175, x1 = BOARD_X + BOARD_W - 16, y1 = BOARD_Y + 265, rgba = C_OVER_BDR, filled = false, stroke_width = 2.0 }
    cmds[#cmds + 1] = { op = "text", x0 = BOARD_X + 58, y0 = BOARD_Y + 210, rgba = C_OVER_BDR, text = "GAME OVER" }
    cmds[#cmds + 1] = { op = "text", x0 = BOARD_X + 34, y0 = BOARD_Y + 238, rgba = C_TEXT, text = "Click Restart or 'r'" }
  end

  gl.ui.canvas_draw(cid, cmds)
end

local function move_horiz(dx)
  if paused or game_over then return end
  if not collides(cur.kind, cur.r, cur.x + dx, cur.y) then
    cur.x = cur.x + dx
    render()
  end
end

local function rotate_cw()
  if paused or game_over then return end
  local nr = (cur.r % 4) + 1
  for _, kick in ipairs({ 0, -1, 1, -2, 2 }) do
    if not collides(cur.kind, nr, cur.x + kick, cur.y) then
      cur.r = nr
      cur.x = cur.x + kick
      render()
      return
    end
  end
end

local function soft_drop()
  if paused or game_over then return end
  if not collides(cur.kind, cur.r, cur.x, cur.y + 1) then
    cur.y = cur.y + 1
    score = score + 1
  else
    lock_piece()
  end
  render()
end

local function hard_drop()
  if paused or game_over then return end
  local gy = ghost_y()
  score = score + (gy - cur.y) * 2
  cur.y = gy
  lock_piece()
  render()
end

local function restart_game()
  game_gen = game_gen + 1
  clear_board()
  bag = {}
  score = 0
  lines = 0
  level = 1
  paused = false
  game_over = false
  next_kind = next_from_bag()
  spawn_piece()
  render()

  local my_gen = game_gen
  local function tick()
    if not alive or my_gen ~= game_gen then return end
    if not paused and not game_over then
      if not collides(cur.kind, cur.r, cur.x, cur.y + 1) then
        cur.y = cur.y + 1
      else
        lock_piece()
      end
      render()
    end
    local delay_ms = math.max(90, 520 - (level - 1) * 40)
    if core and core.defer_fn then
      core.defer_fn(delay_ms, tick)
    end
  end

  if core and core.defer_fn then
    core.defer_fn(520, tick)
  end
end

local function handle_action(act)
  if act == "left" then move_horiz(-1)
  elseif act == "right" then move_horiz(1)
  elseif act == "rotate" then rotate_cw()
  elseif act == "soft" then soft_drop()
  elseif act == "hard" then hard_drop()
  elseif act == "pause" then
    if not game_over then
      paused = not paused
      render()
    end
  elseif act == "restart" then
    restart_game()
  end
end

local cid = ensure_canvas()

-- On-canvas button clicks
gl.ui.canvas_on_click(cid, function(ev)
  for _, b in ipairs(buttons) do
    if ev.x >= b.x0 and ev.x <= b.x1 and ev.y >= b.y0 and ev.y <= b.y1 then
      handle_action(b.action)
      break
    end
  end
end)

-- Direct keyboard handler when the floating canvas popup has focus
if gl.ui.canvas_on_key then
  gl.ui.canvas_on_key(cid, function(ev)
    local k = tostring(ev.key or ""):lower()
    if k == "left" or k == "a" or k == "h" then handle_action("left")
    elseif k == "right" or k == "d" or k == "l" then handle_action("right")
    elseif k == "up" or k == "w" or k == "k" or k == "x" then handle_action("rotate")
    elseif k == "down" or k == "s" or k == "j" then handle_action("soft")
    elseif k == " " or k == "space" then handle_action("hard")
    elseif k == "p" then handle_action("pause")
    elseif k == "r" then handle_action("restart")
    end
  end)
end

-- Editor Normal-mode keymaps (when editor has focus)
gl.keymap.register_command("tetris.left",    "Tetris: Move Left",  function() handle_action("left") end)
gl.keymap.register_command("tetris.right",   "Tetris: Move Right", function() handle_action("right") end)
gl.keymap.register_command("tetris.rotate",  "Tetris: Rotate",     function() handle_action("rotate") end)
gl.keymap.register_command("tetris.soft",    "Tetris: Soft Drop",  function() handle_action("soft") end)
gl.keymap.register_command("tetris.hard",    "Tetris: Hard Drop",  function() handle_action("hard") end)
gl.keymap.register_command("tetris.pause",   "Tetris: Pause",      function() handle_action("pause") end)
gl.keymap.register_command("tetris.restart", "Tetris: Restart",    function() handle_action("restart") end)

gl.keymap.set("normal", "h",       "tetris.left")
gl.keymap.set("normal", "l",       "tetris.right")
gl.keymap.set("normal", "k",       "tetris.rotate")
gl.keymap.set("normal", "j",       "tetris.soft")
gl.keymap.set("normal", "<Space>", "tetris.hard")
gl.keymap.set("normal", "p",       "tetris.pause")
gl.keymap.set("normal", "r",       "tetris.restart")

restart_game()