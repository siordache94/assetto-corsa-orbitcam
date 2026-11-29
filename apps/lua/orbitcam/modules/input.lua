local Compat = require('modules/compat')

-- The extension half may be missing (manual install) or mid-update, and the app must still open.
local bridgesOk, Bridges = pcall(require, '../../../extension/lua/chaser-camera/orbitcam/modules/bridges')
if not bridgesOk then Bridges = nil end

---@type OrbitCamSettingsModule
local Settings

---@class OrbitCamInputModule
local M = {}

local supportsMouse = Compat.atLeast(0, 3)

local ORBIT_YAW_SPEED_RAD = math.rad(100)
local ORBIT_PITCH_SPEED_RAD = math.rad(50)
local MOUSE_ORBIT_SENSITIVITY_RAD = math.rad(0.12)
local MOUSE_ZOOM_WHEEL_STEP = 0.75
local MOUSE_FOV_WHEEL_STEP = 0.08
local MOUSE_DOLLY_WHEEL_STEP = 0.1
local WHEEL_ACTION_FOV = 1
local WHEEL_ACTION_DOLLY = 2
local WHEEL_MODIFIER_KEYS = {
  [1] = ui.KeyIndex.Control,
  [2] = ui.KeyIndex.Menu,
  [3] = ui.KeyIndex.Shift,
}

local orbitLeftButton = ac.ControlButton('orbitcam.orbit_left', { keyboard = { key = ac.KeyIndex.NumPad4 }, hold = false })
local orbitRightButton = ac.ControlButton('orbitcam.orbit_right', { keyboard = { key = ac.KeyIndex.NumPad6 }, hold = false })
local orbitDownButton = ac.ControlButton('orbitcam.orbit_down', { keyboard = { key = ac.KeyIndex.NumPad2 }, hold = false })
local orbitUpButton = ac.ControlButton('orbitcam.orbit_up', { keyboard = { key = ac.KeyIndex.NumPad8 }, hold = false })
local zoomOutButton = ac.ControlButton('orbitcam.zoom_out', { keyboard = { key = ac.KeyIndex.NumPad3 }, hold = false })
local zoomInButton = ac.ControlButton('orbitcam.zoom_in', { keyboard = { key = ac.KeyIndex.NumPad9 }, hold = false })
local recenterButton = ac.ControlButton('orbitcam.recenter', { keyboard = { key = ac.KeyIndex.NumPad5 }, hold = false })
local recenterKeepValuesButton = ac.ControlButton('orbitcam.recenter_keep_values', { keyboard = { key = ac.KeyIndex.NumPad5, ctrl = true }, hold = false })

local previousPresetButton = ac.ControlButton('orbitcam.previous_preset', { hold = false })
local nextPresetButton = ac.ControlButton('orbitcam.next_preset', { hold = false })

local glanceLeftButton = ac.ControlButton('GLANCELEFT')
local glanceRightButton = ac.ControlButton('GLANCERIGHT')
local glanceBackButton = ac.ControlButton('GLANCEBACK')

local zoomModifierButton = ac.ControlButton('orbitcam.zoom_modifier_gamepad', { hold = false })

---@type integer
local commonControlFlags = ui.ControlButtonControlFlags.AlterRealConfig
  + ui.ControlButtonControlFlags.NoHoldSwitch

---@type integer
local gamepadControlFlags = commonControlFlags
  + ui.ControlButtonControlFlags.SingleEntry
  + ui.ControlButtonControlFlags.Gamepad

---@class ControlsBridgeLayout
---@field seqNum integer
---@field yawTotalRad number
---@field pitchTotalRad number
---@field zoomTotal number
---@field zoomDistanceTotal number
---@field zoomFovTotal number
---@field zoomDollyTotal number
---@field recenterSeqNum integer
---@field recenterKeepValuesSeqNum integer
---@field glanceLeft boolean
---@field glanceRight boolean
---@field glanceBack boolean

---@type ControlsBridgeLayout?
local controlsBridge = Bridges and Bridges.connectControls()

