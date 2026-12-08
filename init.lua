-- tetris_canvas_popup.lua
-- Graphical Non-ASCII Tetris in a Floating 2D Canvas Popup

local M = {}
M.popup = nil
M.canvas = nil
M.timer = nil

local AUTO_OPEN = false

-- Board dimensions & pixel layout (explicit compact popup size)
local POPUP_W = 430
local POPUP_H = 512

local COLS = 10
local ROWS = 20
local CELL = 24
local BOARD_X = 16
local BOARD_Y = 16
local BOARD_W = COLS * CELL -- 240
local BOARD_H = ROWS * CELL -- 480
local HUD_X = BOARD_X + BOARD_W + 16 -- 272
local HUD_W = POPUP_W - HUD_X - 16 -- 142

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

local start_timer -- forward declaration
local render      -- forward declaration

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
    local old_level = level
    level = math.floor(lines / 10) + 1
    if level ~= old_level and not paused and not game_over then
      start_timer()
    end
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

function render()
  local cid = M.canvas or "Tetris"
  local total_w = POPUP_W
  local total_h = POPUP_H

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
  local next_box_h = 105
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = next_box_y, x1 = HUD_X + HUD_W, y1 = next_box_y + next_box_h, rgba = C_PANEL_BG, filled = true }
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = next_box_y, x1 = HUD_X + HUD_W, y1 = next_box_y + next_box_h, rgba = C_BORDER, filled = false, stroke_width = 1.0 }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = next_box_y + 20, rgba = C_MUTED, text = "NEXT PIECE" }

  local nshape = PIECES[next_kind].rot[1]
  local pcell = 18
  local preview_ox = HUD_X + math.floor((HUD_W - 4 * pcell) / 2)
  local preview_oy = next_box_y + 36
  for _, c in ipairs(nshape) do
    draw_cell(cmds, preview_ox + c[1] * pcell, preview_oy + c[2] * pcell, pcell, next_kind)
  end

  -- Right HUD: Score / Level / Lines
  local stat_y = next_box_y + next_box_h + 10
  local stat_h = 118
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = stat_y, x1 = HUD_X + HUD_W, y1 = stat_y + stat_h, rgba = C_PANEL_BG, filled = true }
  cmds[#cmds + 1] = { op = "rect", x0 = HUD_X, y0 = stat_y, x1 = HUD_X + HUD_W, y1 = stat_y + stat_h, rgba = C_BORDER, filled = false, stroke_width = 1.0 }

  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 22, rgba = C_MUTED, text = "SCORE" }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 40, rgba = C_TEXT, text = tostring(score) }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 64, rgba = C_MUTED, text = "LEVEL" }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 82, rgba = C_ACCENT, text = tostring(level) }
  cmds[#cmds + 1] = { op = "text", x0 = HUD_X + 12, y0 = stat_y + 104, rgba = C_MUTED, text = "LINES: " .. tostring(lines) }

  -- Right HUD: Clickable Control Pad
  buttons = {}
  local pad_y = stat_y + stat_h + 10
  local bw = math.floor((HUD_W - 6) / 2)
  local bh = 28

  local function add_btn(bx, by, w, h, label, action_id)
    cmds[#cmds + 1] = { op = "rect", x0 = bx, y0 = by, x1 = bx + w, y1 = by + h, rgba = C_BTN_BG, filled = true }
    cmds[#cmds + 1] = { op = "rect", x0 = bx, y0 = by, x1 = bx + w, y1 = by + h, rgba = C_BTN_BDR, filled = false, stroke_width = 1.0 }
    cmds[#cmds + 1] = { op = "text", x0 = bx + 8, y0 = by + 19, rgba = C_TEXT, text = label }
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
    cmds[#cmds + 1] = { op = "text", x0 = BOARD_X + 70, y0 = BOARD_Y + 225, rgba = C_ACCENT, text = "PAUSED" }
  elseif game_over then
    cmds[#cmds + 1] = { op = "rect", x0 = BOARD_X + 16, y0 = BOARD_Y + 175, x1 = BOARD_X + BOARD_W - 16, y1 = BOARD_Y + 265, rgba = C_OVER_BG, filled = true }
    cmds[#cmds + 1] = { op = "rect", x0 = BOARD_X + 16, y0 = BOARD_Y + 175, x1 = BOARD_X + BOARD_W - 16, y1 = BOARD_Y + 265, rgba = C_OVER_BDR, filled = false, stroke_width = 2.0 }
    cmds[#cmds + 1] = { op = "text", x0 = BOARD_X + 54, y0 = BOARD_Y + 210, rgba = C_OVER_BDR, text = "GAME OVER" }
    cmds[#cmds + 1] = { op = "text", x0 = BOARD_X + 30, y0 = BOARD_Y + 238, rgba = C_TEXT, text = "Click Restart or 'r'" }
  end

  if gl and gl.ui and gl.ui.canvas_draw then
    gl.ui.canvas_draw(cid, cmds)
  end
end

local function close_game()
  if M.timer then
    M.timer:stop()
    M.timer = nil
  end
  local p = M.popup
  M.popup = nil
  M.canvas = nil
  if p then
    p:close()
  end
end

local function focus_popup()
  if M.popup and M.popup.focus then
    pcall(function() M.popup:focus() end)
  elseif M.canvas and type(M.canvas) == "table" and M.canvas.focus then
    pcall(function() M.canvas:focus() end)
  end
  if gl and gl.core and gl.core.set_timeout then
    gl.core.set_timeout(0, function()
      if M.popup and M.popup.focus then
        pcall(function() M.popup:focus() end)
      elseif M.canvas and type(M.canvas) == "table" and M.canvas.focus then
        pcall(function() M.canvas:focus() end)
      end
    end)
  end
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

function start_timer()
  if M.timer then
    if M.timer.stop then
      M.timer:stop()
    end
    M.timer = nil
  end

  local function tick()
    if paused or game_over then return end
    if not collides(cur.kind, cur.r, cur.x, cur.y + 1) then
      cur.y = cur.y + 1
    else
      lock_piece()
    end
    render()
  end

  local delay_ms = math.max(90, 520 - (level - 1) * 40)

  if gl and gl.core and gl.core.set_interval then
    local handle = gl.core.set_interval(delay_ms, tick)
    if handle and (type(handle) == "userdata" or (type(handle) == "table" and handle.stop)) then
      M.timer = handle
    elseif handle then
      M.timer = {
        _id = handle,
        stop = function(self)
          if gl and gl.core and gl.core.clear_interval and self._id then
            gl.core.clear_interval(self._id)
          end
        end
      }
    end
  end

  if not M.timer then
    local stopped = false
    local timer_obj = {
      stop = function(self)
        stopped = true
      end
    }
    local function runner()
      if stopped then return end
      tick()
      local next_delay = math.max(90, 520 - (level - 1) * 40)
      if not stopped then
        if gl and gl.core and gl.core.set_timeout then
          gl.core.set_timeout(next_delay, runner)
        elseif gl and (gl.api or gl.core) and (gl.api or gl.core).defer_fn then
          (gl.api or gl.core).defer_fn(next_delay, runner)
        end
      end
    end
    if gl and gl.core and gl.core.set_timeout then
      gl.core.set_timeout(delay_ms, runner)
      M.timer = timer_obj
    elseif gl and (gl.api or gl.core) and (gl.api or gl.core).defer_fn then
      (gl.api or gl.core).defer_fn(delay_ms, runner)
      M.timer = timer_obj
    end
  end
end

local function restart_game()
  clear_board()
  bag = {}
  score = 0
  lines = 0
  level = 1
  paused = false
  game_over = false
  next_kind = next_from_bag()
  spawn_piece()
  start_timer()
  render()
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

local function handle_key(key)
  local k_raw = key
  if type(key) == "table" and key.key then
    k_raw = key.key
  end
  local k_str = tostring(k_raw or "")
  local k = k_str:lower()

  if k_str == "Escape" or k_str == "Esc" or k == "escape" or k == "esc" or k == "q" then
    close_game()
    return
  end

  if k == "left" or k == "a" or k == "h" then
    handle_action("left")
  elseif k == "right" or k == "d" or k == "l" then
    handle_action("right")
  elseif k == "up" or k == "w" or k == "k" or k == "x" then
    handle_action("rotate")
  elseif k == "down" or k == "s" or k == "j" then
    handle_action("soft")
  elseif k == " " or k == "space" then
    handle_action("hard")
  elseif k == "p" then
    handle_action("pause")
  elseif k == "r" then
    handle_action("restart")
  end
end

local function ensure_window_and_canvas()
  local cid = M.canvas or "Tetris"

  local popup_opts = {
    title = "Tetris",
    width = POPUP_W,
    height = POPUP_H,
    on_close = close_game,
    on_key = handle_key,
  }

  if not M.popup and gl and gl.ui and gl.ui.create_popup then
    local ok, p = pcall(gl.ui.create_popup, popup_opts)
    if ok and p then
      M.popup = p
    else
      local ok2, p2 = pcall(gl.ui.create_popup, "Tetris", POPUP_W, POPUP_H, popup_opts)
      if ok2 and p2 then
        M.popup = p2
      end
    end
  end

  if not M.canvas and gl and gl.ui and gl.ui.create_canvas then
    local ok, c = pcall(gl.ui.create_canvas, "Tetris", "popup", POPUP_W, POPUP_H)
    if ok and c then
      M.canvas = c
      cid = c
    else
      local ok2, c2 = pcall(gl.ui.create_canvas, {
        title = "Tetris",
        target = "popup",
        width = POPUP_W,
        height = POPUP_H,
      })
      if ok2 and c2 then
        M.canvas = c2
        cid = c2
      end
    end
  end

  if not M.canvas then
    M.canvas = cid
  end

  if not M.popup then
    M.popup = {
      close = function(self)
        if gl and gl.ui and gl.ui.close_popup then
          gl.ui.close_popup("Tetris")
        elseif gl and gl.ui and gl.ui.close_canvas and M.canvas then
          gl.ui.close_canvas(M.canvas)
        end
      end,
      focus = function(self)
        if gl and gl.ui and gl.ui.focus_popup then
          gl.ui.focus_popup("Tetris")
        elseif gl and gl.ui and gl.ui.focus_canvas and M.canvas then
          gl.ui.focus_canvas(M.canvas)
        end
      end,
      on_close = close_game,
      on_key = handle_key,
    }
  else
    if type(M.popup) == "table" then
      M.popup.on_close = close_game
      M.popup.on_key = handle_key
      if not M.popup.close and gl and gl.ui and gl.ui.close_popup then
        M.popup.close = function(self) gl.ui.close_popup("Tetris") end
      end
      if not M.popup.focus and gl and gl.ui and gl.ui.focus_popup then
        M.popup.focus = function(self) gl.ui.focus_popup("Tetris") end
      end
    else
      pcall(function() M.popup.on_close = close_game end)
      pcall(function() M.popup.on_key = handle_key end)
    end
  end

  if gl and gl.ui and gl.ui.canvas_on_click then
    gl.ui.canvas_on_click(cid, function(ev)
      for _, b in ipairs(buttons) do
        if ev.x >= b.x0 and ev.x <= b.x1 and ev.y >= b.y0 and ev.y <= b.y1 then
          handle_action(b.action)
          focus_popup()
          break
        end
      end
    end)
  end

  if gl and gl.ui and gl.ui.canvas_on_key then
    gl.ui.canvas_on_key(cid, function(ev)
      handle_key(ev)
    end)
  end

  return cid
end

function M.open()
  if M.popup then
    if M.popup.focus then
      M.popup:focus()
    end
    render()
    return
  end

  clear_board()
  bag = {}
  score = 0
  lines = 0
  level = 1
  paused = false
  game_over = false
  next_kind = next_from_bag()
  spawn_piece()

  ensure_window_and_canvas()
  start_timer()
  render()

  if M.popup and M.popup.focus then
    M.popup:focus()
  end
  if gl and gl.core and gl.core.set_timeout then
    gl.core.set_timeout(0, function()
      if M.popup then
        M.popup:focus()
      end
    end)
  end
end

function M.shutdown()
  close_game()
end

function M.setup()
  if gl and gl.keymap and gl.keymap.register_command then
    gl.keymap.register_command("tetris.open", "Open Tetris", M.open)
    gl.keymap.register_command("tetris.left", "Tetris: Move Left", function() handle_action("left") end)
    gl.keymap.register_command("tetris.right", "Tetris: Move Right", function() handle_action("right") end)
    gl.keymap.register_command("tetris.rotate", "Tetris: Rotate", function() handle_action("rotate") end)
    gl.keymap.register_command("tetris.soft", "Tetris: Soft Drop", function() handle_action("soft") end)
    gl.keymap.register_command("tetris.hard", "Tetris: Hard Drop", function() handle_action("hard") end)
    gl.keymap.register_command("tetris.pause", "Tetris: Pause", function() handle_action("pause") end)
    gl.keymap.register_command("tetris.restart", "Tetris: Restart", function() handle_action("restart") end)
  end

  if gl and gl.keymap then
    if gl.keymap.bind then
      gl.keymap.bind("normal", "<leader>gt", "tetris.open")
    elseif gl.keymap.set then
      gl.keymap.set("normal", "<leader>gt", "tetris.open")
    end
  end

  if AUTO_OPEN then
    if gl and gl.core and gl.core.set_timeout then
      gl.core.set_timeout(0, M.open)
    end
  end
end

return M
