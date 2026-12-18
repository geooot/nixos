-- Hyprland 0.57 Lua config. Installed to ~/.config/hypr/hyprland.lua by
-- hyprland/home.nix, which substitutes the placeholder tokens below
-- (store paths, stylix colors, cursor) via replaceVars.
-- Keybinds are ported from the niri binds in home-manager/home.nix.

------------------
---- MONITORS ----
------------------

hl.monitor({ output = "DP-1", mode = "2560x1440", position = "0x0", scale = 1 })
hl.monitor({ output = "DP-3", mode = "2560x1440", position = "2560x0", scale = 1 })
hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1.2 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

---------------------
---- MY PROGRAMS ----
---------------------

local home = os.getenv("HOME")
local terminal = "@kitty@"
local browser = "@firefox@"
local fileManager = terminal .. " -e @yazi@"
local locker = "@hyprlock@"
local quickshell = "@quickshell@"
local screenshots = home .. "/Pictures/Screenshots"

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("NIXOS_OZONE_WL", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
  general = {
    gaps_in = 4,
    gaps_out = 4,
    border_size = 2,
    col = {
      active_border = "rgb(@accent@)",
      inactive_border = "rgb(@inactive@)",
    },
    resize_on_border = true,
    extend_border_grab_area = 8,
    hover_icon_on_border = true,
    allow_tearing = true,
    layout = "dwindle",
  },
  decoration = {
    rounding = 0,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    -- Shown only on floating windows; see the floating-shadow rule.
    shadow = { enabled = true, range = 16, render_power = 3, color = "rgba(00000035)" },
    blur = { enabled = false },
  },
  animations = { enabled = true },
  dwindle = {
    preserve_split = true,
  },
  scrolling = {
    column_width = 0.66667,
    fullscreen_on_one_column = false,
    focus_fit_method = 1,
    explicit_column_widths = "0.33333, 0.5, 0.66667, 1.0",
  },
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    -- Allow switching focus to another window when a window is maximized/fullscreen
    -- (1 = new focused window takes over maximized/fullscreen; matches Omarchy).
    on_focus_under_fullscreen = 1,
    focus_on_activate = true,
  },
  xwayland = { force_zero_scaling = true },
})

hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 1, bezier = "quick" })
hl.animation({ leaf = "windows", enabled = true, speed = 1, bezier = "quick" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 1, bezier = "quick", style = "popin 95%" })
hl.animation({ leaf = "workspaces", enabled = false })

---------------
---- INPUT ----
---------------

hl.config({
  input = {
    kb_layout = "us",
    repeat_delay = 200,
    sensitivity = 0,
    touchpad = {
      disable_while_typing = false,
      natural_scroll = true,
      scroll_factor = 1,
      clickfinger_behavior = 1,
    },
  },
})

-- Logitech mouse via USB receiver (name from `hyprctl devices`): slower
-- than default, without touching the touchpad or other devices.
hl.device({
  name = "logitech-usb-receiver-mouse",
  sensitivity = -0.3,
})

--------------------------------------------
---- WORKSPACE LAYOUTS ----
---- per-workspace: dwindle / scrolling, persisted ----
--------------------------------------------

