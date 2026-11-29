-- Race HUD's visual identity, duplicated because an app cannot require another app's folder.
-- Keep in sync with lua/RacingSuite/Shared/theme.lua (tokens, syncAccent) and Shared/uiparts.lua (button, segmented,
-- checkbox, slider). Colours and scratch vectors are made once: nothing here is built per frame.
local M = {}

local C = {
  bg = rgbm(0.03, 0.05, 0.08, 0.72), bar = rgbm(1, 1, 1, 0.12), dim = rgbm(1, 1, 1, 0.5), white = rgbm(1, 1, 1, 1),
  red = rgbm(1, 0.3, 0.25, 1), green = rgbm(0.3, 0.95, 0.35, 1), yellow = rgbm(1, 0.82, 0.2, 1),
  amber = rgbm(1, 0.62, 0.15, 1), blue = rgbm(0.3, 0.8, 1, 1), cyan = rgbm(0.17, 1, 1, 1), purple = rgbm(0.78, 0.45, 1, 1),
  accent = rgbm(0.3, 0.8, 1, 1), accentInk = rgbm(0.545, 0.87, 1, 1), accentContrast = rgbm(0, 0, 0, 1), -- the CSP accent; syncAccent keeps them current
  fam = {
    lap = rgbm(0.941, 0.824, 0.392, 1), incident = rgbm(1, 0.624, 0.18, 1), loss = rgbm(0.788, 0.545, 1, 1),
    pit = rgbm(0.329, 0.89, 0.69, 1), start = rgbm(0.471, 0.851, 0.604, 1), stop = rgbm(1, 0.371, 0.456, 1),
    order = rgbm(0.388, 0.702, 1, 1), pace = rgbm(0.941, 0.824, 0.392, 1), diagnostic = rgbm(0.604, 0.655, 0.706, 1),
  },
}
-- OrbitCam extras: ImGui hover/active tints for frames and tabs.
C.buttonHovered, C.buttonActive = rgbm(1, 1, 1, 0.08), rgbm(1, 1, 1, 0.14)
M.C = C

M.BODY = 'Titillium Web:res/fonts;Weight=SemiBold' -- words, labels, names (OrbitCam keeps its fonts in res/fonts)
M.DIGITS = 'B612:res/fonts;Weight=Bold'            -- every number
M.PAD, M.GAP, M.RGAP, M.ROUND = 4, 2, 1, 3

-- Background follows the CSP accent hue at low saturation/value; work runs once a minute and only on change.
local BG_S, BG_V = 0.22, 0.08
local lastR, lastG, lastB = -1, -1, -1
local ACCENT_EVERY_S, nextCheck = 60, -1
local function linear(x) if x <= 0.03928 then return x / 12.92 end return ((x + 0.055) / 1.055) ^ 2.4 end
local function setAccent(a)
  C.accent.r, C.accent.g, C.accent.b = a.r, a.g, a.b
  C.accentInk.r, C.accentInk.g, C.accentInk.b = a.r + (1 - a.r) * 0.35, a.g + (1 - a.g) * 0.35, a.b + (1 - a.b) * 0.35
  local lum = 0.2126 * linear(a.r) + 0.7152 * linear(a.g) + 0.0722 * linear(a.b)
  local k = lum > 0.5 and 0 or 1
  C.accentContrast.r, C.accentContrast.g, C.accentContrast.b = k, k, k