local yawTotalRad = controlsBridge and controlsBridge.yawTotalRad or 0.0 ---@type number
local pitchTotalRad = controlsBridge and controlsBridge.pitchTotalRad or 0.0 ---@type number
local zoomTotal = controlsBridge and controlsBridge.zoomTotal or 0.0 ---@type number
local zoomDistanceTotal = controlsBridge and controlsBridge.zoomDistanceTotal or 0.0 ---@type number
local zoomFovTotal = controlsBridge and controlsBridge.zoomFovTotal or 0.0 ---@type number
local zoomDollyTotal = controlsBridge and controlsBridge.zoomDollyTotal or 0.0 ---@type number

---@type boolean
local rightDragWasDown = false
---@type boolean
local leftMouseWasDown = false
---@type boolean
local rightDragStartedFree = false

---Per-frame input state shared with the camera script.
---@class OrbitCamInput
---@field yawStepRad number
---@field pitchStepRad number
---@field zoomStep number
---@field zoomDistanceStep number
---@field zoomFovStep number
---@field zoomDollyStep number
---@field recenterPressed boolean
---@field recenterKeepValuesPressed boolean
---@field glanceLeft boolean
---@field glanceRight boolean
---@field glanceBack boolean

---@param settings OrbitCamSettingsModule
function M.setSettings(settings)
  -- Injected by the app entry point before any update or draw call.
  Settings = settings
end

local fullWidthSize = vec2()

-- Built once: the controls tab shows one of these four strings every frame.
local CONTROLS_SUMMARY = {
  off = 'off',
  mouse = 'Right-drag orbit · wheel zoom',
  gamepad = 'gamepad',
  mouseAndGamepad = 'Right-drag orbit · wheel zoom · gamepad',
}

-- Segmented control rows in the Controls tab; hoisted so drawing does not build tables per frame.
local ORBIT_LABELS = { 'Off', 'Right stick' }
local ZOOM_LABELS = { 'None', 'Left stick', 'Right stick', 'Right + turn' }
local MOUSE_ORBIT_LABELS = { 'Off', 'Right-drag' }
local MOUSE_WHEEL_LABELS = { 'Only while dragging', 'Always' }

-- Tree node titles carrying the current scheme name, one per variant.
local GAMEPAD_TITLES = {
  [0] = 'Gamepad: off###gamepad',
  [1] = 'Gamepad: orbit###gamepad',
}
local GAMEPAD_TITLES_ZOOM = 'Gamepad: orbit + zoom###gamepad'

-- The wheel scheme keys are built from an index; keep the four ids around instead of concatenating.
local WHEEL_KEY_IDS = {
  [1] = { key = 'wheelModifier1Key', action = 'wheelModifier1Action' },
  [2] = { key = 'wheelModifier2Key', action = 'wheelModifier2Action' },
}

local gamepadIndex = 0

local function reloadGamepadIndex()
  gamepadIndex = ac.INIConfig.controlsConfig():get('X360', 'JOYPAD_INDEX', 0)
end

reloadGamepadIndex()
ac.onControlSettingsChanged(reloadGamepadIndex)

-- CSP's axis ids are a fixed enum and the axis call is either there or not, so resolve both once
-- instead of re-checking them per read.
local AXES = ac.GamepadAxis
local STICK_AXES = {
  [0] = { AXES and AXES.LeftThumbX or 2, AXES and AXES.LeftThumbY or 3 },
  [1] = { AXES and AXES.RightThumbX or 4, AXES and AXES.RightThumbY or 5 },
}
local hasGamepadAxes = type(ac.getGamepadAxisValue) == 'function'

---@param axisIndex integer
---@return number
local function readGamepadAxis(axisIndex)
  if not hasGamepadAxes then return 0 end
  return ac.getGamepadAxisValue(gamepadIndex, axisIndex) or 0
end

---@param stickIndex integer # 0 — Left, 1 — Right
---@return number x, number y
local function readGamepadStick(stickIndex)
  local axes = STICK_AXES[stickIndex]
  return readGamepadAxis(axes[1]), readGamepadAxis(axes[2])
end

