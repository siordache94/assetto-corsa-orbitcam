---@class OrbitCamSettingsModule
local M = {}

local Compat = require('modules/compat')
local Presets = require('modules/presets')
local theme = require('modules/theme')

-- The extension half may be missing (manual install) or mid-update. The app then still opens and its
-- sliders still work; group framing is reported unavailable instead of failing the load.
local extensionRoot = '../../../extension/lua/chaser-camera/orbitcam/modules/'
local framingOk, framing = pcall(require, extensionRoot .. 'framing')
local bridgesOk, Bridges = pcall(require, extensionRoot .. 'bridges')
if not framingOk then framing = nil end
if not bridgesOk then Bridges = nil end

local supportsCollisions = Compat.atLeast(0, 3)

local WHEEL_ACTIONS = {
  [0] = 'Moves camera',
  [1] = 'Changes lens',
  [2] = 'Does both',
}

local WHEEL_MODIFIER_KEYS = {
  [0] = 'None',
  [1] = 'Ctrl',
  [2] = 'Alt',
  [3] = 'Shift',
}

---@alias ParamKind 'slider'|'scheme'|'cbox'

---@class ParamDef
---@field kind ParamKind
---@field displayName string
---@field defaultValue number
---@field minValue number?
---@field maxValue number?
---@field format string?
---@field ends string[]?
---@field hint string?
---@field options table<integer, string>?

---@param label string
---@param hint string
---@param default number?
---@return ParamDef
local function zoneOffset(label, hint, default)
  return { displayName = label, defaultValue = default or 0.0, minValue = -0.5, maxValue = 0.5,
    format = '%.2f', kind = 'slider', hint = hint }
end

---@param label string
---@param hint string
---@param default number?
---@return ParamDef
local function zoneScale(label, hint, default)
  return { displayName = label, defaultValue = default or 1.0, minValue = 0.25, maxValue = 2.0,
    format = '%.2f', kind = 'slider', hint = hint }
end

---@type table<string, ParamDef>
local cameraParams = {
  cameraDistance = { displayName = 'Distance', ends = { 'Car fills the shot', 'Car is small' }, defaultValue = 5.0, minValue = 3.0, maxValue = 75.0, format = '%.1f m', kind = 'slider' },
  cameraFov = { displayName = 'Lens', ends = { 'Flat, telephoto', 'Wide, fast-feeling' }, defaultValue = 65.0, minValue = 10.0, maxValue = 120.0, format = '%.0f°', kind = 'slider' },
  cameraPitch = { displayName = 'Angle', ends = { 'Looking up at the car', 'Looking down on it' }, defaultValue = 17.0, minValue = -85.0, maxValue = 85.0, format = '%.0f°', kind = 'slider' },
  cameraTargetHeightOffset = { displayName = 'Aim point', ends = { 'Car sits high in frame', 'Car sits low' }, defaultValue = 0.0, minValue = -1.0, maxValue = 1.0, format = '%.2f m', kind = 'slider' },
  cameraRelaxation = { displayName = 'Turns with car', ends = { 'Locked behind the car', 'Swings wide in corners' }, hint = 'How tightly the camera swings round behind the car.', defaultValue = 6.0, minValue = 0.2, maxValue = 30.0, format = '%.1f', kind = 'slider' },
  cameraLowSpeedStabilization = { displayName = 'Steady at low speed', hint = 'When Turns with car is below 0.5, keeps its steadier low-speed value instead of applying the looser setting.', defaultValue = 1, kind = 'cbox' },
  cameraSlopeFollow = { displayName = 'Tilts with hills', ends = { 'Horizon stays level', 'Tilts with the road' }, hint = 'Low values calm the camera over crests and dips.', defaultValue = 1.0, minValue = 0.0, maxValue = 1.0, format = '%.2f', kind = 'slider' },
  dynamicFovAtSpeed = { displayName = 'Wider lens', ends = { 'Same lens', 'Much wider when fast' }, defaultValue = 40.0, minValue = 0.0, maxValue = 75.0, format = '+%.0f°', kind = 'slider' },
  dynamicPitchAtSpeed = { displayName = 'Look up at speed', ends = { 'Same angle', 'More sky when fast' }, hint = 'Tilts the view up as you speed up: the car moves lower in the frame and more sky shows.', defaultValue = 7.0, minValue = 0.0, maxValue = 25.0, format = '+%.1f°', kind = 'slider' },
  dynamicHeightAtSpeed = { displayName = 'Higher aim', ends = { 'Car higher when fast', 'Car lower when fast' }, defaultValue = 0.4, minValue = -1.0, maxValue = 1.0, format = '%+.2f m', kind = 'slider' },
  groupEnabled = { displayName = 'Group framing', hint = 'When off, only your car is framed. The group composition still runs, so a car joining or leaving is a ramp, not a cut.', defaultValue = 0, kind = 'cbox' },
  groupInnerRadius = { displayName = 'Full weight within', ends = { 'Only close cars pull', 'Far cars pull too' }, hint = 'Cars closer than this count at full weight.', defaultValue = 11.0, minValue = 1.0, maxValue = 100.0, format = '%.0f m', kind = 'slider' },
  groupOuterRadius = { displayName = 'Ignore beyond', ends = { 'Only nearby rivals', 'Rivals far ahead' }, hint = 'Cars farther away than this are left out of the group.', defaultValue = 49.0, minValue = 5.0, maxValue = 300.0, format = '%.0f m', kind = 'slider' },
  groupMaxCars = { displayName = 'Cars in group', ends = { 'Your car + a few', 'A whole pack' }, hint = 'Most cars kept in the frame. You are always included. The rest are ignored.', defaultValue = 8, minValue = 1, maxValue = 16, format = '%.0f', kind = 'slider' },
  groupLookahead = { displayName = 'Look-ahead', ends = { 'Centred', 'Room ahead of the group' }, hint = 'Screen-angle lead along the group line. Speed sets direction only.', defaultValue = 1.0, minValue = 0.0, maxValue = 10.0, format = '%.1f°', kind = 'slider' },
  groupAimDamping = { displayName = 'Aim damping', ends = { 'Snappy re-aim', 'Slow, calm re-aim' }, hint = 'How quickly the camera follows the group aim point as the group changes shape.', defaultValue = 0.5, minValue = 0.01, maxValue = 3.0, format = '%.2f s', kind = 'slider' },
  groupDeadZone = { displayName = 'Dead zone', ends = { 'Tight', 'Loose' }, hint = 'The group aim point can wander this far off centre before the camera follows it.', defaultValue = 0.06, minValue = 0.0, maxValue = 0.5, format = '%.2f', kind = 'slider' },
  groupSoftZone = { displayName = 'Soft zone', ends = { 'Early', 'Late' }, hint = 'Where the pull toward the group aim point starts to stiffen.', defaultValue = 0.60, minValue = 0.1, maxValue = 1.0, format = '%.2f', kind = 'slider' },
  groupHardMargin = { displayName = 'Hard limit margin', defaultValue = 0.05, minValue = 0.0, maxValue = 0.3, format = '%.2f', kind = 'slider' },
  groupSafeFrame = { displayName = 'Group fills frame', ends = { 'Room around the group', 'Group to the edges' }, hint = 'How much of the frame the group should fill before the lens widens.', defaultValue = 0.55, minValue = 0.4, maxValue = 1.0, format = '%.2f', kind = 'slider' },
  groupFovSoftMax = { displayName = 'Widest grouped lens', ends = { 'Backs off sooner', 'Widens a lot first' }, hint = 'The group widens the lens up to this angle before it moves back.', defaultValue = 40.0, minValue = 20.0, maxValue = 120.0, format = '%.0f°', kind = 'slider' },
  groupFovDamping = { displayName = 'Lens damping', ends = { 'Lens reacts fast', 'Lens drifts slowly' }, defaultValue = 0.5, minValue = 0.01, maxValue = 3.0, format = '%.2f s', kind = 'slider' },
  groupDistanceDamping = { displayName = 'Distance damping', ends = { 'Moves back fast', 'Moves back slowly' }, defaultValue = 0.5, minValue = 0.01, maxValue = 3.0, format = '%.2f s', kind = 'slider' },
  groupHysteresis = { displayName = 'Distance hysteresis', ends = { 'Adjusts often', 'Holds still longer' }, hint = 'Extra group size tolerated before the camera moves back, so it does not hunt.', defaultValue = 0.03, minValue = 0.0, maxValue = 0.2, format = '%.2f', kind = 'slider' },
  groupHeroZone = { displayName = 'Hero window', ends = { 'Your car stays central', 'Your car can roam' }, hint = 'Hard limit for the projected hero-box centre. It overrides centroid centring, but not collision safety.', defaultValue = 0.41, minValue = 0.2, maxValue = 1.0, format = '%.2f', kind = 'slider' },
  -- Per-zone shape: each guide gets its own horizontal/vertical offset and scale, so the zones can
  -- be biased independently while still nesting inside their parent.
  groupDeadOffsetX = zoneOffset('Offset H', 'Moves the aim dead zone left or right.'),
  groupDeadOffsetY = zoneOffset('Offset V', 'Moves the aim dead zone up or down.'),
  groupDeadScaleX = zoneScale('Scale H', 'Stretches the aim dead zone sideways.', 2.0),
  groupDeadScaleY = zoneScale('Scale V', 'Stretches the aim dead zone vertically.', 0.98),
  groupSoftOffsetX = zoneOffset('Offset H', 'Moves the aim soft zone left or right.'),
  groupSoftOffsetY = zoneOffset('Offset V', 'Moves the aim soft zone up or down.'),
  groupSoftScaleX = zoneScale('Scale H', 'Stretches the aim soft zone sideways.'),
  groupSoftScaleY = zoneScale('Scale V', 'Stretches the aim soft zone vertically.'),
  groupHardOffsetX = zoneOffset('Offset H', 'Moves the aim limit left or right.'),
  groupHardOffsetY = zoneOffset('Offset V', 'Moves the aim limit up or down.'),
  groupHardScaleX = zoneScale('Scale H', 'Stretches the aim limit sideways.'),
  groupHardScaleY = zoneScale('Scale V', 'Stretches the aim limit vertically.'),
  groupHeroOffsetX = zoneOffset('Offset H', 'Moves the hero zone left or right.'),
  groupHeroOffsetY = zoneOffset('Offset V', 'Moves the hero zone up or down.'),
  groupHeroScaleX = zoneScale('Scale H', 'Stretches the hero zone sideways.', 1.35),
  groupHeroScaleY = zoneScale('Scale V', 'Stretches the hero zone vertically.', 0.80),
}

