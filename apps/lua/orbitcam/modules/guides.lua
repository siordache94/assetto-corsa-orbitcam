---@type OrbitCamSettingsModule?
local Settings = nil

local theme = require('modules/theme')
local C = theme.C

---@class OrbitCamGuidesModule
local M = {}

local MAX_GROUP_CARS = 64 -- size of groupWeight in the bridge

---@param settings OrbitCamSettingsModule
function M.setSettings(settings)
  Settings = settings
end

local prevIn = {}
local recent = {}
local recentText = ''
local REASONS = {
  [2] = 'outside radius',
  [3] = 'outside lap window',
  [4] = 'car cap',
  [5] = 'fading',
  [6] = 'out of view',
  [7] = 'pits vs track',
  [8] = 'just left pits',
}

-- Highest slot known to be in the set last frame; lets the walk stop at the session's car count
-- without skipping the exit of a car that just disappeared at a high index.
local trackedHigh = 0

-- Membership is cleared in place: this runs on a car change and when tracking ends, and fresh
-- tables for either would be garbage every frame while tracking is off.
local function clearPrevIn()
  for key in pairs(prevIn) do prevIn[key] = nil end
  trackedHigh = 0
end

local function refreshRecentText()
  recentText = #recent > 0 and ('Recent: ' .. table.concat(recent, '  |  ')) or ''
end

function M.resetTrack()
  clearPrevIn()
  for i = #recent, 1, -1 do recent[i] = nil end
  recentText = ''
end