-- Every value below is read by `Settings.get`, a storage read plus a clamp. They only move through
-- the settings module's param writes, which bump its parameter version, so the cache is refreshed on
-- any write: a slider change lands on the next frame.
local CACHED_SETTING_KEYS = {
  'orbitSens', 'zoomSens', 'orbitStickDeadzone', 'zoomStickDeadzone',
  'gamepadControlScheme', 'mouseControlScheme', 'disableGlance',
  'wheelAction',
  'wheelModifier1Key', 'wheelModifier1Action', 'wheelModifier2Key', 'wheelModifier2Action',
}
---@type table<string, number>
local cachedSettings = {}
local settingsVersion = -1

local function refreshSettingsCache()
  settingsVersion = Settings.getParamsVersion()
  for i = 1, #CACHED_SETTING_KEYS do
    local key = CACHED_SETTING_KEYS[i]
    cachedSettings[key] = Settings.get(key)
  end
end

---@param stickIndex integer # 0 — Left, 1 — Right
---@return number
local function readZoomAxis(stickIndex)
  if Settings == nil then return 0 end

  local deadzone = cachedSettings.zoomStickDeadzone

  local yRaw = readGamepadAxis(STICK_AXES[stickIndex][2])
  if math.abs(yRaw) <= deadzone then return 0 end

  return -yRaw
end

---@return number yawInput, number pitchInput
local function readGamepadOrbit()
  if Settings == nil then return 0, 0 end

  if cachedSettings.gamepadControlScheme == 0 then return 0, 0 end

  local deadzone = cachedSettings.orbitStickDeadzone

  local xRaw, yRaw = readGamepadStick(1)
  if xRaw*xRaw + yRaw*yRaw <= deadzone*deadzone then return 0, 0 end

  return -xRaw, -yRaw
end

---@return number yawInput, number pitchInput
local function readButtonOrbit()
  local yaw = 0
  local pitch = 0

  if orbitLeftButton:down() then yaw = yaw + 1 end
  if orbitRightButton:down() then yaw = yaw - 1 end
  if orbitUpButton:down() then pitch = pitch + 1 end
  if orbitDownButton:down() then pitch = pitch - 1 end

  return yaw, pitch
end

---@return number
local function readButtonZoom()
  local zoom = 0
  if zoomOutButton:down() then zoom = zoom + 1 end
  if zoomInButton:down() then zoom = zoom - 1 end
  return zoom
end

---@param a number
---@param b number
---@return number
local function maxAbs(a, b)
  return math.abs(a) > math.abs(b) and a or b
end

---@return integer
local function readWheelAction()
  if Settings == nil then return 0 end
  for i = 1, 2 do
    local ids = WHEEL_KEY_IDS[i]
    local key = WHEEL_MODIFIER_KEYS[cachedSettings[ids.key]]
    if key ~= nil and ac.isKeyDown(key) then
      return cachedSettings[ids.action]
    end
  end
  return cachedSettings.wheelAction
end

-- Wheel up makes the car bigger (closer or narrower); for the dolly zoom it moves closer and wider.
---@param wheelDelta number
local function applyMouseWheel(wheelDelta)
  if wheelDelta == 0 then return end
  wheelDelta = wheelDelta * cachedSettings.zoomSens

  local cameraInput = M.cameraInput
  local action = readWheelAction()
  if action == WHEEL_ACTION_FOV then
    cameraInput.zoomFovStep = -wheelDelta * MOUSE_FOV_WHEEL_STEP
  elseif action == WHEEL_ACTION_DOLLY then
    cameraInput.zoomDollyStep = -wheelDelta * MOUSE_DOLLY_WHEEL_STEP
  else
    cameraInput.zoomDistanceStep = -wheelDelta * MOUSE_ZOOM_WHEEL_STEP
  end
end

