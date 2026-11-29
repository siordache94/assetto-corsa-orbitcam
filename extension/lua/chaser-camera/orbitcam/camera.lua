
local cameraLoadStarted = os.preciseClock()
local OrbitCamera = require('modules/orbit-camera')
local Bridges = require('modules/bridges')

---@type ParamsBridgeLayout
local paramsBridge = Bridges.connectParams()

---@type ControlsBridgeLayout
local controlsBridge = Bridges.connectControls()

---@type CameraBridgeLayout
local cameraBridge = Bridges.connectCamera()
OrbitCamera.diagnostics.cameraLoadMs = math.max((os.preciseClock() - cameraLoadStarted) * 1000, 0)

---@type OrbitCamConfig
local cameraConfig = {
  cameraDistance = 5.0,
  cameraFov = 65.0,
  cameraTargetHeightOffset = 0.0,
  cameraPitch = 17.0,
  cameraRelaxation = 6.0,
  cameraLowSpeedStabilization = true,
  cameraSlopeFollow = 1.0,
  dynamicFovAtSpeed = 40.0,
  dynamicPitchAtSpeed = 7.0,
  dynamicHeightAtSpeed = 0.4,
  glanceTransitionDuration = 0.15,
  collisionHandlingMethod = 4,
  disableCollisionWhenRecentered = false,
  keepViewOnCarSwitch = false,
  collisionKeepSubjectSize = true,
  collisionGroundClearance = 0.3,
  collisionMaxFov = 90.0,
  collisionMinDistance = 2.5,
  collisionMaxHitHeight = 4.0,
  collisionIgnoreBeyondDistance = 10.0,
  collisionTestTunnels = true,
  groupEnabled = false,
  groupInnerRadius = 11.0,
  groupOuterRadius = 49.0,
  groupMaxCars = 8,
  groupLookahead = 1.0,
  groupAimDamping = 0.5,
  groupDeadZone = 0.06,
  groupSoftZone = 0.60,
  groupHardMargin = 0.05,
  groupSafeFrame = 0.55,
  groupFovSoftMax = 40.0,
  groupFovDamping = 0.5,
  groupDistanceDamping = 0.5,
  groupHysteresis = 0.03,
  groupHeroZone = 0.41,
  groupDeadOffsetX = 0.0,
  groupDeadOffsetY = 0.0,
  groupDeadScaleX = 2.0,
  groupDeadScaleY = 0.98,
  groupSoftOffsetX = 0.0,
  groupSoftOffsetY = 0.0,
  groupSoftScaleX = 1.0,
  groupSoftScaleY = 1.0,
  groupHardOffsetX = 0.0,
  groupHardOffsetY = 0.0,
  groupHardScaleX = 1.0,
  groupHardScaleY = 1.0,
  groupHeroOffsetX = 0.0,
  groupHeroOffsetY = 0.0,
  groupHeroScaleX = 1.35,
  groupHeroScaleY = 0.80,
}