---@type table<string, ParamDef>
local controlParams = {
  glanceTransitionDuration = { displayName = 'Glance transition time', defaultValue = 0.15, minValue = 0.0, maxValue = 1.0, format = '%.2f s', kind = 'slider' },
  disableGlance = { displayName = 'Ignore glance left/right/back', defaultValue = 0, kind = 'cbox' },
  keepViewOnCarSwitch = { displayName = 'Keep view when switching cars', defaultValue = 0, kind = 'cbox' },
  gamepadControlScheme = { displayName = 'Gamepad', defaultValue = 2, kind = 'scheme' },
  mouseControlScheme = { displayName = 'Mouse', defaultValue = 1, kind = 'scheme' },
  wheelAction = { displayName = 'Wheel', defaultValue = 2, options = WHEEL_ACTIONS, kind = 'scheme' },
  wheelModifier1Key = { displayName = 'Extra key 1', defaultValue = 1, options = WHEEL_MODIFIER_KEYS, kind = 'scheme' },
  wheelModifier1Action = { displayName = 'Extra key 1 + wheel', defaultValue = 0, options = WHEEL_ACTIONS, kind = 'scheme' },
  wheelModifier2Key = { displayName = 'Extra key 2', defaultValue = 2, options = WHEEL_MODIFIER_KEYS, kind = 'scheme' },
  wheelModifier2Action = { displayName = 'Extra key 2 + wheel', defaultValue = 1, options = WHEEL_ACTIONS, kind = 'scheme' },
  orbitStickDeadzone = { displayName = 'Orbit stick deadzone', defaultValue = 0.03, minValue = 0.0, maxValue = 0.95, format = '%.2f', kind = 'slider' },
  orbitSens = { displayName = 'Orbit speed', defaultValue = 1.0, minValue = 0.2, maxValue = 5.0, format = '%.2f', kind = 'slider' },
  zoomStickDeadzone = { displayName = 'Zoom stick deadzone', defaultValue = 0.03, minValue = 0.0, maxValue = 0.95, format = '%.2f', kind = 'slider' },
  zoomSens = { displayName = 'Zoom speed', defaultValue = 1.0, minValue = 0.2, maxValue = 5.0, format = '%.2f', kind = 'slider' },
  groupGuides = { displayName = 'Show group guides', defaultValue = 0, kind = 'cbox' },
  groupGreenArea = { displayName = 'Show green area', defaultValue = 0, kind = 'cbox' },
}

---@type table<string, ParamDef>
local collisionParams = {
  collisionHandlingMethod = { displayName = 'Handling method', defaultValue = 4, minValue = 0, maxValue = 4, kind = 'scheme' },
  disableCollisionWhenRecentered = { displayName = 'No obstacle checks while straightened', defaultValue = 0, kind = 'cbox' },
  collisionKeepSubjectSize = { displayName = 'Keep car the same size when pulled in', defaultValue = 1, kind = 'cbox' },
  collisionGroundClearance = { displayName = 'Clearance over ground', ends = { 'Skims the ground', 'Floats high' }, defaultValue = 0.3, minValue = 0.05, maxValue = 5.0, format = '%.2f m', kind = 'slider' },
  collisionMaxFov = { displayName = 'Widest pulled-in lens', ends = { 'Gentle widening', 'Strong widening' }, defaultValue = 90.0, minValue = 30.0, maxValue = 170.0, format = '%.0f°', kind = 'slider' },
  collisionMaxHitHeight = { displayName = 'Ignore above', ends = { 'Only low walls block', 'Anything blocks' }, hint = 'Track only: hits higher than this above the car (trunks, banks) are ignored. A camera higher than this over the car also counts as a high shot.', defaultValue = 4.0, minValue = 0.5, maxValue = 50.0, format = '%.1f m', kind = 'slider' },
  collisionIgnoreBeyondDistance = { displayName = 'Stop checking past', ends = { 'High shots ignore trees', 'High shots dodge trees' }, hint = 'High shots only: a camera above the car and farther than this stops checking for walls, so trees and banks stop pulling it in.', defaultValue = 10.0, minValue = 5.0, maxValue = 100.0, format = '%.0f m', kind = 'slider' },
  collisionTestTunnels = { displayName = 'Pull in under tunnels', defaultValue = 1, kind = 'cbox' },
  collisionMinDistance = { displayName = 'Closest to car', ends = { 'Tucks in tight', 'Stays back' }, defaultValue = 2.5, minValue = 0.1, maxValue = 75.0, format = '%.1f m', kind = 'slider' },
}

-- Helicopter is a built-in preset: a far, long-lens, lazily following shot.
-- It is fixed like the BeamNG.drive default preset; clone it to tune your own.
---@type table<string, number>
local HELICOPTER_DEFAULTS = {
  cameraDistance = 50.0,
  cameraFov = 14.0,
  cameraPitch = 8.0,
  cameraTargetHeightOffset = 0.0,
  cameraRelaxation = 30.0,
  cameraSlopeFollow = 0.5,
  dynamicFovAtSpeed = 0.0,
  dynamicPitchAtSpeed = 2.0,
  dynamicHeightAtSpeed = 0.4,
}

-- A copy, not the defaults table itself: presets hand this config out and a later in-place write
-- must not rewrite the built-in.
---@type table<string, number>
local helicopterPresetConfig = {}
for key, value in pairs(HELICOPTER_DEFAULTS) do
  helicopterPresetConfig[key] = value