end
function M.syncAccent()
  local now = os.clock()
  if now < nextCheck then return end
  nextCheck = now + ACCENT_EVERY_S
  local s = ac and ac.getUI and ac.getUI()
  local a = s and s.accentColor
  if not a then return end
  if a.r == lastR and a.g == lastG and a.b == lastB then return end
  lastR, lastG, lastB = a.r, a.g, a.b
  setAccent(a)
  local mx, mn = math.max(a.r, a.g, a.b), math.min(a.r, a.g, a.b)
  if mx - mn < 1e-3 then C.bg.r, C.bg.g, C.bg.b = 0.03, 0.05, 0.08 return end
  local d, h = mx - mn, 0
  if mx == a.r then h = ((a.g - a.b) / d) % 6 elseif mx == a.g then h = (a.b - a.r) / d + 2 else h = (a.r - a.g) / d + 4 end
  local c = BG_V * BG_S
  local x, m = c * (1 - math.abs(h % 2 - 1)), BG_V - c
  local r, g, b
  if h < 1 then r, g, b = c, x, 0 elseif h < 2 then r, g, b = x, c, 0 elseif h < 3 then r, g, b = 0, c, x
  elseif h < 4 then r, g, b = 0, x, c elseif h < 5 then r, g, b = x, 0, c else r, g, b = c, 0, x end
  C.bg.r, C.bg.g, C.bg.b = r + m, g + m, b + m
end

-- Replay Scrubber control look: clear fill, 1 px edge, dim ink brightening on hover; active = surface fill, accent ink.
local CLEAR, SURF_ON, SURF_HOV = rgbm(0, 0, 0, 0), rgbm(1, 1, 1, 0.14), rgbm(1, 1, 1, 0.08)
local INK_DIM, INK_HI = rgbm(1, 1, 1, 0.55), rgbm(1, 1, 1, 0.95)
local EDGE, EDGE_HOV = rgbm(1, 1, 1, 0.2), rgbm(1, 1, 1, 0.45)
local CTA_HOV = rgbm(1, 1, 1, 1)
local hovered = {} -- label -> hovered last frame
M.EDGE, M.EDGE_HOV = EDGE, EDGE_HOV

-- Pushed once per window. Tabs use the button look: clear, surface on hover, the open one in surface + accent edge.
local WINDOW_STYLE = {
  {ui.StyleColor.WindowBg, C.bg}, {ui.StyleColor.ChildBg, C.bg}, {ui.StyleColor.PopupBg, C.bg},
  {ui.StyleColor.FrameBg, CLEAR}, {ui.StyleColor.FrameBgHovered, SURF_HOV}, {ui.StyleColor.FrameBgActive, SURF_ON},
  {ui.StyleColor.Text, C.white}, {ui.StyleColor.TextDisabled, C.dim},
  {ui.StyleColor.Button, CLEAR}, {ui.StyleColor.ButtonHovered, SURF_HOV}, {ui.StyleColor.ButtonActive, SURF_ON},
  {ui.StyleColor.Border, EDGE}, {ui.StyleColor.Separator, C.bar},
  {ui.StyleColor.Tab, CLEAR}, {ui.StyleColor.TabHovered, SURF_HOV}, {ui.StyleColor.TabActive, SURF_ON},
  {ui.StyleColor.CheckMark, C.accent}, {ui.StyleColor.SliderGrab, C.accent}, {ui.StyleColor.SliderGrabActive, C.accentInk},
  {ui.StyleColor.Header, SURF_ON}, {ui.StyleColor.HeaderHovered, SURF_HOV}, {ui.StyleColor.HeaderActive, SURF_ON},
}
M.WINDOW_STYLE_COUNT = #WINDOW_STYLE

function M.pushWindow()
  M.syncAccent()
  for i = 1, #WINDOW_STYLE do
    local entry = WINDOW_STYLE[i]
    ui.pushStyleColor(entry[1], entry[2])
  end
  ui.pushStyleVar(ui.StyleVar.FrameRounding, M.ROUND)
  ui.pushStyleVar(ui.StyleVar.TabRounding, M.ROUND)
end

function M.popWindow()
  ui.popStyleVar(2)
  ui.popStyleColor(M.WINDOW_STYLE_COUNT)
end