---@param dt number
function M.update(dt)
  if Settings == nil then return end

  if settingsVersion ~= Settings.getParamsVersion() then
    refreshSettingsCache()
  end

  local previousPresetPressed = previousPresetButton:pressed()
  local nextPresetPressed = nextPresetButton:pressed()
  if previousPresetPressed ~= nextPresetPressed then
    Settings.cyclePreset(nextPresetPressed and 1 or -1)
  end

  local cameraInput = M.cameraInput
  local gamepadYawInput, gamepadPitchInput = readGamepadOrbit()
  local buttonYawInput, buttonPitchInput = readButtonOrbit()
  local buttonZoomInput = readButtonZoom()

  local orbitSens = cachedSettings.orbitSens
  local zoomSens = cachedSettings.zoomSens

  local gamepadControlScheme = cachedSettings.gamepadControlScheme
  local gamepadZoomInput = 0.0

  if zoomModifierButton:down() then
    if gamepadControlScheme == 2 then
      gamepadZoomInput = readZoomAxis(0)
    elseif gamepadControlScheme == 3 then
      gamepadYawInput = 0
      gamepadPitchInput = 0
      gamepadZoomInput = readZoomAxis(1)
    elseif gamepadControlScheme == 4 then
      gamepadPitchInput = 0
      gamepadZoomInput = readZoomAxis(1)
    end
  end

  local yawInput = maxAbs(gamepadYawInput, math.clamp(buttonYawInput, -1, 1)) * orbitSens
  local pitchInput = maxAbs(gamepadPitchInput, math.clamp(buttonPitchInput, -1, 1)) * orbitSens
  local zoomInput = maxAbs(gamepadZoomInput, math.clamp(buttonZoomInput, -1, 1)) * zoomSens

  cameraInput.yawStepRad = yawInput * ORBIT_YAW_SPEED_RAD * dt
  cameraInput.pitchStepRad = pitchInput * ORBIT_PITCH_SPEED_RAD * dt
  cameraInput.zoomStep = zoomInput * dt
  cameraInput.zoomDistanceStep = 0
  cameraInput.zoomFovStep = 0
  cameraInput.zoomDollyStep = 0

  local mouseControlScheme = supportsMouse and cachedSettings.mouseControlScheme or 0
  local leftMouseDown = mouseControlScheme ~= 0 and ui.mouseDown(ui.MouseButton.Left)
  local leftMouseClicked = leftMouseDown and not leftMouseWasDown
  leftMouseWasDown = leftMouseDown
  local rightMouseDown = mouseControlScheme ~= 0 and ui.mouseDown(ui.MouseButton.Right)
  if rightMouseDown and not rightDragWasDown then
    -- Latch whether this press started over the world, not over an app window.
    rightDragStartedFree = not ui.mouseBusy()
  end
  rightDragWasDown = rightMouseDown
  local rightDragOrbit = rightMouseDown and rightDragStartedFree
  if rightDragOrbit and leftMouseClicked then
    Settings.set('groupEnabled', Settings.get('groupEnabled') == 1 and 0 or 1)
  end
  if rightDragOrbit then
    local mouseDelta = ac.accessMouseDelta('camera', true, false) ---@type vec2

    cameraInput.yawStepRad = cameraInput.yawStepRad
      - mouseDelta.x * MOUSE_ORBIT_SENSITIVITY_RAD * orbitSens
    cameraInput.pitchStepRad = cameraInput.pitchStepRad
      + mouseDelta.y * MOUSE_ORBIT_SENSITIVITY_RAD * orbitSens
  end
  if rightDragOrbit or (mouseControlScheme == 2 and not ui.mouseBusy()) then
    applyMouseWheel(ui.mouseWheel())
  end

  cameraInput.recenterPressed = recenterButton:pressed()
  cameraInput.recenterKeepValuesPressed = recenterKeepValuesButton:pressed()
  local glanceEnabled = cachedSettings.disableGlance == 0
  cameraInput.glanceLeft = glanceEnabled and glanceLeftButton:down()
  cameraInput.glanceRight = glanceEnabled and glanceRightButton:down()
  cameraInput.glanceBack = glanceEnabled and glanceBackButton:down()

  yawTotalRad = yawTotalRad + cameraInput.yawStepRad
  pitchTotalRad = pitchTotalRad + cameraInput.pitchStepRad
  zoomTotal = zoomTotal + cameraInput.zoomStep
  zoomDistanceTotal = zoomDistanceTotal + cameraInput.zoomDistanceStep
  zoomFovTotal = zoomFovTotal + cameraInput.zoomFovStep
  zoomDollyTotal = zoomDollyTotal + cameraInput.zoomDollyStep