end

---@param key string
---@return ParamDef
local function getParamDef(key)
  return cameraParams[key] or controlParams[key] or collisionParams[key]
end

---@type table<string, ac.StoredValue>
local paramStorage = {}

---@param params table<string, ParamDef>
local function registerParams(params)
  for key, param in pairs(params) do
    paramStorage[key] = ac.storage(key, param.defaultValue)
  end
end

---@param key string
---@return ac.StoredValue
local function getParamStorage(key)
  return paramStorage[key]
end

---@param key string
---@return number
local function getDefaultVal(key)
  return getParamDef(key).defaultValue
end

---@param key string
---@return number
local function getParamVal(key)
  return tonumber(getParamStorage(key):get()) or 0.0
end

-- The zone geometry and the slider limits are derived from the stored parameters, so they only
-- change when a parameter does. They are read once per slider and once per frame by the guides, so
-- the derived tables are versioned instead of rebuilt on every redraw.
local paramsVersion = 0

---Exposed so presets can cache a derived flag until a parameter actually moves.
---@return integer
local function getParamsVersion()
  return paramsVersion
end

---@param key string
---@param value number
local function setParamVal(key, value)
  getParamStorage(key):set(value)
  paramsVersion = paramsVersion + 1
end

---@param key string
local function resetParamVal(key)
  local paramDef = getParamDef(key)
  if paramDef == nil then return end
  setParamVal(key, getDefaultVal(key))
end

-- The sliders that describe the shot rather than the framing rules. The Main tab's Reset only
-- restores these; the group and zone sliders live on the other tabs and should survive a view
-- reset, otherwise every straighten wipes the framing tuning.
local VIEW_PARAM_KEYS = {
  'cameraDistance', 'cameraFov', 'cameraPitch', 'cameraTargetHeightOffset',
  'cameraRelaxation', 'cameraSlopeFollow',
  'dynamicFovAtSpeed', 'dynamicPitchAtSpeed', 'dynamicHeightAtSpeed',
}

local function resetViewParams()
  for _, key in ipairs(VIEW_PARAM_KEYS) do
    setParamVal(key, Presets.getReferenceParamVal(key))
  end
end

---@param paramVal number?
---@param paramDef ParamDef
---@param defaultVal number?
---@return number
local function clampParamValIfNeeded(paramVal, paramDef, defaultVal)

  if paramVal and paramDef.minValue ~= nil then
    paramVal = math.max(paramDef.minValue, paramVal)
  end

  if paramVal and paramDef.maxValue ~= nil then
    paramVal = math.min(paramDef.maxValue, paramVal)
  end

  return paramVal or defaultVal or paramDef.defaultValue
end

registerParams(cameraParams)
registerParams(controlParams)
registerParams(collisionParams)

-- One-time migration for the group's zone offsets. The old defaults pushed the dead and hero
-- zones down the frame (groupDeadOffsetY = -0.41, groupHeroOffsetY = -0.23); every install has
-- those written into orbitcam.ini, so lowering the code default alone would never reach the
-- camera. Reset them, but only where they still hold the old default: a tuned value is the
-- owner's. The version key makes this run once, so a deliberate -0.41 set later survives.
local GROUP_COMPOSITION_VERSION = 1
local groupCompositionVersion = ac.storage('groupCompositionVersion', 0) --[[@as ac.StoredValue]]
if tonumber(groupCompositionVersion:get()) ~= GROUP_COMPOSITION_VERSION then
  local legacyDefaults = {
    groupDeadOffsetY = -0.41,
    groupHeroOffsetY = -0.23,
  }
  for key, legacy in pairs(legacyDefaults) do
    local stored = tonumber(getParamStorage(key):get())
    if stored ~= nil and math.abs(stored - legacy) < 0.005 then
      setParamVal(key, getDefaultVal(key))
    end
  end
  groupCompositionVersion:set(GROUP_COMPOSITION_VERSION)
end

Presets.initialize({
  cameraParams = cameraParams,
  getParamDef = getParamDef,
  getParamVal = getParamVal,
  setParamVal = setParamVal,
  getParamsVersion = getParamsVersion,
  clampParamValIfNeeded = clampParamValIfNeeded,
  resetViewParams = resetViewParams,
  builtInPresets = {
    { id = 'helicopter', name = 'Helicopter', cameraConfig = helicopterPresetConfig },
  },
})

---@param key string
---@param value number
function M.set(key, value)
  setParamVal(key, value)
end

---@param key string
---@return number
function M.get(key)
  local paramDef = getParamDef(key)
  local paramVal = getParamVal(key)

  return clampParamValIfNeeded(paramVal, paramDef, getDefaultVal(key))
end

---Bumped by every parameter write, so a reader can tell when its own cache is stale.
---@return integer
function M.getParamsVersion()
  return paramsVersion
end

---@class ParamsBridgeLayout
---@field seqNum integer
---@field ready boolean
---@field cameraDistance number
---@field cameraFov number
---@field cameraTargetHeightOffset number
---@field cameraPitch number
---@field cameraRelaxation number
---@field cameraLowSpeedStabilization boolean
---@field cameraSlopeFollow number
---@field dynamicFovAtSpeed number
---@field dynamicPitchAtSpeed number
---@field dynamicHeightAtSpeed number
---@field glanceTransitionDuration number
---@field collisionHandlingMethod integer
---@field disableCollisionWhenRecentered boolean
---@field keepViewOnCarSwitch boolean
---@field collisionKeepSubjectSize boolean
---@field collisionGroundClearance number
---@field collisionMaxFov number
---@field collisionMinDistance number
---@field collisionMaxHitHeight number
---@field collisionIgnoreBeyondDistance number
---@field collisionTestTunnels boolean
---@field groupEnabled boolean
---@field groupInnerRadius number
---@field groupOuterRadius number
---@field groupMaxCars integer
---@field groupLookahead number
---@field groupAimDamping number
---@field groupDeadZone number
---@field groupSoftZone number
---@field groupHardMargin number
---@field groupSafeFrame number
---@field groupFovSoftMax number
---@field groupFovDamping number
---@field groupDistanceDamping number
---@field groupHysteresis number
---@field groupHeroZone number
---@field groupDeadOffsetX number
---@field groupDeadOffsetY number
---@field groupDeadScaleX number
---@field groupDeadScaleY number
---@field groupSoftOffsetX number
---@field groupSoftOffsetY number
---@field groupSoftScaleX number
---@field groupSoftScaleY number
---@field groupHardOffsetX number
---@field groupHardOffsetY number
---@field groupHardScaleX number
---@field groupHardScaleY number
---@field groupHeroOffsetX number
---@field groupHeroOffsetY number
---@field groupHeroScaleX number
---@field groupHeroScaleY number

---@type ParamsBridgeLayout?
local paramsBridge = Bridges and Bridges.connectParams()

---False when the extension half is missing, so the group framing sliders are hidden.
M.cameraScriptAvailable = framingOk and bridgesOk

-- Every key M.update publishes to the camera, in the bridge's field order. The per-zone shape keys
-- come last, in the nesting order the camera and the HUD read them in.
local PUBLISH_KEYS = {
  'cameraDistance', 'cameraFov', 'cameraTargetHeightOffset', 'cameraPitch', 'cameraRelaxation',
  'cameraLowSpeedStabilization', 'cameraSlopeFollow', 'dynamicFovAtSpeed', 'dynamicPitchAtSpeed',
  'dynamicHeightAtSpeed',
  'glanceTransitionDuration', 'collisionHandlingMethod', 'disableCollisionWhenRecentered',
  'keepViewOnCarSwitch', 'collisionKeepSubjectSize', 'collisionGroundClearance', 'collisionMaxFov',
  'collisionMinDistance', 'collisionMaxHitHeight', 'collisionIgnoreBeyondDistance',
  'collisionTestTunnels', 'groupEnabled', 'groupInnerRadius',
  'groupOuterRadius', 'groupMaxCars', 'groupLookahead', 'groupAimDamping', 'groupDeadZone',
  'groupSoftZone', 'groupHardMargin', 'groupSafeFrame', 'groupFovSoftMax', 'groupFovDamping',
  'groupDistanceDamping', 'groupHysteresis', 'groupHeroZone',
  'groupHardOffsetX', 'groupHardOffsetY', 'groupHardScaleX', 'groupHardScaleY',
  'groupSoftOffsetX', 'groupSoftOffsetY', 'groupSoftScaleX', 'groupSoftScaleY',
  'groupDeadOffsetX', 'groupDeadOffsetY', 'groupDeadScaleX', 'groupDeadScaleY',
  'groupHeroOffsetX', 'groupHeroOffsetY', 'groupHeroScaleX', 'groupHeroScaleY',
}

