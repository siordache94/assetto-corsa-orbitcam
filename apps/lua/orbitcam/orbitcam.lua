local appLoadStarted = os.preciseClock()
local Settings = require('modules/settings')
local theme = require('modules/theme')
local Input = require('modules/input')
local ObsIntegration = require('modules/obs-integration')
local Guides = require('modules/guides')
local Diagnostics = require('modules/diagnostics')

Input.setSettings(Settings)
Guides.setSettings(Settings)
Diagnostics.setSettings(Settings)

-- The extension half may be missing (manual install) or mid-update, and the app must still open.
local bridgesOk, Bridges = pcall(require, '../../../extension/lua/chaser-camera/orbitcam/modules/bridges')
if not bridgesOk then Bridges = nil end

local VERSION_TEXT = 'Ver: 2.4.0'
local cameraActive = false
-- The extension writes diagFrame every frame it runs, so a frozen counter means the user picked a
-- different chase script and the bridge only still *looks* like it drives this camera.
local lastDiagFrame = -1
local diagFrameTime = 0.0
local DIAG_STALE_SECONDS = 0.5
local playerWasInPit = false
local wasTracking = false
local trackedCar = -1

---@class CameraBridgeLayout
---@field cameraIndex integer
---@field carIndex integer
---@field poseValid boolean
---@field posePosition vec3
---@field poseDirection vec3
---@field poseUp vec3
---@field poseFov number
---@field currentPitch number
---@field currentDistance number
---@field currentFov number
---@field currentHeight number
---@field orbitPitch number
---@field orbitDistance number
---@field orbitFov number
---@field groupActive boolean
---@field groupN integer
---@field groupHero integer
---@field groupTgt vec3
---@field groupFov number
---@field groupDistance number
---@field groupAabbMinX number
---@field groupAabbMinY number
---@field groupAabbMaxX number
---@field groupAabbMaxY number
---@field groupWeight number[]
---@field groupState integer[]
---@field groupViewEdge number[]
---@field diagFrame integer
---@field diagDt number
---@field diagCarSpeed number
---@field diagElevation number
---@field diagLiftNeeded number
---@field diagLiftCamera number
---@field diagLiftVelocity number
---@field diagLiftAtLimit boolean
---@field diagLiftExit integer
---@field diagLiftJumps integer
---@field diagLiftFirstSurface integer
---@field diagWallHit boolean
---@field diagPullIn number
---@field diagCameraDistance number
---@field diagFov number
---@field diagRays integer
---@field diagReplayHold boolean
---@field diagCarMove number
---@field diagWallState integer
---@field diagGroupExtraFov number
---@field diagGroupExtraDistance number
---@field diagGroupScaleDistance number
---@field diagGroupAimX number
---@field diagGroupAimY number
---@field diagGroupShare number
---@field diagGroupHeroOverflow number
---@field diagGroupHeroViolation number
---@field diagGroupKept integer
---@field diagGroupWeightSum number
---@field diagGroupStage integer
---@field groupBaseTgtX number
---@field groupBaseTgtY number
---@field groupBaseTgtZ number
---@field diagGroupVelocityX number
---@field diagGroupVelocityY number
---@field diagGroupVelocityZ number
---@field diagGroupLeadWeight number
---@field diagGroupProjectedSpeed number
---@field diagGroupLeadDeadband number
---@field diagGroupLeadGate integer
---@field diagGroupLeadDegrees number
---@field diagGroupLeadX number
---@field diagGroupLeadY number
---@field diagGroupFovTarget number
---@field diagGroupFovBeforeScale number
---@field diagGroupFovAfterScale number
---@field diagHeroScaleRef number
---@field diagHeroScaleActual number
---@field groupAabbMinXOwner integer
---@field groupAabbMinYOwner integer
---@field groupAabbMaxXOwner integer
---@field groupAabbMaxYOwner integer
---@field diagHeroSwitchFrom integer
---@field diagHeroSwitchTo integer
---@field diagHeroSwitchPhase integer
---@field diagHeroSwitchGlide number
---@field diagCameraLoadMs number
---@field diagFramingFallback boolean