end

function M.writeToBridge()
  if controlsBridge == nil then return end

  local cameraInput = M.cameraInput

  controlsBridge.yawTotalRad = yawTotalRad
  controlsBridge.pitchTotalRad = pitchTotalRad
  controlsBridge.zoomTotal = zoomTotal
  controlsBridge.zoomDistanceTotal = zoomDistanceTotal
  controlsBridge.zoomFovTotal = zoomFovTotal
  controlsBridge.zoomDollyTotal = zoomDollyTotal

  if cameraInput.recenterPressed then
    controlsBridge.recenterSeqNum = (controlsBridge.recenterSeqNum + 1) % Compat.UINT32_WRAP
  end
  if cameraInput.recenterKeepValuesPressed then
    controlsBridge.recenterKeepValuesSeqNum = (controlsBridge.recenterKeepValuesSeqNum + 1) % Compat.UINT32_WRAP
  end

  controlsBridge.glanceLeft = cameraInput.glanceLeft
  controlsBridge.glanceRight = cameraInput.glanceRight
  controlsBridge.glanceBack = cameraInput.glanceBack

  controlsBridge.seqNum = (controlsBridge.seqNum + 1) % Compat.UINT32_WRAP
end

---@return OrbitCamInput
local function newCameraInput()
  return {
    yawStepRad = 0.0,
    pitchStepRad = 0.0,
    zoomStep = 0.0,
    zoomDistanceStep = 0.0,
    zoomFovStep = 0.0,
    zoomDollyStep = 0.0,
    recenterPressed = false,
    recenterKeepValuesPressed = false,
    glanceLeft = false,
    glanceRight = false,
    glanceBack = false,
  }
end

local INPUT_DEFAULTS = newCameraInput()
M.cameraInput = newCameraInput()

function M.reset()
  local cameraInput = M.cameraInput
  for key, value in pairs(INPUT_DEFAULTS) do
    cameraInput[key] = value
  end
end

---@param label string
---@param description string
---@param button ac.ControlButton
---@param flags ui.ControlButtonControlFlags?
local function drawBinding(label, description, button, flags)
  ui.text(label)
  ui.sameLine(Settings.LABEL_COL)
  fullWidthSize:set(ui.availableSpaceX(), 0)
  button:control(fullWidthSize, flags or commonControlFlags)
  if ui.itemHovered() then ui.setTooltip(description) end
end

local function drawZoomModifierBinding()
  drawBinding('Zoom button', 'Hold while using the stick to zoom.', zoomModifierButton, gamepadControlFlags)
end

local function drawGamepad()
  local scheme = Settings.get('gamepadControlScheme')

  Settings.drawRowLabel('Orbit')
  local orbitPicked = Settings.drawSegmented(ORBIT_LABELS, scheme == 0 and 1 or 2)
  if orbitPicked ~= nil then
    Settings.set('gamepadControlScheme', orbitPicked == 1 and 0 or 1)
    -- Re-read: the rows below depend on it, so without this the rest of the frame draws the
    -- previous scheme and still lets you click the rows it was supposed to hide.
    scheme = Settings.get('gamepadControlScheme')
  end
  if scheme == 0 then return end

  Settings.drawRowLabel('Zoom with')
  local zoomPicked = Settings.drawSegmented(ZOOM_LABELS, scheme)
  if zoomPicked ~= nil then
    Settings.set('gamepadControlScheme', zoomPicked)
    scheme = Settings.get('gamepadControlScheme')
  end
  if ui.itemHovered() then
    ui.setTooltip('Hold the zoom button, then use the stick up/down. "Right + turn" also turns the camera.')
  end
  if scheme >= 2 then drawZoomModifierBinding() end

  Settings.drawSlider('orbitStickDeadzone', true)
  if scheme >= 2 then Settings.drawSlider('zoomStickDeadzone', true) end
end