-- Stored as 0/1 so the sliders and presets can carry them; the camera expects a flag.
local BOOLEAN_KEYS = {
  disableCollisionWhenRecentered = true,
  keepViewOnCarSwitch = true,
  cameraLowSpeedStabilization = true,
  collisionKeepSubjectSize = true,
  collisionTestTunnels = true,
  groupEnabled = true,
}

---@type table<string, any>
M.cameraConfig = {}
for i = 1, #PUBLISH_KEYS do
  local key = PUBLISH_KEYS[i]
  local default = getParamDef(key).defaultValue
  M.cameraConfig[key] = BOOLEAN_KEYS[key] and default == 1 or default
end

M.LABEL_COL = 170
local LABEL_COL = M.LABEL_COL
-- Labels are neutral. A value that differs from the preset gets one small accent dot in the gutter
-- instead of a recoloured label; the accent is kept for live state (selected tab, grabs, choices).
local LABEL_INK = rgbm(1, 1, 1, 0.86)
M.SLIDER_W = 230 -- controls stop here instead of spanning the window; the end captions fit under it
local SLIDER_W = M.SLIDER_W
local dotPos = vec2()
-- x, y: the cursor before the marked row was drawn (window space, numbers only: no vec2 per frame).
local function markModified(x, y)
  ui.drawCircleFilled(dotPos:set(x - 8, y + ui.frameHeight() / 2), 2.5, theme.C.accent, 8)
end
local paramsPublished = false

-- ImGui ids are built from a parameter key that never changes, so build each id string once instead
-- of concatenating a fresh one on every redraw.
---@param cache table<string, string>
---@param key string
---@param prefix string
---@param suffix? string
---@return string
local function intern(cache, key, prefix, suffix)
  local value = cache[key]
  if value == nil then
    value = prefix .. key .. (suffix or '')
    cache[key] = value
  end
  return value
end

---@type table<string, string>
local hashIds = {}
---@type table<string, string>
local checkboxLabels = {}
---@type table<string, string>
local accordionIds = {}

---The section's tree-node label with its stable ImGui id: the visible title, then the id after ###.
---@param title string
---@return string
local function accordionId(title)
  local id = accordionIds[title]
  if id == nil then
    id = title .. '###orbitcam_group_' .. title
    accordionIds[title] = id
  end
  return id
end

-- Style colours allocate an rgbm per read and only move when the theme does, so sample them through
-- a slowly refreshed cache instead of every drawn overlay.
---@type table<integer, { value: rgbm, seen: integer }>
local styleColors = {}
local styleColorClock = 0
local STYLE_COLOR_MAX_AGE = 600

---@param id integer
---@return rgbm
local function styleColor(id)
  styleColorClock = styleColorClock + 1
  local entry = styleColors[id]
  if entry == nil then
    entry = { value = ui.styleColor(id), seen = styleColorClock }
    styleColors[id] = entry
  elseif styleColorClock - entry.seen >= STYLE_COLOR_MAX_AGE then
    entry.value, entry.seen = ui.styleColor(id), styleColorClock
  end
  return entry.value
end

-- The hero window is independent; the removed aim zones remain stored only for old presets.
local ZONE_SHAPE = {
  hero = { prefix = 'groupHero', size = 'groupHeroZone' },
}

-- The sliders whose bounds are derived from a neighbour. Every other slider is bounded by its own
-- definition, so it skips the zone work (and the cache) entirely.
---@type table<string, boolean>
local derivedLimitKeys = {
  groupOuterRadius = true,
  groupSafeFrame = true,
}
for _, spec in pairs(ZONE_SHAPE) do
  derivedLimitKeys[spec.size] = true
  derivedLimitKeys[spec.prefix .. 'OffsetX'] = true
  derivedLimitKeys[spec.prefix .. 'OffsetY'] = true
  derivedLimitKeys[spec.prefix .. 'ScaleX'] = true
  derivedLimitKeys[spec.prefix .. 'ScaleY'] = true
end

-- Without the extension half there is no group framing. Zero zones keep the guides overlay and the
-- slider limits harmless instead of erroring.
local ZERO_ZONE = { cx = 0.0, cy = 0.0, hx = 0.0, hy = 0.0 }
local NO_ZONES = { hard = ZERO_ZONE, soft = ZERO_ZONE, dead = ZERO_ZONE, hero = ZERO_ZONE }

-- Resolve the single hero window from a value getter. Old aim-zone keys are ignored.
---@param get fun(key: string): number
---@return table<string, {cx: number, cy: number, hx: number, hy: number}>
local function resolveZones(get)
  if framing == nil then return NO_ZONES end
  local spec = ZONE_SHAPE.hero
  local size = get(spec.size)
  local cx, hx = framing.nest(get(spec.prefix .. 'OffsetX'),
    math.clamp(size * get(spec.prefix .. 'ScaleX'), 0.0, 1.0), 0.0, 1.0)
  local cy, hy = framing.nest(get(spec.prefix .. 'OffsetY'),
    math.clamp(size * get(spec.prefix .. 'ScaleY'), 0.0, 1.0), 0.0, 1.0)
  return {
    hard = ZERO_ZONE,
    soft = ZERO_ZONE,
    dead = ZERO_ZONE,
    hero = { cx = cx, cy = cy, hx = hx, hy = hy },
  }
end

-- Cached zone geometry: one set from the published config (guides), one from the stored values
-- (slider limits). Each is rebuilt only when its source changed.
local publishedVersion = 0
local publishedZonesVersion = -1
local publishedZones = {}
local paramZonesVersion = -1
local paramZonesCache = {}
-- Slider bounds are derived too; one entry per parameter key.
local limitsCache = {}

-- Publishing the camera config runs every frame; `publishedChanged` carries the "something moved"
-- answer out of `publishInto` so the per-frame path does not build a closure for it.
local publishedChanged = false

---@param config table<string, any>
---@param key string
---@param value any
local function publishInto(config, key, value)
  if value ~= config[key] then publishedChanged = true end
  config[key] = value
end

---Zone geometry as published to the camera, for the guides overlay.
---@return table<string, {cx: number, cy: number, hx: number, hy: number}>
function M.getZones()
  -- The guides read this every frame; the camera only republishes when a parameter changed.
  if publishedZonesVersion ~= publishedVersion then
    local config = M.cameraConfig
    publishedZones = resolveZones(function(key)
      return tonumber(config[key]) or 0.0
    end)
    publishedZonesVersion = publishedVersion
  end
  return publishedZones
end

-- Same nesting, resolved from the stored values, for the slider limits.
---@return table<string, {cx: number, cy: number, hx: number, hy: number}>
local function paramZones()
  if paramZonesVersion ~= paramsVersion then
    paramZonesCache = resolveZones(M.get)
    paramZonesVersion = paramsVersion
  end
  return paramZonesCache
end
local recenterRequested = false
local recenterKeepValuesRequested = false
---@class LiveCameraValues
---@field active boolean
---@field cameraDistance number
---@field cameraFov number
---@field cameraPitch number
---@field cameraTargetHeightOffset number
---@field orbitDistance number
---@field orbitPitch number
---@field orbitFov number