-- Bordered button; kind 'cta' is the accent call to action. `size` is a caller-owned vec2. Returns true when clicked.
function M.button(kind, label, size, active)
  local hv = hovered[label]
  local fill, ink, edge, hovC, actC = active and SURF_ON or CLEAR, active and C.accentInk or (hv and INK_HI or INK_DIM),
    hv and EDGE_HOV or EDGE, SURF_HOV, SURF_ON
  if kind == 'cta' then
    local a = C.accent
    CTA_HOV.r, CTA_HOV.g, CTA_HOV.b = a.r + (1 - a.r) * 0.3, a.g + (1 - a.g) * 0.3, a.b + (1 - a.b) * 0.3
    fill, ink, edge, hovC, actC = a, C.accentContrast, a, CTA_HOV, CTA_HOV
  end
  ui.pushStyleVar(ui.StyleVar.FrameBorderSize, 1)
  ui.pushStyleColor(ui.StyleColor.Button, fill)
  ui.pushStyleColor(ui.StyleColor.ButtonHovered, hovC)
  ui.pushStyleColor(ui.StyleColor.ButtonActive, actC)
  ui.pushStyleColor(ui.StyleColor.Text, ink)
  ui.pushStyleColor(ui.StyleColor.Border, edge)
  local hit = ui.button(label, size)
  hovered[label] = ui.itemHovered()
  ui.popStyleColor(5)
  ui.popStyleVar()
  return hit
end

-- One joined control of equal-width segments under a single edge; the selected one in the active look.
-- `labels` is a cached array; `w` the total width. Returns the clicked index, else nil.
local SEG_A, SEG_B, SEG_SZ = vec2(), vec2(), vec2()
local textW = {} -- label -> measured width, once per label
function M.segmented(labels, selected, w, h)
  local n, picked, anyHov = #labels, nil, false
  local x0, y0, x1, y1 = 0, 0, 0, 0
  local segW = w / n
  local textY = (h - ui.textLineHeight()) / 2
  for i = 1, n do
    if i > 1 then ui.sameLine(0, 0) end
    local label = labels[i]
    if ui.invisibleButton(label, SEG_SZ:set(segW, h)) then picked = i end
    local hv = ui.itemHovered()
    local mn, mx = ui.itemRectMin(), ui.itemRectMax()
    if i == 1 then x0, y0 = mn.x, mn.y else ui.drawLine(SEG_A:set(mn.x, mn.y), SEG_B:set(mn.x, mx.y), EDGE, 1) end
    x1, y1 = mx.x, mx.y
    local on = i == selected
    if on or hv then
      local flags = n == 1 and ui.CornerFlags.All or i == 1 and ui.CornerFlags.Left or i == n and ui.CornerFlags.Right or ui.CornerFlags.None
      ui.drawRectFilled(mn, mx, on and SURF_ON or SURF_HOV, (n == 1 or i == 1 or i == n) and M.ROUND or 0, flags)
    end
    local tw = textW[label]
    if not tw then tw = ui.measureText(label).x textW[label] = tw end
    ui.drawText(label, SEG_A:set(mn.x + (segW - tw) / 2, mn.y + textY), on and C.accentInk or (hv and INK_HI or INK_DIM))
    if hv then anyHov = true end
  end
  ui.drawRect(SEG_A:set(x0, y0), SEG_B:set(x1, y1), anyHov and EDGE_HOV or EDGE, M.ROUND, ui.CornerFlags.All, 1)
  return picked
end

-- Checkbox with a 1 px edge (brighter on hover). Returns what ui.checkbox returns.
function M.checkbox(label, value)
  ui.pushStyleVar(ui.StyleVar.FrameBorderSize, 1)
  ui.pushStyleColor(ui.StyleColor.Border, hovered[label] and EDGE_HOV or EDGE)
  local hit = ui.checkbox(label, value)
  hovered[label] = ui.itemHovered()
  ui.popStyleColor()
  ui.popStyleVar()
  return hit
end

-- Slider with a 1 px frame edge (brighter on hover). Same arguments and returns as ui.slider.
function M.slider(label, value, min, max, format)
  ui.pushStyleVar(ui.StyleVar.FrameBorderSize, 1)
  ui.pushStyleColor(ui.StyleColor.Border, hovered[label] and EDGE_HOV or EDGE)
  local v, ch = ui.slider(label, value, min, max, format)
  hovered[label] = ui.itemHovered()
  ui.popStyleColor()
  ui.popStyleVar()
  return v, ch
end

return M