local state_dir = (os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")) .. "/hypr"
os.execute('mkdir -p "' .. state_dir .. '"')
local layouts_file = state_dir .. "/layouts.json"

local mode_labels = { dwindle = "Tiling", scrolling = "Scrolling" }
local mode_order = { "dwindle", "scrolling" }

-- Workspaces without an entry in `modes` follow `default_mode`.
local modes = {}
local default_mode = "dwindle"

local function save_modes()
  local parts = {}
  for id, mode in pairs(modes) do
    parts[#parts + 1] = '"' .. id .. '":"' .. mode .. '"'
  end
  table.sort(parts)
  table.insert(parts, 1, '"default":"' .. default_mode .. '"')
  local f = io.open(layouts_file, "w")
  if f then
    f:write("{" .. table.concat(parts, ",") .. "}")
    f:close()
  end
end

local function load_modes()
  local f = io.open(layouts_file, "r")
  if not f then
    return
  end
  local content = f:read("*a") or ""
  f:close()
  local saved = {}
  for key, mode in string.gmatch(content, '"(%w+)":"(%a+)"') do
    if mode_labels[mode] then
      if key == "default" then
        default_mode = mode
      elseif tonumber(key) and tonumber(key) >= 1 then
        saved[tonumber(key)] = mode
      end
    end
  end
  for id, mode in pairs(saved) do
    if mode ~= default_mode then
      modes[id] = mode
    end
  end
end

local function mode_of_id(id)
  id = tonumber(id)
  if id == nil or id < 1 then
    return nil
  end
  return modes[id] or default_mode
end

local function mode_of(ws)
  if ws == nil then
    return default_mode
  end
  return mode_of_id(ws.id) or default_mode
end

local function work_area(mon)
  local scale = mon.scale or 1
  local width = math.floor(mon.width / scale)
  local height = math.floor(mon.height / scale)
  if (mon.transform or 0) % 2 == 1 then
    width, height = height, width
  end
  local res = mon.reserved or {}
  local rleft = res.left or 0
  local rtop = res.top or 0
  return {
    x = (mon.x or 0) + rleft,
    y = (mon.y or 0) + rtop,
    w = width - rleft - (res.right or 0),
    h = height - rtop - (res.bottom or 0),
  }
end

local function notify_layout(title, mode)
  hl.exec_cmd('notify-send -t 1200 -r 69 "' .. title .. '" "' .. (mode_labels[mode] or mode) .. '"')
end

local function set_mode(ws, mode)
  if ws == nil or ws.id < 1 then
    return
  end
  hl.workspace_rule({ workspace = tostring(ws.id), layout = mode })
  if mode == default_mode then
    modes[ws.id] = nil
  else
    modes[ws.id] = mode
  end
  save_modes()
  notify_layout("Workspace layout", mode)
end

function CycleWorkspaceLayout(dir)
  local ws = hl.get_active_workspace()
  if ws == nil or ws.id < 1 then
    return
  end
  local cur = mode_of(ws)
  local idx = 1
  for i, m in ipairs(mode_order) do
    if m == cur then
      idx = i
    end
  end
  idx = ((idx - 1 + dir) % #mode_order) + 1
  set_mode(ws, mode_order[idx])
end

-- Change the layout of workspaces without one of their own. Workspaces with
-- windows (including minimized ones) keep the layout they have now.
-- Run via `hypr-layout-default <mode>`.
function SetDefaultLayout(mode)
  if not mode_labels[mode] then
    return
  end
  local busy = {}
  for _, ws in ipairs(hl.get_workspaces()) do
    if ws.id >= 1 and #hl.get_workspace_windows(ws) > 0 then
      busy[ws.id] = true
    end
  end
  for _, w in ipairs(hl.get_windows()) do
    for _, t in ipairs(w.tags or {}) do
      local origin = tonumber(string.match(t, "^minimized%-from%-(%d+)$"))
      if origin then
        busy[origin] = true
      end
    end
  end
  for id in pairs(busy) do
    modes[id] = modes[id] or default_mode
  end
  for id, m in pairs(modes) do
    if not busy[id] or m == mode then
      modes[id] = nil
    end
  end
  default_mode = mode
  save_modes()
  notify_layout("Default workspace layout", mode)
  -- Reload so runtime workspace rules from earlier cycling are dropped.
  hl.exec_cmd("@hyprctl@ reload")
end

load_modes()
save_modes()
hl.config({ general = { layout = default_mode } })
for id, mode in pairs(modes) do
  hl.workspace_rule({ workspace = tostring(id), layout = mode })
end

-- Clean up any leftover windows floated by the removed floating workspace mode
-- on reload, without touching windows floated on their own account.
for _, w in ipairs(hl.get_windows()) do
  local had_mode_float = false
  local had_ws_tag = false
  for _, t in ipairs(w.tags or {}) do
    if t == "mode-floated" or t == "mode-floated*" then
      had_mode_float = true
    elseif t == "floating-ws" or t == "floating-ws*" then
      had_ws_tag = true
    end
  end
  if had_ws_tag then
    hl.dispatch(hl.dsp.window.tag({ window = w, tag = "-floating-ws" }))
  end
  if had_mode_float then
    hl.dispatch(hl.dsp.window.tag({ window = w, tag = "-mode-floated" }))
    if w.floating and not w.pinned and (w.fullscreen or 0) == 0 then
      hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
    end
  end
end

-- Float/tile the focused window. When popping a tiled window out into floating,
-- give it a comfortable size centered inside the monitor's usable work area
-- (clamped below the top bar) if it was filling most of the screen, or keep it
-- in view if it was a smaller tile.
function ToggleFloating()
  local w = hl.get_active_window()
  if w == nil then
    return
  end
  local was_floating = w.floating
  local spot = { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
  hl.dispatch(hl.dsp.window.float({ window = w, action = "toggle" }))
  if was_floating or (w.fullscreen or 0) ~= 0 then
    return
  end
  local mon = w.monitor or hl.get_monitor_at_cursor()
  if mon == nil or not mon.width then
    return
  end
  local wa = work_area(mon)
  local fills = spot.w > wa.w * 0.8 and spot.h > wa.h * 0.8
  local in_view = spot.x >= wa.x and spot.x + spot.w <= wa.x + wa.w
    and spot.y >= wa.y and spot.y + spot.h <= wa.y + wa.h
  if fills or not in_view then
    hl.dispatch(hl.dsp.window.resize({
      window = w,
      x = math.min(1100, math.floor(wa.w * 0.64)),
      y = math.min(760, math.floor(wa.h * 0.68)),
      relative = false,
    }))
    hl.dispatch(hl.dsp.window.center({ window = w }))
  else
    local inset = 10
    hl.dispatch(hl.dsp.window.resize({
      window = w,
      x = math.max(100, spot.w - inset * 2),
      y = math.max(100, spot.h - inset * 2),
      relative = false,
    }))
    hl.dispatch(hl.dsp.window.move({
      window = w,
      x = math.max(wa.x, spot.x + inset),
      y = math.max(wa.y, spot.y + inset),
      relative = false,
    }))
  end
end

-----------------------------------------
---- MINIMIZE ----
---- Super+Shift+H minimizes a window; it is parked on special:minimized and
---- tagged with its origin workspace. Restore by clicking its icon in the bar
---- (RestoreMinimized) or Super+Alt+M for the most recent one.
-----------------------------------------

local function park_window(w)
  local ws = w.workspace
  if ws == nil or ws.id < 0 then
    return
  end
  local active = hl.get_active_window()
  local was_active = active ~= nil and active.address == w.address
  if w.fullscreen ~= 0 then
    -- Remember the fullscreen mode so restore can re-apply it.
    hl.dispatch(hl.dsp.window.tag({ window = w, tag = "+minimized-fs-" .. w.fullscreen }))
    hl.dispatch(hl.dsp.window.fullscreen({
      window = w,
      mode = w.fullscreen == 2 and "fullscreen" or "maximized",
      action =
      "unset"
    }))
  end
  hl.dispatch(hl.dsp.window.tag({ window = w, tag = "+minimized-from-" .. ws.id }))
  hl.dispatch(hl.dsp.window.move({ window = w, workspace = "special:minimized", follow = false }))
  -- Focus would otherwise stay on the hidden window.
  if was_active then
    hl.dispatch(hl.dsp.focus({ workspace = tostring(ws.id) }))
  end
end

local function restore_window(w)
  local origin = nil
  local fs_mode = nil
  for _, t in ipairs(w.tags or {}) do
    origin = string.match(t, "^minimized%-from%-(%d+)$") or origin
    fs_mode = string.match(t, "^minimized%-fs%-(%d)$") or fs_mode
  end
  local target = origin or tostring(hl.get_active_workspace().id)
  hl.dispatch(hl.dsp.window.move({ window = w, workspace = target, follow = true }))
  if origin ~= nil then
    hl.dispatch(hl.dsp.window.tag({ window = w, tag = "-minimized-from-" .. origin }))
  end
  if fs_mode ~= nil then
    hl.dispatch(hl.dsp.window.tag({ window = w, tag = "-minimized-fs-" .. fs_mode }))
    hl.dispatch(hl.dsp.window.fullscreen({
      window = w,
      mode = fs_mode == "2" and "fullscreen" or "maximized",
      action =
      "set"
    }))
  end
  hl.dispatch(hl.dsp.focus({ window = w }))
end

function MinimizeWindow()
  local w = hl.get_active_window()
  local ws = hl.get_active_workspace()
  if w == nil or ws == nil or ws.id < 0 then
    return
  end
  park_window(w)
end

function RestoreLastMinimized()
  local minimized = nil
  for _, ws in ipairs(hl.get_workspaces()) do
    if ws.name == "special:minimized" then
      minimized = ws
    end
  end
  if minimized == nil then
    return
  end
  local wins = hl.get_workspace_windows(minimized)
  if #wins == 0 then
    return
  end
  -- Lower focus_history_id = focused more recently.
  local best = nil
  for _, w in ipairs(wins) do
    if best == nil or (w.focus_history_id or 0) < (best.focus_history_id or 0) then
      best = w
    end
  end
  restore_window(best)
end

-- Called by the bar: hyprctl eval 'RestoreMinimized("0x...")'
function RestoreMinimized(address)
  local w = hl.get_window("address:" .. address)
  if w ~= nil and w.workspace ~= nil and w.workspace.name == "special:minimized" then
    restore_window(w)
  end
end

-- Apps with their own minimize button (CSD) ask the compositor to
-- minimize them. Park them like Super+Shift+H does, but on any workspace;
-- if the app later asks to be unminimized while parked, restore it.
hl.on("window.minimize", function(w, minimized)
  if w == nil or w.workspace == nil then
    return
  end
  if minimized then
    if w.workspace.name ~= "special:minimized" then
      park_window(w)
    end
  elseif w.workspace.name == "special:minimized" then
    restore_window(w)
  end
end)

--------------------------------------
---- EDGE SNAPPING ----
---- Super+Alt+Left/Right snaps the focused floating window to
---- that half of the work area; pressing it again restores the
---- window's previous size and position.
--------------------------------------

local snapped = {}

local function side_rect(w, side)
  local mon = w.monitor or hl.get_monitor_at_cursor()
  if mon == nil then
    return nil
  end
  local wa = work_area(mon)
  local gap = 4
  local half = math.floor(wa.w / 2)
  if side == "left" then
    return { x = wa.x + gap, y = wa.y + gap, w = half - gap - 2, h = wa.h - gap * 2 }
  end
  return { x = wa.x + half + 2, y = wa.y + gap, w = wa.w - half - gap - 2, h = wa.h - gap * 2 }
end

local function apply_rect(w, r)
  hl.dispatch(hl.dsp.window.resize({ window = w, x = r.w, y = r.h }))
  hl.dispatch(hl.dsp.window.move({ window = w, x = r.x, y = r.y }))
end

local function rect_matches(w, r)
  return math.abs(w.at.x - r.x) <= 2 and math.abs(w.at.y - r.y) <= 2 and math.abs(w.size.x - r.w) <= 2 and
      math.abs(w.size.y - r.h) <= 2
end

local function snap_to(w, side, saved)
  local r = side_rect(w, side)
  if r == nil then
    return
  end
  if snapped[w.address] == nil then
    snapped[w.address] = saved or { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
  end
  apply_rect(w, r)
end

local function unsnap(w)
  local saved = snapped[w.address]
  if saved == nil then
    return
  end
  snapped[w.address] = nil
  apply_rect(w, saved)
end

function SnapWindow(side)
  local w = hl.get_active_window()
  if w == nil or not w.floating or w.fullscreen ~= 0 then
    return
  end
  local r = side_rect(w, side)
  if r == nil then
    return
  end
  if snapped[w.address] ~= nil and rect_matches(w, r) then
    unsnap(w)
  else
    snap_to(w, side, nil)
  end
end

hl.on("window.destroy", function(w)
  if w ~= nil then
    snapped[w.address] = nil
  end
end)

--------------------------------------
---- LAYOUT-AWARE NAVIGATION ----
--------------------------------------

local dir_short = { left = "l", right = "r", up = "u", down = "d" }
local FLOAT_MOVE_STEP = 60
local dir_delta = {
  left = { -FLOAT_MOVE_STEP, 0 },
  right = { FLOAT_MOVE_STEP, 0 },
  up = { 0, -FLOAT_MOVE_STEP },
  down = { 0, FLOAT_MOVE_STEP },
}

local function focus_dir(dir)
  local ws = hl.get_active_workspace()
  if mode_of(ws) == "scrolling" and (dir == "left" or dir == "right") then
    hl.dispatch(hl.dsp.layout("focus " .. dir_short[dir]))
  else
    hl.dispatch(hl.dsp.focus({ direction = dir }))
    local active = hl.get_active_window()
    if active ~= nil and active.floating then
      hl.dispatch(hl.dsp.window.bring_to_top())
    end
  end
end

local function move_dir(dir)
  local ws = hl.get_active_workspace()
  local w = hl.get_active_window()
  if w ~= nil and w.floating then
    local d = dir_delta[dir]
    hl.dispatch(hl.dsp.window.move({ window = w, x = d[1], y = d[2], relative = true }))
  elseif mode_of(ws) == "scrolling" and (dir == "left" or dir == "right") then
    hl.dispatch(hl.dsp.layout("swapcol " .. dir_short[dir]))
  else
    hl.dispatch(hl.dsp.window.move({ direction = dir }))
  end
end

local function resize_width(px)
  local ws = hl.get_active_workspace()
  if mode_of(ws) == "scrolling" then
    if px > 0 then
      hl.dispatch(hl.dsp.layout("colresize +0.1"))
    else
      hl.dispatch(hl.dsp.layout("colresize -0.1"))
    end
  else
    hl.dispatch(hl.dsp.window.resize({ x = px, y = 0, relative = true }))
  end
end

local function preset_width()
  local ws = hl.get_active_workspace()
  if mode_of(ws) == "scrolling" then
    hl.dispatch(hl.dsp.layout("colresize +conf"))
  else
    hl.dispatch(hl.dsp.layout("togglesplit"))
  end
end

local function center_window()
  local ws = hl.get_active_workspace()
  local w = hl.get_active_window()
  if w ~= nil and w.floating then
    hl.dispatch(hl.dsp.window.center({ window = w }))
  elseif mode_of(ws) == "scrolling" then
    hl.dispatch(hl.dsp.layout("center"))
  end
end

local function consume_expel(which)
  local ws = hl.get_active_workspace()
  if mode_of(ws) == "scrolling" then
    hl.dispatch(hl.dsp.layout(which))
  else
    hl.dispatch(hl.dsp.window.cycle_next({ next = which == "expel" }))
  end
end

local function consume_or_expel(which)
  local ws = hl.get_active_workspace()
  if mode_of(ws) == "scrolling" then
    hl.dispatch(hl.dsp.layout("consume_or_expel " .. which))
  else
    hl.dispatch(hl.dsp.layout("togglesplit"))
  end
end

---------------------
---- KEYBINDINGS ----
---- ported from the niri binds in home.nix ----
---------------------

local M = "SUPER"

-- Apps / session
hl.bind(M .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(M .. " + SHIFT + Return", hl.dsp.exec_cmd(browser))
hl.bind(M .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(M .. " + space", hl.dsp.exec_cmd(quickshell .. " ipc call menu toggle"))
hl.bind(M .. " + slash", hl.dsp.exec_cmd(quickshell .. " ipc call control toggle"))
hl.bind(M .. " + Q", hl.dsp.window.close())
hl.bind(M .. " + SHIFT + Q", hl.dsp.exec_cmd(locker))
hl.bind(M .. " + Escape", hl.dsp.exec_cmd(locker))

-- Workspace layout + window state
hl.bind(M .. " + Y", function() CycleWorkspaceLayout(1) end)
hl.bind(M .. " + SHIFT + Y", function() CycleWorkspaceLayout(-1) end)
hl.bind(M .. " + SHIFT + H", function() MinimizeWindow() end)
hl.bind(M .. " + ALT + M", function() RestoreLastMinimized() end)
hl.bind(M .. " + SHIFT + M", function() ToggleFloating() end)
hl.bind(M .. " + ALT + left", function() SnapWindow("left") end)
hl.bind(M .. " + ALT + right", function() SnapWindow("right") end)
hl.bind(M .. " + M", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(M .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(M .. " + P", hl.dsp.window.pseudo())

-- Focus (vim + arrows)
hl.bind(M .. " + left", function() focus_dir("left") end)
hl.bind(M .. " + right", function() focus_dir("right") end)
hl.bind(M .. " + up", function() focus_dir("up") end)
hl.bind(M .. " + down", function() focus_dir("down") end)
hl.bind(M .. " + H", function() focus_dir("left") end)
hl.bind(M .. " + L", function() focus_dir("right") end)
hl.bind(M .. " + K", function() focus_dir("up") end)
hl.bind(M .. " + J", function() focus_dir("down") end)

-- Move windows
hl.bind(M .. " + CTRL + left", function() move_dir("left") end, { repeating = true })
hl.bind(M .. " + CTRL + right", function() move_dir("right") end, { repeating = true })
hl.bind(M .. " + CTRL + up", function() move_dir("up") end, { repeating = true })
hl.bind(M .. " + CTRL + down", function() move_dir("down") end, { repeating = true })
hl.bind(M .. " + CTRL + H", function() move_dir("left") end, { repeating = true })
hl.bind(M .. " + CTRL + L", function() move_dir("right") end, { repeating = true })
hl.bind(M .. " + CTRL + K", function() move_dir("up") end, { repeating = true })
hl.bind(M .. " + CTRL + J", function() move_dir("down") end, { repeating = true })

-- Monitors
hl.bind(M .. " + SHIFT + left", hl.dsp.focus({ monitor = "left" }))
hl.bind(M .. " + SHIFT + right", hl.dsp.focus({ monitor = "right" }))
hl.bind(M .. " + SHIFT + up", hl.dsp.focus({ monitor = "up" }))
hl.bind(M .. " + SHIFT + down", hl.dsp.focus({ monitor = "down" }))
hl.bind(M .. " + SHIFT + CTRL + left", hl.dsp.window.move({ monitor = "left", follow = true }))
hl.bind(M .. " + SHIFT + CTRL + right", hl.dsp.window.move({ monitor = "right", follow = true }))
hl.bind(M .. " + SHIFT + CTRL + up", hl.dsp.window.move({ monitor = "up", follow = true }))
hl.bind(M .. " + SHIFT + CTRL + down", hl.dsp.window.move({ monitor = "down", follow = true }))

-- Workspaces
for i = 1, 10 do
  local key = tostring(i % 10)
  hl.bind(M .. " + " .. key, hl.dsp.focus({ workspace = i }))
  hl.bind(M .. " + ALT + " .. key, hl.dsp.window.move({ workspace = i }))
  hl.bind(M .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = false }))
end
hl.bind(M .. " + Page_Down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(M .. " + Page_Up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(M .. " + U", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(M .. " + O", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(M .. " + CTRL + Page_Down", hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(M .. " + CTRL + Page_Up", hl.dsp.window.move({ workspace = "e-1" }))
hl.bind(M .. " + CTRL + U", hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(M .. " + CTRL + O", hl.dsp.window.move({ workspace = "e-1" }))
hl.bind(M .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(M .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Columns (scrolling) / splits (dwindle)
hl.bind(M .. " + comma", function() consume_expel("consume") end)
hl.bind(M .. " + period", function() consume_expel("expel") end)
hl.bind(M .. " + bracketleft", function() consume_or_expel("prev") end)
hl.bind(M .. " + bracketright", function() consume_or_expel("next") end)
hl.bind(M .. " + backslash", function() preset_width() end)
hl.bind(M .. " + C", function() center_window() end)
hl.bind(M .. " + minus", function() resize_width(-100) end)
hl.bind(M .. " + equal", function() resize_width(100) end)
hl.bind(M .. " + SHIFT + minus", hl.dsp.window.resize({ x = 0, y = -100, relative = true }))
hl.bind(M .. " + SHIFT + equal", hl.dsp.window.resize({ x = 0, y = 100, relative = true }))

-- Mouse
hl.bind(M .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(M .. " + SHIFT + mouse:272", hl.dsp.window.resize(), { mouse = true })
hl.bind(M .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Screenshots
hl.bind("Print", hl.dsp.exec_cmd("@hyprshot@ -m region -o " .. screenshots))
hl.bind("CTRL + Print", hl.dsp.exec_cmd("@hyprshot@ -m output -o " .. screenshots))
hl.bind("ALT + Print", hl.dsp.exec_cmd("@hyprshot@ -m window -o " .. screenshots))

-- Media / brightness (scripts installed by home.nix)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(home .. "/.local/bin/volume-up"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(home .. "/.local/bin/volume-down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd(home .. "/.local/bin/volume-mute"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd(home .. "/.local/bin/mic-mute"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(home .. "/.local/bin/brightness-up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(home .. "/.local/bin/brightness-down"),
  { locked = true, repeating = true })

--------------------------
---- WINDOWS RULES ----
--------------------------

-- Overlapping floating windows need depth to tell apart; tiled ones don't.
hl.window_rule({
  name = "no-shadow",
  match = { class = ".*" },
  no_shadow = true,
})

hl.window_rule({
  name = "floating-shadow",
  match = { float = true },
  no_shadow = false,
})

hl.window_rule({
  name = "floating-tui",
  match = { class = "^(floating-tui)$" },
  float = true,
  size = { 800, 600 },
  center = true,
})

-- Ignore client maximize requests (e.g. kitty asks to start maximized,
-- which Hyprland would otherwise honor as a fullscreen=1 window).
hl.window_rule({
  name = "suppress-maximize-events",
  match = { class = ".*" },
  suppress_event = "maximize",
})

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
  hl.exec_cmd(quickshell)
  hl.exec_cmd("HYPRSHELL_NO_USE_PLUGIN=1 @hyprshell@ run")
  hl.exec_cmd("@awwwDaemon@")
  hl.exec_cmd("@dunst@")
  hl.exec_cmd("@wayvnc@ -g")
  hl.exec_cmd("mkdir -p " .. screenshots)
  hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
  hl.exec_cmd("@hyprctl@ setcursor @cursorName@ @cursorSize@")
end)