---@type LiveCameraValues
local liveCameraValues = {
  active = false,
  cameraDistance = 0.0,
  cameraFov = 0.0,
  cameraPitch = 0.0,
  cameraTargetHeightOffset = 0.0,
  orbitDistance = 0.0,
  orbitPitch = 0.0,
  orbitFov = 0.0,
}

---@type table<string, string>
local LIVE_CAMERA_VALUE_KEYS = {
  cameraDistance = 'cameraDistance',
  cameraFov = 'cameraFov',
  cameraPitch = 'cameraPitch',
  cameraTargetHeightOffset = 'cameraTargetHeightOffset',
}

---@param active boolean
---@param distance number
---@param fov number
---@param pitch number
---@param height number
---@param orbitDistance number
---@param orbitPitch number
---@param orbitFov number
function M.setLiveCameraValues(active, distance, fov, pitch, height, orbitDistance, orbitPitch, orbitFov)
  liveCameraValues.active = active
  liveCameraValues.cameraDistance = distance
  liveCameraValues.cameraFov = fov
  liveCameraValues.cameraPitch = pitch
  liveCameraValues.cameraTargetHeightOffset = height
  liveCameraValues.orbitDistance = orbitDistance
  liveCameraValues.orbitPitch = orbitPitch
  liveCameraValues.orbitFov = orbitFov
end

local function setDistanceAndPitchFromOrbit()
  if not liveCameraValues.active then return end
  setParamVal('cameraDistance', clampParamValIfNeeded(
    liveCameraValues.orbitDistance,
    cameraParams.cameraDistance
  ))
  setParamVal('cameraPitch', clampParamValIfNeeded(
    liveCameraValues.orbitPitch,
    cameraParams.cameraPitch
  ))
  setParamVal('cameraFov', clampParamValIfNeeded(
    liveCameraValues.orbitFov,
    cameraParams.cameraFov
  ))
end

---@param keepPitchAndDistance boolean
function M.requestRecenter(keepPitchAndDistance)
  recenterRequested = true
  recenterKeepValuesRequested = keepPitchAndDistance
end

---@return boolean requested
---@return boolean keepPitchAndDistance
function M.consumeRecenterRequest()
  local requested = recenterRequested
  local keepPitchAndDistance = recenterKeepValuesRequested
  recenterRequested = false
  recenterKeepValuesRequested = false
  return requested, keepPitchAndDistance
end

function M.update()
  local cameraConfig = M.cameraConfig

  publishedChanged = not paramsPublished

  for i = 1, #PUBLISH_KEYS do
    local key = PUBLISH_KEYS[i]
    local value
    if BOOLEAN_KEYS[key] then
      value = M.get(key) == 1
    elseif key == 'groupMaxCars' then
      value = math.floor(M.get(key))
    else
      value = M.get(key)
    end
    publishInto(cameraConfig, key, value)
  end

  -- The group limits nest: the aim zones sit inside the aim limit, the hero zone inside that, and
  -- the frame target must leave room for the hero zone. Each slider is legal on its own, but a
  -- contradictory combination makes the aim, lens and distance controllers fight (a visible
  -- pump), so resolve it to the nearest legal set before publishing. The per-zone sliders are
  -- limited to legal values when drawn, and the camera resolves any contradictory set that arrives
  -- from a preset (each zone nests inside its parent).
  publishInto(cameraConfig, 'groupOuterRadius',
    math.max(cameraConfig.groupOuterRadius, cameraConfig.groupInnerRadius))
  local heroHalfX = math.min(cameraConfig.groupHeroZone * cameraConfig.groupHeroScaleX, 1.0)
  local heroHalfY = math.min(cameraConfig.groupHeroZone * cameraConfig.groupHeroScaleY, 1.0)
  publishInto(cameraConfig, 'groupSafeFrame',
    math.max(cameraConfig.groupSafeFrame, heroHalfX, heroHalfY))

  if paramsBridge == nil or not publishedChanged then return end
  publishedVersion = publishedVersion + 1

  paramsBridge.ready = false
  for i = 1, #PUBLISH_KEYS do
    local key = PUBLISH_KEYS[i]
    paramsBridge[key] = cameraConfig[key]
  end
  paramsBridge.seqNum = (paramsBridge.seqNum + 1) % Compat.UINT32_WRAP
  paramsBridge.ready = true
  paramsPublished = true
end

---Effective bounds for a slider. Some group values nest (the frame target must leave room for the
---hero window is independent, but its size, scale and offset still stay inside the frame), so the
---slider only offers the legal range instead of letting a contradictory value through.
---@param key string
---@return number minValue
---@return number maxValue
local function getParamLimits(key)
  -- Every slider asks for its bounds on every redraw, but only the nested group sliders derive them
  -- from another parameter; everything else is bounded by its own definition.
  if framing == nil or not derivedLimitKeys[key] then
    local paramDef = getParamDef(key)
    return paramDef.minValue, paramDef.maxValue
  end

  -- The answer only moves when a parameter does, so cache it against the parameter version.
  local cached = limitsCache[key]
  if cached ~= nil and cached.version == paramsVersion then
    return cached.minValue, cached.maxValue
  end

  local paramDef = getParamDef(key)
  local lo = paramDef.minValue ---@type number
  local hi = paramDef.maxValue ---@type number
  local zones = paramZones()

  -- The Hero window is bounded by the frame; its offset is limited to what the frame has left.
  for _, spec in pairs(ZONE_SHAPE) do
    local parent = spec.parent and zones[spec.parent] or { cx = 0.0, cy = 0.0, hx = 1.0, hy = 1.0 }
    local size = M.get(spec.size) or 0.0
    local sx = M.get(spec.prefix .. 'ScaleX') or 1.0
    local sy = M.get(spec.prefix .. 'ScaleY') or 1.0
    local parentHalfX = parent.hx
    local parentHalfY = parent.hy
    local halfX = math.min(size * sx, parentHalfX)
    local halfY = math.min(size * sy, parentHalfY)
    if key == spec.prefix .. 'ScaleX' then
      hi = math.min(hi, parentHalfX / math.max(size, 0.001))
    elseif key == spec.prefix .. 'ScaleY' then
      hi = math.min(hi, parentHalfY / math.max(size, 0.001))
    elseif key == spec.prefix .. 'OffsetX' then
      lo = math.max(lo, parent.cx - parentHalfX + halfX)
      hi = math.min(hi, parent.cx + parentHalfX - halfX)
    elseif key == spec.prefix .. 'OffsetY' then
      lo = math.max(lo, parent.cy - parentHalfY + halfY)
      hi = math.min(hi, parent.cy + parentHalfY - halfY)
    elseif key == spec.size then
      -- The base size is shared by both axes, so it is limited by the tighter one.
      hi = math.min(hi, parentHalfX / math.max(sx, 0.01), parentHalfY / math.max(sy, 0.01))
    end
  end

  if key == 'groupOuterRadius' then
    lo = math.max(lo, M.get('groupInnerRadius') or 0.0)
  elseif key == 'groupSafeFrame' then
    lo = math.max(lo, zones.hero.hx, zones.hero.hy)
  end
  if hi < lo then hi = lo end
  limitsCache[key] = { version = paramsVersion, minValue = lo, maxValue = hi }
  return lo, hi
end

-- Caption widths come from constant strings; measure each one once and let the cache expire slowly
-- so a UI-scale change still corrects itself.
---@type table<string, { value: number, seen: integer }>
local measuredTexts = {}
local textClock = 0
local TEXT_MAX_AGE = 600

---@param text string
---@return number
local function textWidth(text)
  textClock = textClock + 1
  local entry = measuredTexts[text]
  if entry == nil then
    entry = { value = ui.measureText(text).x, seen = textClock }
    measuredTexts[text] = entry
  elseif textClock - entry.seen >= TEXT_MAX_AGE then
    entry.value, entry.seen = ui.measureText(text).x, textClock -- refresh in place: no table per refresh
  end
  return entry.value
end