local function drawWheel()
  Settings.drawScheme('wheelAction', false)
  for i = 1, 2 do
    local ids = WHEEL_KEY_IDS[i]
    Settings.drawScheme(ids.key, false)
    if Settings.get(ids.key) ~= 0 then
      Settings.drawScheme(ids.action, false)
    end
  end
end

local function drawMouseOptions()
  Settings.drawRowLabel('Orbit')
  local scheme = Settings.get('mouseControlScheme')
  local orbitPicked = Settings.drawSegmented(MOUSE_ORBIT_LABELS, scheme == 0 and 1 or 2)
  if orbitPicked ~= nil then
    Settings.set('mouseControlScheme', orbitPicked == 1 and 0 or 1)
    scheme = Settings.get('mouseControlScheme')
  end
  if scheme == 0 then return end

  Settings.drawRowLabel('Wheel zooms')
  local wheelPicked = Settings.drawSegmented(MOUSE_WHEEL_LABELS, scheme)
  if wheelPicked ~= nil then
    Settings.set('mouseControlScheme', wheelPicked)
    scheme = Settings.get('mouseControlScheme')
  end
end

local function drawKeys()
  drawBinding('Orbit left', 'Keyboard, gamepad or wheel buttons.', orbitLeftButton)
  drawBinding('Orbit right', 'Keyboard, gamepad or wheel buttons.', orbitRightButton)
  drawBinding('Tilt down', 'Keyboard, gamepad or wheel buttons.', orbitDownButton)
  drawBinding('Tilt up', 'Keyboard, gamepad or wheel buttons.', orbitUpButton)
  drawBinding('Zoom out', 'Keyboard, gamepad or wheel buttons.', zoomOutButton)
  drawBinding('Zoom in', 'Keyboard, gamepad or wheel buttons.', zoomInButton)
  drawBinding('Straighten', 'Back behind the car, with the slider values.', recenterButton)
  drawBinding('Straighten, keep view', 'Back behind the car, keeping the current distance, lens and angle.', recenterKeepValuesButton)
  drawBinding('Previous preset', 'Select the previous preset, wrapping from the first to the last. Unsaved changes are replaced.', previousPresetButton)
  drawBinding('Next preset', 'Select the next preset, wrapping from the last to the first. Unsaved changes are replaced.', nextPresetButton)
end

---@return string
function M.controlsSummary()
  -- Constant combinations; assembled once instead of concatenating two strings per redraw.
  local mouse = supportsMouse and Settings.get('mouseControlScheme') ~= 0
  local gamepad = Settings.get('gamepadControlScheme') ~= 0
  if mouse and gamepad then return CONTROLS_SUMMARY.mouseAndGamepad end
  if mouse then return CONTROLS_SUMMARY.mouse end
  if gamepad then return CONTROLS_SUMMARY.gamepad end
  return CONTROLS_SUMMARY.off
end

function M.drawControlsTab()
  if Settings == nil then return end

  ui.textColored(M.controlsSummary(), rgbm.colors.gray)
  if supportsMouse then
    Settings.drawSection('Mouse')
    drawMouseOptions()
    if Settings.get('mouseControlScheme') ~= 0 then drawWheel() end
  end

  Settings.drawSection('Speed')
  Settings.drawSlider('orbitSens', true)
  Settings.drawSlider('zoomSens', true)

  ui.newLine()
  local gamepad = Settings.get('gamepadControlScheme')
  ui.treeNode(gamepad >= 2 and GAMEPAD_TITLES_ZOOM or GAMEPAD_TITLES[gamepad] or GAMEPAD_TITLES[0], ui.TreeNodeFlags.None, drawGamepad)
  ui.treeNode('Keys and buttons###keys', ui.TreeNodeFlags.None, drawKeys)

  Settings.drawSection('Looking around')
  Settings.drawCheckbox('disableGlance', false)
  if Settings.get('disableGlance') == 0 then
    Settings.drawSlider('glanceTransitionDuration', true)
  end
  Settings.drawCheckbox('keepViewOnCarSwitch', false)
  if ui.itemHovered() then
    ui.setTooltip('Off: each car starts from your default view. On: the same angle and zoom carry over.')
  end
end

return M