---@type OrbitCamInput
local cameraInput = {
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

local lastParamsBridgeSeqNum = 0
local paramsBridgeInitialized = false

local lastControlsBridgeSeqNum = 0
local controlsBridgeInitialized = false
local lastYawTotalRad = 0.0
local lastPitchTotalRad = 0.0
local lastZoomTotal = 0.0
local lastZoomDistanceTotal = 0.0
local lastZoomFovTotal = 0.0
local lastZoomDollyTotal = 0.0
local lastRecenterSeqNum = 0
local lastRecenterKeepValuesSeqNum = 0

local function syncCameraParams()
  if not paramsBridge.ready then return end

  local seqNumBefore = paramsBridge.seqNum
  if paramsBridgeInitialized and seqNumBefore == lastParamsBridgeSeqNum then return end

  local cameraDistance = paramsBridge.cameraDistance
  local cameraFov = paramsBridge.cameraFov
  local cameraTargetHeightOffset = paramsBridge.cameraTargetHeightOffset
  local cameraPitch = paramsBridge.cameraPitch
  local cameraRelaxation = paramsBridge.cameraRelaxation
  local cameraLowSpeedStabilization = paramsBridge.cameraLowSpeedStabilization
  local cameraSlopeFollow = paramsBridge.cameraSlopeFollow
  local dynamicFovAtSpeed = paramsBridge.dynamicFovAtSpeed
  local dynamicPitchAtSpeed = paramsBridge.dynamicPitchAtSpeed
  local dynamicHeightAtSpeed = paramsBridge.dynamicHeightAtSpeed
  local glanceTransitionDuration = paramsBridge.glanceTransitionDuration
  local collisionHandlingMethod = paramsBridge.collisionHandlingMethod
  local disableCollisionWhenRecentered =
    paramsBridge.disableCollisionWhenRecentered
  local keepViewOnCarSwitch = paramsBridge.keepViewOnCarSwitch
  local collisionKeepSubjectSize = paramsBridge.collisionKeepSubjectSize
  local collisionGroundClearance = paramsBridge.collisionGroundClearance
  local collisionMaxFov = paramsBridge.collisionMaxFov
  local collisionMinDistance = paramsBridge.collisionMinDistance
  local collisionMaxHitHeight = paramsBridge.collisionMaxHitHeight
  local collisionIgnoreBeyondDistance = paramsBridge.collisionIgnoreBeyondDistance
  local collisionTestTunnels = paramsBridge.collisionTestTunnels
  local groupEnabled = paramsBridge.groupEnabled
  local groupInnerRadius = paramsBridge.groupInnerRadius
  local groupOuterRadius = paramsBridge.groupOuterRadius
  local groupMaxCars = paramsBridge.groupMaxCars
  local groupLookahead = paramsBridge.groupLookahead
  local groupAimDamping = paramsBridge.groupAimDamping
  local groupDeadZone = paramsBridge.groupDeadZone
  local groupSoftZone = paramsBridge.groupSoftZone
  local groupHardMargin = paramsBridge.groupHardMargin
  local groupSafeFrame = paramsBridge.groupSafeFrame
  local groupFovSoftMax = paramsBridge.groupFovSoftMax
  local groupFovDamping = paramsBridge.groupFovDamping
  local groupDistanceDamping = paramsBridge.groupDistanceDamping
  local groupHysteresis = paramsBridge.groupHysteresis
  local groupHeroZone = paramsBridge.groupHeroZone
  local groupDeadOffsetX = paramsBridge.groupDeadOffsetX
  local groupDeadOffsetY = paramsBridge.groupDeadOffsetY
  local groupDeadScaleX = paramsBridge.groupDeadScaleX
  local groupDeadScaleY = paramsBridge.groupDeadScaleY
  local groupSoftOffsetX = paramsBridge.groupSoftOffsetX
  local groupSoftOffsetY = paramsBridge.groupSoftOffsetY
  local groupSoftScaleX = paramsBridge.groupSoftScaleX
  local groupSoftScaleY = paramsBridge.groupSoftScaleY
  local groupHardOffsetX = paramsBridge.groupHardOffsetX
  local groupHardOffsetY = paramsBridge.groupHardOffsetY
  local groupHardScaleX = paramsBridge.groupHardScaleX
  local groupHardScaleY = paramsBridge.groupHardScaleY
  local groupHeroOffsetX = paramsBridge.groupHeroOffsetX
  local groupHeroOffsetY = paramsBridge.groupHeroOffsetY
  local groupHeroScaleX = paramsBridge.groupHeroScaleX
  local groupHeroScaleY = paramsBridge.groupHeroScaleY

  local seqNumAfter = paramsBridge.seqNum
  if seqNumBefore ~= seqNumAfter or not paramsBridge.ready then return end

  cameraConfig.cameraDistance = cameraDistance
  cameraConfig.cameraFov = cameraFov
  cameraConfig.cameraTargetHeightOffset = cameraTargetHeightOffset
  cameraConfig.cameraPitch = cameraPitch
  cameraConfig.cameraRelaxation = cameraRelaxation
  cameraConfig.cameraLowSpeedStabilization = cameraLowSpeedStabilization
  cameraConfig.cameraSlopeFollow = cameraSlopeFollow
  cameraConfig.dynamicFovAtSpeed = dynamicFovAtSpeed
  cameraConfig.dynamicPitchAtSpeed = dynamicPitchAtSpeed
  cameraConfig.dynamicHeightAtSpeed = dynamicHeightAtSpeed
  cameraConfig.glanceTransitionDuration = glanceTransitionDuration
  cameraConfig.collisionHandlingMethod = collisionHandlingMethod
  cameraConfig.disableCollisionWhenRecentered =
    disableCollisionWhenRecentered
  cameraConfig.keepViewOnCarSwitch = keepViewOnCarSwitch
  cameraConfig.collisionKeepSubjectSize = collisionKeepSubjectSize
  cameraConfig.collisionGroundClearance = collisionGroundClearance
  cameraConfig.collisionMaxFov = collisionMaxFov
  cameraConfig.collisionMinDistance = collisionMinDistance
  cameraConfig.collisionMaxHitHeight = collisionMaxHitHeight
  cameraConfig.collisionIgnoreBeyondDistance = collisionIgnoreBeyondDistance
  cameraConfig.collisionTestTunnels = collisionTestTunnels
  cameraConfig.groupEnabled = groupEnabled
  cameraConfig.groupInnerRadius = groupInnerRadius
  cameraConfig.groupOuterRadius = groupOuterRadius
  cameraConfig.groupMaxCars = groupMaxCars
  cameraConfig.groupLookahead = groupLookahead
  cameraConfig.groupAimDamping = groupAimDamping
  cameraConfig.groupDeadZone = groupDeadZone
  cameraConfig.groupSoftZone = groupSoftZone
  cameraConfig.groupHardMargin = groupHardMargin
  cameraConfig.groupSafeFrame = groupSafeFrame
  cameraConfig.groupFovSoftMax = groupFovSoftMax
  cameraConfig.groupFovDamping = groupFovDamping
  cameraConfig.groupDistanceDamping = groupDistanceDamping
  cameraConfig.groupHysteresis = groupHysteresis
  cameraConfig.groupHeroZone = groupHeroZone
  cameraConfig.groupDeadOffsetX = groupDeadOffsetX
  cameraConfig.groupDeadOffsetY = groupDeadOffsetY
  cameraConfig.groupDeadScaleX = groupDeadScaleX
  cameraConfig.groupDeadScaleY = groupDeadScaleY
  cameraConfig.groupSoftOffsetX = groupSoftOffsetX
  cameraConfig.groupSoftOffsetY = groupSoftOffsetY
  cameraConfig.groupSoftScaleX = groupSoftScaleX
  cameraConfig.groupSoftScaleY = groupSoftScaleY
  cameraConfig.groupHardOffsetX = groupHardOffsetX
  cameraConfig.groupHardOffsetY = groupHardOffsetY
  cameraConfig.groupHardScaleX = groupHardScaleX
  cameraConfig.groupHardScaleY = groupHardScaleY
  cameraConfig.groupHeroOffsetX = groupHeroOffsetX
  cameraConfig.groupHeroOffsetY = groupHeroOffsetY
  cameraConfig.groupHeroScaleX = groupHeroScaleX
  cameraConfig.groupHeroScaleY = groupHeroScaleY

  lastParamsBridgeSeqNum = seqNumAfter
  paramsBridgeInitialized = true
end

---@return OrbitCamInput
local function readControlsInput()
  cameraInput.yawStepRad = 0
  cameraInput.pitchStepRad = 0
  cameraInput.zoomStep = 0
  cameraInput.zoomDistanceStep = 0
  cameraInput.zoomFovStep = 0
  cameraInput.zoomDollyStep = 0
  cameraInput.recenterPressed = false
  cameraInput.recenterKeepValuesPressed = false

  local seqNumBefore = controlsBridge.seqNum
  if controlsBridgeInitialized and seqNumBefore == lastControlsBridgeSeqNum then
    return cameraInput
  end

  local yawTotalRad = controlsBridge.yawTotalRad
  local pitchTotalRad = controlsBridge.pitchTotalRad
  local zoomTotal = controlsBridge.zoomTotal
  local zoomDistanceTotal = controlsBridge.zoomDistanceTotal
  local zoomFovTotal = controlsBridge.zoomFovTotal
  local zoomDollyTotal = controlsBridge.zoomDollyTotal
  local recenterSeqNum = controlsBridge.recenterSeqNum
  local recenterKeepValuesSeqNum = controlsBridge.recenterKeepValuesSeqNum
  local glanceLeft = controlsBridge.glanceLeft
  local glanceRight = controlsBridge.glanceRight
  local glanceBack = controlsBridge.glanceBack

  local seqNumAfter = controlsBridge.seqNum
  if seqNumBefore ~= seqNumAfter then
    return cameraInput
  end

  cameraInput.glanceLeft = glanceLeft
  cameraInput.glanceRight = glanceRight
  cameraInput.glanceBack = glanceBack

  if not controlsBridgeInitialized then
    lastControlsBridgeSeqNum = seqNumAfter
    lastYawTotalRad = yawTotalRad
    lastPitchTotalRad = pitchTotalRad
    lastZoomTotal = zoomTotal
    lastZoomDistanceTotal = zoomDistanceTotal
    lastZoomFovTotal = zoomFovTotal
    lastZoomDollyTotal = zoomDollyTotal
    lastRecenterSeqNum = recenterSeqNum
    lastRecenterKeepValuesSeqNum = recenterKeepValuesSeqNum
    controlsBridgeInitialized = true
    return cameraInput
  end

  cameraInput.yawStepRad = yawTotalRad - lastYawTotalRad
  cameraInput.pitchStepRad = pitchTotalRad - lastPitchTotalRad
  cameraInput.zoomStep = zoomTotal - lastZoomTotal
  cameraInput.zoomDistanceStep = zoomDistanceTotal - lastZoomDistanceTotal
  cameraInput.zoomFovStep = zoomFovTotal - lastZoomFovTotal
  cameraInput.zoomDollyStep = zoomDollyTotal - lastZoomDollyTotal
  cameraInput.recenterPressed = recenterSeqNum ~= lastRecenterSeqNum
  cameraInput.recenterKeepValuesPressed = recenterKeepValuesSeqNum
    ~= lastRecenterKeepValuesSeqNum

  lastControlsBridgeSeqNum = seqNumAfter
  lastYawTotalRad = yawTotalRad
  lastPitchTotalRad = pitchTotalRad
  lastZoomTotal = zoomTotal
  lastZoomDistanceTotal = zoomDistanceTotal
  lastZoomFovTotal = zoomFovTotal
  lastZoomDollyTotal = zoomDollyTotal
  lastRecenterSeqNum = recenterSeqNum
  lastRecenterKeepValuesSeqNum = recenterKeepValuesSeqNum

  if math.abs(cameraInput.yawStepRad) > math.pi * 4
      or math.abs(cameraInput.pitchStepRad) > math.pi * 4
      or math.abs(cameraInput.zoomStep) > 10
      or math.abs(cameraInput.zoomDistanceStep) > 100
      or math.abs(cameraInput.zoomFovStep) > 10
      or math.abs(cameraInput.zoomDollyStep) > 10 then
    cameraInput.yawStepRad = 0
    cameraInput.pitchStepRad = 0
    cameraInput.zoomStep = 0
    cameraInput.zoomDistanceStep = 0
    cameraInput.zoomFovStep = 0
    cameraInput.zoomDollyStep = 0
  end

  return cameraInput
end

---@param dt number
---@param cameraIndex integer
function update(dt, cameraIndex)
  syncCameraParams()

  if cameraBridge then
    cameraBridge.cameraIndex = cameraIndex;
  end

  local input = readControlsInput()

  local pose = OrbitCamera.update(
    dt,
    car,
    cameraConfig,
    input
  )

  if pose then
    cameraBridge.carIndex = car ~= nil and car.index or 0
    cameraBridge.posePosition:set(pose.position)
    cameraBridge.poseDirection:set(pose.direction)
    cameraBridge.poseUp:set(pose.up)
    cameraBridge.poseFov = pose.fov
    cameraBridge.poseValid = true

    cameraBridge.currentPitch = pose.currentPitch
    cameraBridge.currentDistance = pose.currentDistance
    cameraBridge.currentFov = pose.currentFov
    cameraBridge.currentHeight = pose.currentHeight
    cameraBridge.orbitPitch = pose.orbitPitch
    cameraBridge.orbitDistance = pose.orbitDistance
    cameraBridge.orbitFov = pose.orbitFov

    cameraBridge.groupActive = pose.groupActive
    cameraBridge.groupN = pose.groupN
    cameraBridge.groupHero = pose.groupHero
    cameraBridge.groupTgt:set(pose.groupTgt)
    cameraBridge.groupFov = pose.groupFov
    cameraBridge.groupDistance = pose.groupDistance
    cameraBridge.groupAabbMinX = pose.groupAabbMinX
    cameraBridge.groupAabbMinY = pose.groupAabbMinY
    cameraBridge.groupAabbMaxX = pose.groupAabbMaxX
    cameraBridge.groupAabbMaxY = pose.groupAabbMaxY
    for i = 0, 63 do
      cameraBridge.groupWeight[i] = pose.groupWeight[i] or 0.0
      cameraBridge.groupState[i] = pose.groupState[i] or 0
      cameraBridge.groupViewEdge[i] = pose.groupViewEdge[i] or 0.0
      cameraBridge.groupJoinReason[i] = pose.groupJoinReason[i] or 0
      cameraBridge.groupDwell[i] = pose.groupDwell[i] or 0.0
    end

    local diagnostics = OrbitCamera.diagnostics
    cameraBridge.diagFrame = diagnostics.frame
    cameraBridge.diagDt = diagnostics.dt
    cameraBridge.diagCarSpeed = diagnostics.carSpeed
    cameraBridge.diagElevation = diagnostics.elevation
    cameraBridge.diagLiftNeeded = diagnostics.liftNeeded
    cameraBridge.diagLiftCamera = diagnostics.liftCamera
    cameraBridge.diagLiftVelocity = diagnostics.liftVelocity
    cameraBridge.diagLiftAtLimit = diagnostics.liftAtLimit
    cameraBridge.diagLiftExit = diagnostics.liftExit
    cameraBridge.diagLiftJumps = diagnostics.liftJumps
    cameraBridge.diagLiftFirstSurface = diagnostics.liftFirstSurface
    cameraBridge.diagWallHit = diagnostics.wallHit
    cameraBridge.diagPullIn = diagnostics.pullIn
    cameraBridge.diagCameraDistance = diagnostics.cameraDistance
    cameraBridge.diagFov = diagnostics.fov
    cameraBridge.diagRays = diagnostics.rays
    cameraBridge.diagReplayHold = diagnostics.replayHold
    cameraBridge.diagCarMove = diagnostics.carMove
    cameraBridge.diagWallState = diagnostics.wallState
    cameraBridge.diagGroupExtraFov = diagnostics.groupExtraFov
    cameraBridge.diagGroupExtraDistance = diagnostics.groupExtraDistance
    cameraBridge.diagGroupScaleDistance = diagnostics.groupScaleDistance
    cameraBridge.diagGroupAimX = diagnostics.groupAimX
    cameraBridge.diagGroupAimY = diagnostics.groupAimY
    cameraBridge.diagGroupShare = diagnostics.groupShare
    cameraBridge.diagGroupHeroOverflow = diagnostics.groupHeroOverflow
    cameraBridge.diagGroupHeroViolation = diagnostics.groupHeroViolation
    cameraBridge.diagGroupKept = diagnostics.groupKept
    cameraBridge.diagGroupWeightSum = diagnostics.groupWeightSum
    cameraBridge.diagGroupStage = diagnostics.groupStage
    cameraBridge.groupBaseTgtX = diagnostics.groupBaseTgtX or 0.0
    cameraBridge.groupBaseTgtY = diagnostics.groupBaseTgtY or 0.0
    cameraBridge.groupBaseTgtZ = diagnostics.groupBaseTgtZ or 0.0
    cameraBridge.diagGroupVelocityX = diagnostics.groupVelocityX or 0.0
    cameraBridge.diagGroupVelocityY = diagnostics.groupVelocityY or 0.0
    cameraBridge.diagGroupVelocityZ = diagnostics.groupVelocityZ or 0.0
    cameraBridge.diagGroupLeadWeight = diagnostics.groupLeadWeight or 0.0
    cameraBridge.diagGroupProjectedSpeed = diagnostics.groupProjectedSpeed or 0.0
    cameraBridge.diagGroupLeadDeadband = diagnostics.groupLeadDeadband or 0.0
    cameraBridge.diagGroupLeadGate = diagnostics.groupLeadGate or 0
    cameraBridge.diagGroupLeadDegrees = diagnostics.groupLeadDegrees or 0.0
    cameraBridge.diagGroupLeadX = diagnostics.groupLeadX or 0.0
    cameraBridge.diagGroupLeadY = diagnostics.groupLeadY or 0.0
    cameraBridge.diagGroupFovTarget = diagnostics.groupFovTarget or 0.0
    cameraBridge.diagGroupFovBeforeScale = diagnostics.groupFovBeforeScale or 0.0
    cameraBridge.diagGroupFovAfterScale = diagnostics.groupFovAfterScale or 0.0
    cameraBridge.diagHeroScaleRef = diagnostics.heroScaleRef or 0.0
    cameraBridge.diagHeroScaleActual = diagnostics.heroScaleActual or 0.0
    cameraBridge.groupAabbMinXOwner = diagnostics.aabbMinXOwner or -1
    cameraBridge.groupAabbMinYOwner = diagnostics.aabbMinYOwner or -1
    cameraBridge.groupAabbMaxXOwner = diagnostics.aabbMaxXOwner or -1
    cameraBridge.groupAabbMaxYOwner = diagnostics.aabbMaxYOwner or -1
    cameraBridge.diagHeroSwitchFrom = diagnostics.heroSwitchFrom or -1
    cameraBridge.diagHeroSwitchTo = diagnostics.heroSwitchTo or -1
    cameraBridge.diagHeroSwitchPhase = diagnostics.heroSwitchPhase or 0
    cameraBridge.diagHeroSwitchGlide = diagnostics.heroSwitchGlide or 0.0
    cameraBridge.diagCameraLoadMs = diagnostics.cameraLoadMs or 0.0
    cameraBridge.diagFramingFallback = diagnostics.framingFallback == true
    cameraBridge.diagOrbitYaw = diagnostics.orbitYaw or 0.0
    ac.Camera.position = pose.position
    ac.Camera.direction = pose.direction
    ac.Camera.up = pose.up
    ac.Camera.fov = pose.fov
  end
end

-- Car changes are handled in OrbitCamera.update, which honours "Keep view when switching cars".