-- Slider ranks: one hero per tab is a step taller with a bold label; the fine-shape rows of each
-- zone are a step thinner with dim labels, so a zone reads as "size, then shape".
M.HERO = 1
M.MINOR = 2
local HERO_LABEL_SIZE = 16
local HERO_PADDING = vec2(4, 7)
local MINOR_PADDING = vec2(4, 1)
local DIM_COLOR = theme.C.dim

---@param key string
---@param modified boolean
---@param rank integer?
local function drawParamLabel(key, modified, rank)
  local paramDef = getParamDef(key)
  if paramDef == nil then return end
  local markX, markY = ui.getCursorX(), ui.getCursorY()

  if rank == M.HERO then
    -- ImGui labels cannot take a DWrite face, so the hero's label is drawn text in the body face.
    ui.alignTextToFramePadding()
    ui.pushDWriteFont(theme.BODY)
    ui.dwriteText(paramDef.displayName, HERO_LABEL_SIZE, theme.C.white)
    ui.popDWriteFont()
  else
    ui.textColored(paramDef.displayName, rank == M.MINOR and DIM_COLOR or LABEL_INK)
  end
  if modified then markModified(markX, markY) end
end

---@param key string
---@param highlightIfModified boolean
---@param rank integer? M.HERO or M.MINOR
function M.drawSlider(key, highlightIfModified, rank)
  local paramDef = getParamDef(key)
  if paramDef == nil or paramDef.kind ~= 'slider' then return end
  if paramDef.format == nil then return end

  local valueObj = getParamStorage(key)
  local minValue, maxValue = getParamLimits(key)
  local storedValue = clampParamValIfNeeded(tonumber(valueObj:get()), paramDef, getDefaultVal(key))
  local value = math.clamp(storedValue, minValue, maxValue)
  -- Keep the stored value legal too, so a preset or an older build cannot leave the slider
  -- showing a value the camera is not using.
  if value ~= storedValue then setParamVal(key, value) end
  local modified = highlightIfModified and Presets.isParamModified(key)

  local padding = rank == M.HERO and HERO_PADDING or rank == M.MINOR and MINOR_PADDING or nil
  if padding ~= nil then ui.pushStyleVar(ui.StyleVar.FramePadding, padding) end

  drawParamLabel(key, modified, rank)
  ui.sameLine(LABEL_COL)

  local sliderWidth = math.min(SLIDER_W, ui.availableSpaceX())
  ui.pushItemWidth(sliderWidth)
  local newValue, changed = theme.slider(
    intern(hashIds, key, '##'),
    value,
    minValue,
    maxValue,
    paramDef.format
  )
  ui.popItemWidth()
  if padding ~= nil then ui.popStyleVar() end

  -- The live value sits under the label, in the caption row's empty label column: inside the slider
  -- it collided with the grab and, in the digit face, spilled past the frame onto the end captions.
  local liveValueKey = LIVE_CAMERA_VALUE_KEYS[key]
  local liveValueText = nil
  if liveCameraValues.active and liveValueKey ~= nil then
    liveValueText = string.format(paramDef.format, liveCameraValues[liveValueKey])
  end

  if ui.itemHovered() and ui.mouseDown(ui.MouseButton.Right) then
    resetParamVal(key)
  end
  if paramDef.hint ~= nil and ui.itemHovered() then
    ui.setTooltip(paramDef.hint)
  end

  if changed then
    setParamVal(key, newValue)
  end

  if paramDef.ends ~= nil then
    local captionColor = styleColor(ui.StyleColor.TextDisabled)
    if liveValueText ~= nil then
      ui.dwriteText(liveValueText, ui.textLineHeight(), captionColor)
      ui.sameLine(LABEL_COL)
    else
      ui.setCursorX(LABEL_COL)
    end
    ui.textColored(paramDef.ends[1], captionColor)
    ui.sameLine(LABEL_COL + sliderWidth - textWidth(paramDef.ends[2]))
    ui.textColored(paramDef.ends[2], captionColor)
  end
end

---@param key string
---@param highlightIfModified boolean
function M.drawScheme(key, highlightIfModified)
  local paramDef = getParamDef(key)
  if paramDef == nil or paramDef.kind ~= 'scheme' then return end
  if paramDef.options == nil then return end

  local valueObj = getParamStorage(key)
  local optInd = clampParamValIfNeeded(tonumber(valueObj:get()), paramDef, getDefaultVal(key)) ---@cast optInd integer
  local modified = highlightIfModified and Presets.isParamModified(key)

  drawParamLabel(key, modified)
  ui.sameLine(LABEL_COL)
  ui.pushItemWidth(math.min(SLIDER_W, ui.availableSpaceX()))
  local comboOpen = ui.beginCombo(intern(hashIds, key, '##'), paramDef.options[optInd] --[[@as string]])

  if ui.itemHovered() and ui.mouseDown(ui.MouseButton.Right) then
    resetParamVal(key)
  end

  if comboOpen then
    for scheme = 0, #paramDef.options do
      local name = paramDef.options[scheme]
      if name ~= nil and ui.selectable(name .. '##' .. key .. scheme) then
        setParamVal(key, scheme)
      end
    end
    ui.endCombo()
  end

  ui.popItemWidth()
end

---@param key string
---@param highlightIfModified boolean
function M.drawCheckbox(key, highlightIfModified)
  local paramDef = getParamDef(key)
  if paramDef == nil or paramDef.kind ~= 'cbox' then return end

  local valueObj = getParamStorage(key)
  local value = clampParamValIfNeeded(tonumber(valueObj:get()), paramDef, getDefaultVal(key))
  local checked = value ~= 0
  local modified = highlightIfModified and Presets.isParamModified(key)

  local label = checkboxLabels[key]
  if label == nil then
    label = paramDef.displayName .. '##' .. key
    checkboxLabels[key] = label
  end
  local markX, markY = ui.getCursorX(), ui.getCursorY()
  ui.pushStyleColor(ui.StyleColor.Text, LABEL_INK)
  local changed = theme.checkbox(label, checked)
  ui.popStyleColor()
  if modified then markModified(markX, markY) end

  if ui.itemHovered() and ui.mouseDown(ui.MouseButton.Right) then
    resetParamVal(key)
  end

  if changed then
    setParamVal(key, checked and 0 or 1)
  end
end

---One joined control of equal-width segments (the Replay Scrubber look); the current one is lit.
---Returns the index clicked, if any.
---@param labels string[]
---@param current integer
---@return integer?
function M.drawSegmented(labels, current)
  return theme.segmented(labels, current, math.min(SLIDER_W, ui.availableSpaceX()), ui.frameHeight())
end

---@param label string
---@param rank integer? M.HERO draws the label a step larger, for a row whose taller controls follow
function M.drawRowLabel(label, rank)
  if rank == M.HERO then
    ui.alignTextToFramePadding()
    ui.pushDWriteFont(theme.BODY)
    ui.dwriteText(label, HERO_LABEL_SIZE, theme.C.white)
    ui.popDWriteFont()
  else
    ui.textColored(label, LABEL_INK)
  end
  ui.sameLine(LABEL_COL)
end

local CAPTION_COLOR = theme.C.dim
-- Section titles are constant strings; their capitals are built once.
---@type table<string, string>
local sectionCaps = {}

---A dim small-caps caption over a separator: it names the group without competing with it.
---@param title string
---@param hint string?
function M.drawSection(title, hint)
  ui.newLine()
  local caps = sectionCaps[title]
  if caps == nil then
    caps = title:upper()
    sectionCaps[title] = caps
  end
  ui.pushFont(ui.Font.Small)
  ui.textColored(caps, CAPTION_COLOR)
  ui.popFont()
  if hint ~= nil and ui.itemHovered() then ui.setTooltip(hint) end
  ui.separator()
end
local drawSection = M.drawSection

---A dim line saying why the controls below do nothing yet.
---@param text string
function M.drawNote(text)
  ui.textColored(text, CAPTION_COLOR)
end