---@type CameraBridgeLayout?
local cameraBridge = Bridges and Bridges.connectCamera()

---@param keepValues boolean
local function requestRecenter(keepValues)
    if keepValues then
      Input.cameraInput.recenterKeepValuesPressed = true
    else
      Input.cameraInput.recenterPressed = true
    end
end

---@param sim ac.StateSim
local function updateAutomaticRecenter(sim)
  if sim.isReplayActive then
    playerWasInPit = false
    return
  end

  local playerCar = ac.getCar(0)
  if playerCar == nil then
    return
  end

  local playerInPit = playerCar.isInPit
  if playerInPit and not playerWasInPit then
    requestRecenter(true)
  end
  playerWasInPit = playerInPit
end

ac.onSessionStart(function(_, restarted)
  if not restarted then return end

  requestRecenter(true)
  Guides.resetTrack()
  Diagnostics.reset()
end)

local function settingsUpdate()
  local recenterRequested, keepValues = Settings.consumeRecenterRequest()
  if recenterRequested then requestRecenter(keepValues) end
  Settings.update()
end

---@param frame integer
---@param now number
---@param paused boolean
---@return boolean
local function cameraStillRunning(frame, now, paused)
  if frame ~= lastDiagFrame then
    -- The extension restarts diagFrame at zero when its script reloads.
    if lastDiagFrame >= 0 and frame < lastDiagFrame then
      Diagnostics.onCameraReloaded(cameraBridge and cameraBridge.diagCameraLoadMs)
    end
    lastDiagFrame = frame
    diagFrameTime = now
    return true
  end
  -- Paused or in replay the extension stops too, and that is not the user picking another camera.
  if paused then return cameraActive end
  -- A couple of frames of grace covers a hitch, where update stops but the camera is still selected.
  return now - diagFrameTime < DIAG_STALE_SECONDS
end

---@param dt number
function script.update(dt)
  -- Without the extension half there is no bridge, camera or input to drive.
  if cameraBridge == nil then return end

  local cameraIndex = cameraBridge.cameraIndex

  local sim = ac.getSim()

  cameraActive = sim.cameraMode == ac.CameraMode.Drivable and
                 (cameraIndex == 1 and sim.driveableCameraMode == ac.DrivableCamera.Chase or
                  cameraIndex == 2 and sim.driveableCameraMode == ac.DrivableCamera.Chase2) and
                 cameraStillRunning(cameraBridge.diagFrame, sim.gameTime, sim.isPaused)
  local shouldUpdate = cameraActive or
                        ObsIntegration.enabled

  Settings.setLiveCameraValues(
    cameraActive,
    cameraBridge.currentDistance,
    cameraBridge.currentFov,
    cameraBridge.currentPitch,
    cameraBridge.currentHeight,
    cameraBridge.orbitDistance,
    cameraBridge.orbitPitch,
    cameraBridge.orbitFov
  )

  local tracking = cameraActive and Diagnostics.isEnabled()
  local focused = sim.focusedCar
  local carChanged = focused ~= trackedCar
  trackedCar = focused
  if tracking then
    -- Starting or restarting recording clears stale rows. Changing the focused car only resets
    -- guide membership: the diagnostics ring and its clock must continue across the switch.
    if not wasTracking then
      Guides.resetTrack()
      Diagnostics.reset()
    elseif carChanged then
      Guides.resetTrack()
    end
    Diagnostics.sample(cameraBridge)
    Guides.track(cameraBridge)
  elseif wasTracking then
    -- Just left the diagnostics view; clearing it every frame while it is off is wasted work.
    Guides.resetTrack()
  end
  wasTracking = tracking

  if shouldUpdate then
    if cameraActive then
      Input.update(dt)
    end
    -- OBS reads Settings.cameraConfig, so the sliders must publish even when another chase camera is
    -- selected; only the input is owned by this camera.
    settingsUpdate()

    updateAutomaticRecenter(sim)

    ObsIntegration.update(dt, Settings.cameraConfig, Input.cameraInput, cameraActive, cameraBridge)

    Input.writeToBridge()
    Input.reset()
  end
