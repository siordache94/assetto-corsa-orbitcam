-- CSP's OBS helpers and the chaser-camera module live outside this app tree, so the app's LuaLS
-- pass cannot resolve their type declarations.
---@diagnostic disable: undefined-doc-name, undefined-field

---@class ObsIntegrationModule
---@field enabled boolean
local M = {}

local CAMERA_CORE_MODULE = '../../../extension/lua/chaser-camera/orbitcam/modules/orbit-camera'

M.enabled = false

local obs = nil ---@type CSPObsModule?
local obsSource = nil ---@type CSPObsSource?
local obsShot = nil ---@type ac.GeometryShot?
local obsSceneRoot = nil ---@type ac.SceneReference?
local OrbitCamera = nil ---@type OrbitCamModule?

local latestPosition = vec3()
local latestDirection = vec3(0, 0, 1)
local latestUp = vec3(0, 1, 0)
local latestFov = 65.0
local poseReady = false

---@class (exact) ObsShaderTextures
---@field txHDR? ac.GeometryShot

---@alias ObsShaderParams { textures: ObsShaderTextures, shader: string }

---@type ObsShaderParams
local shaderParams = {
  textures = { txHDR = nil },
  shader = [[float4 main(PS_IN pin){
    float4 r = txHDR.Sample(samLinear, pin.Tex);
    return float4(r.rgb, 1);
  }]]
}

local function disposeSource()
  if obsSource == nil then return end
  obsSource:dispose()
  obsSource = nil
end

local function disposeShot()
  if obsShot == nil then return end
  obsShot:dispose()
  obsShot = nil
  shaderParams.textures.txHDR = nil
end

---@param size vec2
local function resizeShot(size)
  disposeShot()

  if obsSceneRoot == nil then
    obsSceneRoot = ac.findNodes('sceneRoot:yes')
  end

  obsShot = ac.GeometryShot(
    obsSceneRoot,
    size,
    1,
    false,
    render.AntialiasingMode.YEBIS,
    render.TextureFormat.R16G16B16A16.Float,
    0
  )
  obsShot:setClippingPlanes(0.1, 5e3)
  obsShot:setBestSceneShotQuality()
  obsShot:setShadersType(render.ShadersType.Main)
  shaderParams.textures.txHDR = obsShot
end

---@param canvas ui.ExtraCanvas
local function drawSource(canvas)
  if not poseReady or obsShot == nil then return end

  obsShot:update(latestPosition, latestDirection, latestUp, latestFov)
  ---@diagnostic disable-next-line: param-type-mismatch
  canvas:updateWithShader(shaderParams)
end

---@param value boolean
local function setEnabled(value)
  if value == M.enabled then return end

  M.enabled = value
  poseReady = false

  if M.enabled then
    -- The camera half can be absent or mid-update; a missing module must not raise in the click
    -- handler, so stay off and log which half failed and why.
    local obsOk, obsModule = pcall(require, 'shared/utils/obs')
    local coreOk, coreModule = pcall(require, CAMERA_CORE_MODULE)
    if not (obsOk and coreOk) then
      local reason = 'shared/utils/obs: ' .. tostring(obsModule)
      if obsOk then reason = 'camera core: ' .. tostring(coreModule) end
      ac.log('[OrbitCam] OBS output unavailable (' .. reason .. ')')
      -- `require` caches a failed load for the session, so a folder renamed while the app was open
      -- would stay dead after it is put back. Drop the entry and let the next click try again.
      if not coreOk and package ~= nil and package.loaded ~= nil then
        package.loaded[CAMERA_CORE_MODULE] = nil
      end
      M.enabled = false
      return
    end
    obs = obs or obsModule
    OrbitCamera = OrbitCamera or coreModule
    OrbitCamera.reset()

    obsSource = obs.register(
      'Custom',
      'OrbitCam',
      obs.Flags.HDR + obs.Flags.ApplyCMAA + obs.Flags.UserSize,
      resizeShot,
      drawSource
    )
    return
  end

  disposeSource()
  disposeShot()
end

---@param dt number
---@param cameraConfig OrbitCamConfig
---@param input OrbitCamInput
---@param cameraActive boolean # true when the extension is driving the view this frame
---@param bridge CameraBridgeLayout?
function M.update(dt, cameraConfig, input, cameraActive, bridge)
  if not M.enabled then return end

  -- While OrbitCam is the chase camera the extension has already moved a camera this frame: mirror
  -- its pose instead of running the core a second time, which is also what kept the two out of sync.
  if cameraActive and bridge ~= nil and bridge.poseValid then
    latestPosition:set(bridge.posePosition)
    latestDirection:set(bridge.poseDirection)
    latestUp:set(bridge.poseUp)
    latestFov = bridge.poseFov
    poseReady = true
    return
  end

  -- Otherwise there is no published pose, so run the core ourselves; drive the same car the camera
  -- would have been on rather than assuming car 0.
  local targetCar = ac.getCar(bridge ~= nil and bridge.carIndex or 0)
  if targetCar == nil then return end

  if OrbitCamera == nil then return end
  local pose = OrbitCamera.update(dt, targetCar, cameraConfig, input)
  if pose == nil then return end

  latestPosition:set(pose.position)
  latestDirection:set(pose.direction)
  latestUp:set(pose.up)
  latestFov = pose.fov
  poseReady = true
end

function M.drawObsIntegrationTab()
  if ui.checkbox('Send camera to OBS', M.enabled) then
    setEnabled(not M.enabled)
  end

  if ui.itemHovered() then
    ui.setTooltip('Mirrors the chase camera pose instead of running the camera logic a second time.')
  end
end

ac.onRelease(function()
  disposeSource()
  disposeShot()
end)

return M