-- collisionHandlingMethod is stored as one number; the window shows it as two choices.
-- 0 nothing blocks the camera, 1/2 pull in at walls (physics/visuals), 3/4 also rise over ground.
local riseChosen = true

-- Label rows are constant; hoisted so drawing the tab does not build fresh tables each frame.
local BLOCKED_BY_LABELS = { 'Nothing', 'Track', 'Track + trees' }
local BLOCKED_BY_ACTION_LABELS = { 'Pull in', 'Pull in + rise' }

-- The Main tab's Obstacles header carries the current choice, so it reads without opening it.
local OBSTACLES_STATES = { 'off', 'track', 'track + trees' }

---@return string state
---@return boolean on
function M.obstaclesState()
  local method = M.get('collisionHandlingMethod')
  return OBSTACLES_STATES[method == 0 and 1 or (method % 2 == 0 and 3 or 2)], method ~= 0
end

---Blocked by and When blocked: the choice every other obstacle control depends on. The Blocked by
---row is the hero of the obstacle controls, a step taller than the rows it reveals.
function M.drawObstaclesEssentials()
  local method = M.get('collisionHandlingMethod') ---@cast method integer
  if method ~= 0 then riseChosen = method >= 3 end
  local blockedBy = method == 0 and 1 or (method % 2 == 0 and 3 or 2)

  ui.pushStyleVar(ui.StyleVar.FramePadding, HERO_PADDING)
  M.drawRowLabel('Blocked by', M.HERO)
  local pickedBlockedBy = M.drawSegmented(BLOCKED_BY_LABELS, blockedBy)
  ui.popStyleVar()
  if pickedBlockedBy ~= nil then
    method = pickedBlockedBy == 1 and 0 or (riseChosen and 3 or 1) + (pickedBlockedBy == 3 and 1 or 0)
    setParamVal('collisionHandlingMethod', method)
  end
  if method == 0 then return end

  M.drawRowLabel('When blocked')
  local pickedAction = M.drawSegmented(BLOCKED_BY_ACTION_LABELS, riseChosen and 2 or 1)
  if pickedAction ~= nil then
    riseChosen = pickedAction == 2
    method = (riseChosen and 3 or 1) + (method % 2 == 0 and 1 or 0)
    setParamVal('collisionHandlingMethod', method)
  end
  if ui.itemHovered() then
    ui.setTooltip('Pull in: closer to the car at walls. Rise: also lifts over ground and tunnel ceilings.')
  end
  M.drawSlider('collisionMinDistance', true)
end

local drawObstaclesMore

---The Obstacles tab: everything the Main tab's Blocked by choice does not already show.
function M.drawObstaclesTab()
  local method = M.get('collisionHandlingMethod') ---@cast method integer
  if method == 0 then
    M.drawNote('Nothing blocks the camera. Turn obstacles on above.')
    return
  end

  M.drawMore('Fine tuning###orbitcam_more_obstacles', drawObstaclesMore)
end

drawObstaclesMore = function()
  local method = M.get('collisionHandlingMethod') ---@cast method integer
  drawSection('What counts as a wall')
  if method == 1 or method == 3 then M.drawSlider('collisionMaxHitHeight', true) end
  M.drawSlider('collisionIgnoreBeyondDistance', true)
  M.drawCheckbox('collisionTestTunnels', true)
  if ui.itemHovered() then
    ui.setTooltip('On: a high shot in a tunnel or under a bridge pulls in again after a second.')
  end

  drawSection('When pulled in')
  if method >= 3 then M.drawSlider('collisionGroundClearance', true) end
  M.drawCheckbox('collisionKeepSubjectSize', false)
  if M.get('collisionKeepSubjectSize') == 1 then
    M.drawSlider('collisionMaxFov', true)
  end

  drawSection('Exceptions')
  M.drawCheckbox('disableCollisionWhenRecentered', false)
  if ui.itemHovered() then
    ui.setTooltip('Saves a little CPU. Checks resume when you orbit or zoom.')
  end
end

---@return boolean
function M.collisionsSupported()
  return supportsCollisions
end

local captionedButtonPos = vec2()
-- Shared scratch for the row of captioned buttons; ImGui copies the size it is given.
local mainButtonSize = vec2()

-- Text metrics only change with the label or the available width, so measuring four buttons with
-- six DWrite calls every frame is wasted work. Cache the numbers per caption key.
---@class CaptionedButtonMetrics
---@field width number
---@field title string
---@field id string
---@field measuredAt number
---@field titleFont integer
---@field captionFont integer
---@field titleWidth number
---@field titleHeight number
---@field captionWidth number
---@field captionHeight number

---@type table<string, CaptionedButtonMetrics>
local buttonMetrics = {}
-- DWrite metrics also move with the UI scale, so the cache is allowed to go stale and be measured
-- again now and then, rather than trusted for the whole session.
local metricsClock = 0
local METRICS_MAX_AGE = 480 -- four buttons a frame, so about two seconds at 60 fps

---@param title string
---@param caption string
---@param maxWidth number
---@return CaptionedButtonMetrics
local function measureCaptionedButton(title, caption, maxWidth)
  metricsClock = metricsClock + 1
  local cached = buttonMetrics[caption]
  if cached ~= nil and cached.width == maxWidth and cached.title == title
      and metricsClock - cached.measuredAt < METRICS_MAX_AGE then
    return cached
  end

  -- A step under the hero sliders above them: the buttons act on the shot, they are not the shot.
  local titleFont, captionFont = 13, 11
  local titleSize = ui.measureDWriteText(title, titleFont)
  local captionSize = ui.measureDWriteText(caption, captionFont)
  -- Both heights are taken after the shrink: keeping the pre-shrink height sized the button for a
  -- taller line than it draws, and pushed a shrunk caption past the bottom of the button.
  if captionSize.x > maxWidth then
    captionFont = math.max(1, math.floor(captionFont * maxWidth / captionSize.x))
    captionSize = ui.measureDWriteText(caption, captionFont)
  end
  if titleSize.x > maxWidth then
    titleFont = math.max(1, math.floor(titleFont * maxWidth / titleSize.x))
    titleSize = ui.measureDWriteText(title, titleFont)
  end

  cached = {
    width = maxWidth,
    title = title,
    id = '##' .. title .. caption,
    measuredAt = metricsClock,
    titleFont = titleFont,
    captionFont = captionFont,
    titleWidth = titleSize.x,
    titleHeight = titleSize.y,
    captionWidth = captionSize.x,
    captionHeight = captionSize.y,
  }
  buttonMetrics[caption] = cached
  return cached
end

---A button with a small grey line under its label.
---@param title string
---@param caption string
---@param size vec2
---@return boolean
local function drawCaptionedButton(title, caption, size)
  local metrics = measureCaptionedButton(title, caption, size.x - 12)
  size.y = metrics.titleHeight + metrics.captionHeight + 16
  local clicked = theme.button('quiet', metrics.id, size)
  local min = ui.itemRectMin()
  captionedButtonPos:set(min.x + (size.x - metrics.titleWidth) / 2, min.y + 7)
  ui.dwriteDrawText(title, metrics.titleFont, captionedButtonPos, theme.C.white)
  captionedButtonPos:set(min.x + (size.x - metrics.captionWidth) / 2, min.y + 7 + metrics.titleHeight)
  ui.dwriteDrawText(caption, metrics.captionFont, captionedButtonPos, CAPTION_COLOR)
  return clicked
end

---Colours shared with the group guides overlay (modules/guides.lua), used for the section frames.
M.COLORS = {
  white = theme.C.white,
  blue = theme.C.blue,
  red = theme.C.red,
  orange = theme.C.amber,
  green = theme.C.green,
  grey = theme.C.dim,
}

---An accordion section: the header collapses the contents, and the guide's colour is drawn as a
---frame around the header and, when open, around the controls.
-- The tree node callback and the section content are module-level functions, so redrawing the
-- window does not allocate one closure per section per frame.
local accordionContent = nil ---@type fun()?
local accordionBottom = 0.0
local accordionRan = false
-- Scratch corners for the section frame; ui.drawRect copies them.
local accordionMin = vec2()
local accordionMax = vec2()