---Logs cars entering and leaving the weighted set, with the reason on removal.
---@param bridge CameraBridgeLayout
function M.track(bridge)
  if bridge == nil then return end
  if not bridge.groupActive then
    clearPrevIn()
    return
  end
  -- Bounded by the cars in the session, except that a car which left the set at a high slot must
  -- still be walked once to log its exit, so the previous high-water slot is covered too.
  local limit = math.min(MAX_GROUP_CARS, math.max(ac.getSim().carsCount, trackedHigh))
  local newHigh = 0
  for i = 0, limit - 1 do
    local weight = bridge.groupWeight[i] or 0.0
    local now = (bridge.groupState[i] or 0) == 1
    local was = prevIn[i] or false
    if now ~= was then
      local name = ac.getDriverName(i) or ('#' .. i)
      local message
      if now then
        message = string.format('+ #%d %s %.2f', i, name, weight)
      else
        local reason = REASONS[bridge.groupState[i] or 0] or 'out'
        message = string.format('- #%d %s (%s)', i, name, reason)
      end
      ac.log('[OrbitCam] group ' .. message)
      recent[#recent + 1] = message
      while #recent > 5 do table.remove(recent, 1) end
      refreshRecentText()
    end
    prevIn[i] = now
    if now then newHigh = i + 1 end
  end
  trackedHigh = newHigh
end

-- Guides over the game view while the group camera is running. Window-sized transparent window without inputs, so the mouse passes through.
-- The overlay redraws every frame while it is on, so its state lives here instead of in closures and
-- per-frame colours: only the projected points are still new objects.
local guideBridge = nil ---@type CameraBridgeLayout?
local guideSize = vec2()
local guideInner = 0.0
local guideOuter = 0.0
local guideColors = {} ---@type table<string, rgbm>
local guideTgt = vec3()
local ringScratch = vec3()
local ringRim = vec3()
-- Screen-space scratches for the zone frames; ui.drawRect copies what it is given.
local rectMin = vec2()
local rectMax = vec2()
local dotPoint = vec2()
local ORIGIN = vec2()
local HUD_ORIGIN = vec2(20, 20)
local OVERLAY_FONT_SIZE = 14 -- Race HUD's line height; this text is drawn, not a widget

local RING_INNER_COLOR = rgbm(C.white.r, C.white.g, C.white.b, 0.22)
local RING_OUTER_COLOR = rgbm(C.blue.r, C.blue.g, C.blue.b, 0.3)
local TARGET_LINE_COLOR = rgbm(C.red.r, C.red.g, C.red.b, 0.35)

-- Dot and aim-line alphas follow the weight; a handful of steps is visually indistinguishable from a
-- fresh rgbm per car per frame.
local WEIGHT_STEPS = 16
local DOT_COLORS = {} ---@type table<integer, rgbm>
local AIM_LINE_COLORS = {} ---@type table<integer, rgbm>
for step = 0, WEIGHT_STEPS do
  local t = step / WEIGHT_STEPS
  DOT_COLORS[step] = rgbm(C.white.r, C.white.g, C.white.b, 0.3 + 0.6 * t)
  AIM_LINE_COLORS[step] = rgbm(C.white.r, C.white.g, C.white.b, 0.12 + 0.45 * t)
end

---@param weight number
---@return integer
local function weightStep(weight)
  return math.floor(math.clamp(weight, 0.0, 1.0) * WEIGHT_STEPS + 0.5)
end

---NDC, same convention as the camera: x right, y up, -1..1 over the frame. A zone of width w covers +-w.
---@param centreX number
---@param centreY number
---@param halfWidth number
---@param halfHeight number
---@param col rgbm
local function zoneRect(centreX, centreY, halfWidth, halfHeight, col)
  rectMin:set((centreX - halfWidth + 1) / 2 * guideSize.x, (1 - centreY - halfHeight) / 2 * guideSize.y)
  rectMax:set((centreX + halfWidth + 1) / 2 * guideSize.x, (1 - centreY + halfHeight) / 2 * guideSize.y)
  ui.drawRect(rectMin, rectMax, col, 0, ui.CornerFlags.All, 2)
end

---Segment count for a ring, from how big it lands on screen: every projected point is a fresh vec2, so
---a ring that only spans a few dozen pixels does not need thirty-two of them.
---@param heroPoint vec2
---@param centre vec3
---@param radius number
---@return integer
local function ringSegments(heroPoint, centre, radius)
  if math.abs(heroPoint.x) > 1e5 or math.abs(heroPoint.y) > 1e5 then return 16 end
  ringRim:set(centre.x + radius, centre.y, centre.z)
  local rim = ui.projectPoint(ringRim, true)
  if math.abs(rim.x) > 1e5 or math.abs(rim.y) > 1e5 then return 24 end
  local dx, dy = rim.x - heroPoint.x, rim.y - heroPoint.y
  local screenRadius = math.sqrt(dx * dx + dy * dy)
  return math.clamp(math.floor(screenRadius / 16 + 0.5), 8, 32)
end

---@param centre vec3
---@param radius number
---@param col rgbm
---@param segments integer
local function ring(centre, radius, col, segments)
  -- One stroke per visible run of the ring: the path API appends the points and draws the polyline
  -- once, instead of one draw call per segment (which was the app's hottest draw).
  local points = 0
  for k = 0, segments - 1 do
    local angle = k / segments * math.pi * 2
    ringScratch:set(centre.x + math.cos(angle) * radius, centre.y, centre.z + math.sin(angle) * radius)
    local p = ui.projectPoint(ringScratch, true)
    if math.abs(p.x) <= 1e5 and math.abs(p.y) <= 1e5 then
      ui.pathLineTo(p)
      points = points + 1
    elseif points > 0 then
      -- Part of the ring is behind the camera: stroke what was visible and start a new run.
      if points > 1 then ui.pathStroke(col, false, 1) else ui.pathClear() end
      points = 0
    end
  end
  if points > 1 then ui.pathStroke(col, false, 1) else ui.pathClear() end
end

-- The label is long, so LuaJIT cannot intern it: a fresh one every frame is ~240 B of garbage.
-- Rebuild it only when a value it shows has changed.
local labelText, labelFov, labelCars, labelBack, labelInner, labelOuter, labelHeroZone
local labelHero, labelHeroName, labelFocused, labelFocusedName

local function guideLabel(bridge, inner, outer, heroZone, heroName, focused, focusedName)
  if labelText ~= nil
      and bridge.groupFov == labelFov and bridge.groupN == labelCars
      and bridge.groupDistance == labelBack and inner == labelInner and outer == labelOuter
      and heroZone == labelHeroZone and bridge.groupHero == labelHero
      and heroName == labelHeroName and focused == labelFocused
      and focusedName == labelFocusedName then
    return labelText
  end
  labelFov, labelCars, labelBack = bridge.groupFov, bridge.groupN, bridge.groupDistance
  labelInner, labelOuter, labelHeroZone = inner, outer, heroZone
  labelHero, labelHeroName, labelFocused, labelFocusedName = bridge.groupHero, heroName, focused, focusedName
  labelText = string.format(
    'FOV %.1f   %d car(s) counted, %.1f m back\nfull weight within %.0f m, ignored beyond %.0f m, hero zone %.2f\nhero #%d %s   focused #%d %s\norange hero window · green group',
    labelFov, labelCars, labelBack,
    labelInner, labelOuter, labelHeroZone,
    labelHero, labelHeroName, focused or -1, labelFocusedName
  )
  return labelText
end

local function drawOverlay()
  local bridge = guideBridge
  local settings = Settings
  if bridge == nil or settings == nil then return end
  local C = guideColors
  local inner, outer = guideInner, guideOuter
  local showGuides = settings.get('groupGuides') ~= 0
  local showGreenArea = settings.get('groupGreenArea') ~= 0

  -- The single hard hero window, resolved from the published values.
  if showGuides then
    local hero = settings.getZones().hero
    zoneRect(hero.cx, hero.cy, hero.hx, hero.hy, C.orange)
  end

  -- Group AABB from the camera script, projected from the final rendered camera.
  local heroCar = ac.getCar(bridge.groupHero)
  local aabbMinX, aabbMinY = bridge.groupAabbMinX, bridge.groupAabbMinY
  local aabbMaxX, aabbMaxY = bridge.groupAabbMaxX, bridge.groupAabbMaxY
  local any = aabbMaxX > aabbMinX and aabbMaxY > aabbMinY
  if showGreenArea and any then
    rectMin:set((aabbMinX + 1) / 2 * guideSize.x, (1 - aabbMaxY) / 2 * guideSize.y)
    rectMax:set((aabbMaxX + 1) / 2 * guideSize.x, (1 - aabbMinY) / 2 * guideSize.y)
    ui.drawRect(rectMin, rectMax, C.green, 0, ui.CornerFlags.All, 1)
  end
  if not showGuides then return end

  -- 3D gizmo: the inner/outer selection rings, then one line and one dot per counted car. Each car
  -- is projected once and both are drawn from that point.
  local heroVisible = false
  local heroPoint = nil ---@type vec2?
  if heroCar ~= nil then
    local hp = heroCar.position
    heroPoint = ui.projectPoint(hp, true)
    heroVisible = math.abs(heroPoint.x) <= 1e5 and math.abs(heroPoint.y) <= 1e5
    ring(hp, inner, RING_INNER_COLOR, ringSegments(heroPoint, hp, inner))
    ring(hp, outer, RING_OUTER_COLOR, ringSegments(heroPoint, hp, outer))
  end

  if heroPoint ~= nil and heroVisible then
    guideTgt:set(bridge.groupTgt)
    local targetPoint = ui.projectPoint(guideTgt, true)
    if math.abs(targetPoint.x) <= 1e5 and math.abs(targetPoint.y) <= 1e5 then
      ui.drawSimpleLine(heroPoint, targetPoint, TARGET_LINE_COLOR, 1)
    end
  end

  -- One dot per counted car, plus the aim line to the hero for the ones in the set; ignored cars and
  -- cars at the fading/out-of-view states are not drawn.
  for i = 0, math.min(ac.getSim().carsCount, MAX_GROUP_CARS) - 1 do
    local car = ac.getCar(i)
    if car ~= nil then
      local weight = bridge.groupWeight[i] or 0.0
      local state = bridge.groupState[i] or 0
      local drawDot = weight > 0.001 and state ~= 4 and state ~= 6
      local drawLine = heroVisible and state == 1
      if drawDot or drawLine then
        local p = ui.projectPoint(car.position, true)
        if math.abs(p.x) <= 1e5 and math.abs(p.y) <= 1e5 then
          if drawLine and heroPoint ~= nil then
            ui.drawSimpleLine(heroPoint, p, AIM_LINE_COLORS[weightStep(weight)], 1)
          end
          if drawDot then
            ui.drawCircleFilled(p, 3 + 5 * weight, DOT_COLORS[weightStep(weight)], 16)
          end
        end
      end
    end
  end
  if heroPoint ~= nil and heroVisible then
    ui.drawCircle(heroPoint, 11, C.red, 16, 2)
  end

  if any then
    dotPoint:set((aabbMinX + aabbMaxX + 2) / 4 * guideSize.x, (2 - aabbMinY - aabbMaxY) / 4 * guideSize.y)
    ui.drawCircleFilled(dotPoint, 6, C.red, 16)
  end

  local heroName = ac.getDriverName(bridge.groupHero) or '?'
  local focused = ac.getSim().focusedCar
  local focusedName = focused ~= nil and focused >= 0 and ac.getDriverName(focused) or '?'
  -- Clipped to the overlay window, the same way the sectors app draws a multi-line DWrite block.
  ui.dwriteDrawTextClipped(
    guideLabel(bridge, inner, outer, settings.get('groupHeroZone'), heroName, focused, focusedName),
    OVERLAY_FONT_SIZE, HUD_ORIGIN, guideSize, ui.Alignment.Start, ui.Alignment.Start, false, C.white)
  if recentText ~= '' then
    ui.text(recentText)
  end
end

---@param bridge CameraBridgeLayout
---@param cameraActive boolean
function M.draw(bridge, cameraActive)
  if not cameraActive then return end -- the bridge is frozen in other cameras
  if Settings == nil or Settings.get('groupEnabled') == 0 then return end -- Group off: no assist
  if Settings.get('groupGuides') == 0 and Settings.get('groupGreenArea') == 0 then return end

  guideBridge = bridge
  guideSize = ac.getUI().windowSize
  guideColors = Settings.COLORS
  guideInner = Settings.get('groupInnerRadius')
  guideOuter = math.max(Settings.get('groupOuterRadius'), guideInner) -- as the camera resolves it
  ui.transparentWindow('orbitcam_group_guides', ORIGIN, guideSize, true, false, drawOverlay)
end

return M