end

-- Eight tabs fit at this width at 100 % UI scale; narrower, the tab bar shrinks the labels.
local MIN_WINDOW_WIDTH = 480
local MIN_WINDOW_HEIGHT = 300

-- Constant arguments hoisted out of the per-frame path; each vec2 is otherwise fresh garbage.
local WINDOW_MIN_SIZE = vec2(MIN_WINDOW_WIDTH, MIN_WINDOW_HEIGHT)
local WINDOW_MAX_SIZE = vec2(1e6, 1e6)
-- The selected tab survives a restart; tabs shrink rather than scroll when the window is narrow.
local TAB_BAR_FLAGS = bit.bor(ui.TabBarFlags.SaveSelected, ui.TabBarFlags.FittingPolicyResizeDown)

local function drawStatusBar()
  ui.newLine()
  if not Settings.cameraScriptAvailable then
    ui.textColored('Camera script not installed', theme.C.red)
  end
  if cameraActive then
    ui.textColored('Cam: active', theme.C.green)
  end
  if ObsIntegration.enabled then
    if cameraActive then ui.sameLine() end
    ui.textColored('Obs: active', theme.C.green)
  end
end

-- Tab contents. Static callbacks (rather than closures built per frame) keep the redraw free of
-- allocations. Feature state is part of the selector label and uses the green/dim text colour.
-- Tab names are plain and neutral; each feature's on/off state is the first control in its tab.
local GROUP_TAB_LABEL = 'Group###orbitcam_group'
local OBSTACLES_TAB_LABEL = 'Obstacles###orbitcam_obstacles'
local STREAMING_TAB_LABEL = 'Streaming###orbitcam_streaming'

local function drawMainTab()
  Settings.drawMainTab()
  drawStatusBar()
end

local function drawSpeedTab()
  Settings.drawSpeedTab()
end

local function drawGroupTab()
  Settings.drawGroupEssentials()
  Settings.drawFramingTab()
end

local function drawStreamingTab()
  ObsIntegration.drawObsIntegrationTab()
end

local function drawObstaclesTab()
  if Settings.collisionsSupported() then
    Settings.drawObstaclesEssentials()
    Settings.drawObstaclesTab()
  else
    Settings.drawNote('Obstacles need a newer Custom Shaders Patch.')
  end
end

local function drawDiagnosticsTab()
  -- Digits for the live lines the diagnostics tab draws.
  ui.pushDWriteFont(theme.DIGITS)
  ui.textColored(VERSION_TEXT, theme.C.dim)
  Diagnostics.drawTab()
  ui.popDWriteFont()
end

local function drawTabs()
  ui.tabItem('Main', drawMainTab)
  ui.tabItem('At speed', drawSpeedTab)
  ui.tabItem(GROUP_TAB_LABEL, drawGroupTab)
  ui.tabItem('Smoothing', Settings.drawSmoothingTab)
  ui.tabItem(OBSTACLES_TAB_LABEL, drawObstaclesTab)
  ui.tabItem(STREAMING_TAB_LABEL, drawStreamingTab)
  ui.tabItem('Controls', Input.drawControlsTab)
  ui.tabItem('Diagnostics', drawDiagnosticsTab)
end

---@param _dt number
function script.windowMain(_dt)
  ac.setWindowSizeConstraints('main', WINDOW_MIN_SIZE, WINDOW_MAX_SIZE)
  theme.pushWindow()
  ui.pushDWriteFont(theme.BODY) -- drawn words: the captioned buttons and the guides overlay
  ui.tabBar('orbitcam_tabs', TAB_BAR_FLAGS, drawTabs)
  if cameraBridge ~= nil then Guides.draw(cameraBridge, cameraActive) end
  ui.popDWriteFont()
  theme.popWindow()
end

Diagnostics.onAppLoaded(appLoadStarted)