local function runAccordionContent()
  local content = accordionContent
  if content == nil then return end
  content()
  accordionBottom = ui.itemRectMax().y
  accordionRan = true
end

---@param title string
---@param color rgbm
---@param content fun()
---@param defaultOpen boolean?
function M.drawAccordionSection(title, color, content, defaultOpen)
  ui.newLine()
  local width = ui.availableSpaceX()
  -- Window-space, same as ui.itemRectMax(): the older boxed section used itemRectMin/Max, which
  -- are window-space, and drawRect expects the same space.
  local topLeft = ui.getCursor()
  local flags = defaultOpen and ui.TreeNodeFlags.DefaultOpen or ui.TreeNodeFlags.None
  accordionContent = content
  accordionRan = false
  ui.treeNode(accordionId(title), flags, runAccordionContent)
  local bottom = accordionRan and accordionBottom or ui.itemRectMax().y
  accordionContent = nil
  accordionMin:set(topLeft.x - 5, topLeft.y - 4)
  accordionMax:set(topLeft.x + width + 5, bottom + 4)
  ui.drawRect(
    accordionMin,
    accordionMax,
    color,
    3,
    ui.CornerFlags.All,
    1
  )
end

---A collapsed "Fine tuning" group under a tab's everyday controls: the tab leads with what changes
---the shot most, and the rest stays one click away.
---@param id string stable ImGui id
---@param content fun()
function M.drawMore(id, content)
  ui.newLine()
  ui.pushStyleColor(ui.StyleColor.Text, DIM_COLOR)
  local open = ui.beginTreeNode(id, ui.TreeNodeFlags.None)
  ui.popStyleColor()
  if open then
    content()
    ui.endTreeNode()
  end
end

---@param direction integer
function M.cyclePreset(direction)
  Presets.cycle(direction)
end

function M.drawSpeedTab()
  drawSection('Extra at full speed', 'Added on top of the camera values, growing with speed.')
  M.drawSlider('dynamicFovAtSpeed', true)
  M.drawSlider('dynamicPitchAtSpeed', true)
  M.drawSlider('dynamicHeightAtSpeed', true)
end

-- The Main tab's Group header carries the toggle's state, so it reads without opening it.
---@return string state
---@return boolean on
function M.groupState()
  local on = M.get('groupEnabled') == 1
  return on and 'on' or 'off', on
end

---The Main tab's Group expander: the toggle and the knobs that change how the shot looks.
function M.drawGroupEssentials()
  if not M.cameraScriptAvailable then
    ui.textColored('Camera script not installed', theme.C.red)
    return
  end
  M.drawCheckbox('groupEnabled', true)
  if ui.itemHovered() then
    ui.setTooltip('Nearby cars join the shot. Hold right-drag and left-click to toggle.')
  end
  if M.get('groupEnabled') ~= 1 then return end
  M.drawSlider('groupMaxCars', true)
  M.drawSlider('groupSafeFrame', true)
  M.drawSlider('groupFovSoftMax', true)
end

---@return boolean drawn false when there is no group framing to tune
local function drawGroupTabHeader()
  if not M.cameraScriptAvailable then
    ui.textColored('Camera script not installed', theme.C.red)
    return false
  end
  if M.get('groupEnabled') ~= 1 then
    M.drawNote('Group framing is off. These take effect once it is on.')
  end
  return true
end

-- Each zone's fine-shape keys, built once so drawing a zone does not concatenate key names.
---@type table<string, string[]>
local ZONE_SHAPE_KEYS = {}
for _, prefix in ipairs({ 'groupHero' }) do
  ZONE_SHAPE_KEYS[prefix] = { prefix .. 'OffsetX', prefix .. 'OffsetY', prefix .. 'ScaleX', prefix .. 'ScaleY' }
end

---A zone's size slider leads; its offset and scale rows follow as minor rows.
---@param prefix string
---@param sizeKey string
local function drawZone(prefix, sizeKey)
  M.drawSlider(sizeKey, true)
  local keys = ZONE_SHAPE_KEYS[prefix]
  for i = 1, #keys do
    M.drawSlider(keys[i], true, M.MINOR)
  end
end

local function drawHeroZoneSection() drawZone('groupHero', 'groupHeroZone') end

---Framing tab: who counts, then the guides switch beside the zones it draws, outside in.
local function drawFramingMore()
  drawSection('Who counts')
  M.drawSlider('groupOuterRadius', true)
  M.drawSlider('groupInnerRadius', true)
  drawSection('Hero window')
  M.drawCheckbox('groupGuides', false)
  if ui.itemHovered() then
    ui.setTooltip('Draw the hero window, car weights, gizmo, labels and centroid marker over the game view. The green area has its own toggle.')
  end
  ui.sameLine()
  M.drawCheckbox('groupGreenArea', false)
  if ui.itemHovered() then
    ui.setTooltip('Draw only the green bounding box of the kept cars. Works independently of the other group guides.')
  end
  drawHeroZoneSection()
end

function M.drawFramingTab()
  if M.get('groupEnabled') ~= 1 then return end -- off: the toggle above is the whole tab
  if not drawGroupTabHeader() then return end
  M.drawMore('Fine tuning###orbitcam_more_group', drawFramingMore)
end

local function drawSmoothingMore()
  M.drawSlider('groupLookahead', true)
  M.drawSlider('groupHysteresis', true)
end

---Smoothing tab: every time-based group knob, so "make it calmer" has one home.
function M.drawSmoothingTab()
  if not drawGroupTabHeader() then return end
  M.drawSlider('groupAimDamping', true)
  M.drawSlider('groupFovDamping', true)
  M.drawSlider('groupDistanceDamping', true)
  M.drawMore('Fine tuning###orbitcam_more_smoothing', drawSmoothingMore)
end

local presetCaptionPadding = vec2(4, 6)

---The top of the Main tab: the preset, where the camera sits, how it follows and the view buttons.
function M.drawMainTab()
  -- The preset is the headline: which shot the sliders below act on.
  ui.pushStyleVar(ui.StyleVar.FramePadding, presetCaptionPadding)
  Presets.draw()
  ui.popStyleVar()
  if ui.itemHovered() then
    ui.setTooltip('Built-in presets are fixed; clone one to tune it.')
  end

  -- Digits for the live values the sliders draw; the window itself holds the body face.
  ui.pushDWriteFont(theme.DIGITS)
  drawSection('Where the camera sits', 'Grey numbers under each name are the live values, including speed extras and your manual orbit.')
  M.drawSlider('cameraDistance', true, M.HERO)
  M.drawSlider('cameraFov', true, M.HERO)
  M.drawSlider('cameraPitch', true, M.HERO)
  M.drawSlider('cameraTargetHeightOffset', true, M.HERO)

  drawSection('How it follows')
  M.drawSlider('cameraRelaxation', true)
  M.drawCheckbox('cameraLowSpeedStabilization', false)
  M.drawSlider('cameraSlopeFollow', true)
  ui.popDWriteFont()

  ui.newLine()
  local buttonSize = mainButtonSize
  buttonSize:set((ui.availableSpaceX() - 12) / 4, 0)
  if drawCaptionedButton('Straighten', 'behind the car', buttonSize) then
    M.requestRecenter(false)
  end
  ui.sameLine(0, 4)
  if drawCaptionedButton('Straighten', 'keep zoom & angle', buttonSize) then
    M.requestRecenter(true)
  end
  ui.sameLine(0, 4)
  if drawCaptionedButton('Save view', 'to preset', buttonSize) then
    setDistanceAndPitchFromOrbit()
  end
  ui.sameLine(0, 4)
  if drawCaptionedButton('Reset', 'view only', buttonSize) then
    resetViewParams()
  end
  if ui.itemHovered() then
    ui.setTooltip('Right-click a field to reset it to its default. Reset restores the view sliders only; the other tabs keep their tuning.')
  end
end

return M
