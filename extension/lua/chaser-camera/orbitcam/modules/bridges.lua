-- The three shared-memory layouts the app half and the extension half both connect to. Field name,
-- type and order are the wire format, so both halves require this file instead of keeping copies.

---@class OrbitCamBridgesModule
local M = {}

---@return table
function M.connectParams()
  return ac.connect({
    ac.StructItem.key('orbitcam.params_bridge'),
    seqNum = ac.StructItem.uint32(),
    ready = ac.StructItem.boolean(),
    cameraDistance = ac.StructItem.double(),
    cameraFov = ac.StructItem.double(),
    cameraTargetHeightOffset = ac.StructItem.double(),
    cameraPitch = ac.StructItem.double(),
    cameraRelaxation = ac.StructItem.double(),
    cameraLowSpeedStabilization = ac.StructItem.boolean(),
    cameraSlopeFollow = ac.StructItem.double(),
    dynamicFovAtSpeed = ac.StructItem.double(),
    dynamicPitchAtSpeed = ac.StructItem.double(),
    dynamicHeightAtSpeed = ac.StructItem.double(),
    glanceTransitionDuration = ac.StructItem.double(),
    collisionHandlingMethod = ac.StructItem.uint32(),
    disableCollisionWhenRecentered = ac.StructItem.boolean(),
    keepViewOnCarSwitch = ac.StructItem.boolean(),
    collisionKeepSubjectSize = ac.StructItem.boolean(),
    collisionGroundClearance = ac.StructItem.double(),
    collisionMaxFov = ac.StructItem.double(),
    collisionMinDistance = ac.StructItem.double(),
    collisionMaxHitHeight = ac.StructItem.double(),
    collisionIgnoreBeyondDistance = ac.StructItem.double(),
    collisionTestTunnels = ac.StructItem.boolean(),
    groupEnabled = ac.StructItem.boolean(),
    groupInnerRadius = ac.StructItem.double(),
    groupOuterRadius = ac.StructItem.double(),
    groupMaxCars = ac.StructItem.uint32(),
    groupLookahead = ac.StructItem.double(),
    groupAimDamping = ac.StructItem.double(),
    groupDeadZone = ac.StructItem.double(),
    groupSoftZone = ac.StructItem.double(),
    groupHardMargin = ac.StructItem.double(),
    groupSafeFrame = ac.StructItem.double(),
    groupFovSoftMax = ac.StructItem.double(),
    groupFovDamping = ac.StructItem.double(),
    groupDistanceDamping = ac.StructItem.double(),
    groupHysteresis = ac.StructItem.double(),
    groupHeroZone = ac.StructItem.double(),
    groupDeadOffsetX = ac.StructItem.double(),
    groupDeadOffsetY = ac.StructItem.double(),
    groupDeadScaleX = ac.StructItem.double(),
    groupDeadScaleY = ac.StructItem.double(),
    groupSoftOffsetX = ac.StructItem.double(),
    groupSoftOffsetY = ac.StructItem.double(),
    groupSoftScaleX = ac.StructItem.double(),
    groupSoftScaleY = ac.StructItem.double(),
    groupHardOffsetX = ac.StructItem.double(),
    groupHardOffsetY = ac.StructItem.double(),
    groupHardScaleX = ac.StructItem.double(),
    groupHardScaleY = ac.StructItem.double(),
    groupHeroOffsetX = ac.StructItem.double(),
    groupHeroOffsetY = ac.StructItem.double(),
    groupHeroScaleX = ac.StructItem.double(),
    groupHeroScaleY = ac.StructItem.double(),
  }, false, ac.SharedNamespace.Shared)
end

---@return table
function M.connectControls()
  return ac.connect({
    ac.StructItem.key('orbitcam.controls_bridge'),
    seqNum = ac.StructItem.uint32(),

    yawTotalRad = ac.StructItem.double(),
    pitchTotalRad = ac.StructItem.double(),
    zoomTotal = ac.StructItem.double(),
    zoomDistanceTotal = ac.StructItem.double(),
    zoomFovTotal = ac.StructItem.double(),
    zoomDollyTotal = ac.StructItem.double(),

    recenterSeqNum = ac.StructItem.uint32(),
    recenterKeepValuesSeqNum = ac.StructItem.uint32(),

    glanceLeft = ac.StructItem.boolean(),
    glanceRight = ac.StructItem.boolean(),
    glanceBack = ac.StructItem.boolean(),
  }, false, ac.SharedNamespace.Shared)
end

---@return table
function M.connectCamera()
  return ac.connect({
    ac.StructItem.key('orbitcam.camera_bridge'),
    cameraIndex = ac.StructItem.uint32(),
    -- The pose the extension actually applied, so the OBS feed can mirror it instead of running the
    -- camera core a second time, and the car it is driving.
    carIndex = ac.StructItem.uint32(),
    poseValid = ac.StructItem.boolean(),
    posePosition = ac.StructItem.vec3(),
    poseDirection = ac.StructItem.vec3(),
    poseUp = ac.StructItem.vec3(),
    poseFov = ac.StructItem.double(),
    currentPitch = ac.StructItem.double(),
    currentDistance = ac.StructItem.double(),
    currentFov = ac.StructItem.double(),
    currentHeight = ac.StructItem.double(),
    orbitPitch = ac.StructItem.double(),
    orbitDistance = ac.StructItem.double(),
    orbitFov = ac.StructItem.double(),
    groupActive = ac.StructItem.boolean(),
    groupN = ac.StructItem.uint32(),
    groupHero = ac.StructItem.uint32(),
    groupTgt = ac.StructItem.vec3(),
    groupFov = ac.StructItem.double(),
    groupDistance = ac.StructItem.double(),
    groupAabbMinX = ac.StructItem.double(),
    groupAabbMinY = ac.StructItem.double(),
    groupAabbMaxX = ac.StructItem.double(),
    groupAabbMaxY = ac.StructItem.double(),
    groupWeight = ac.StructItem.array(ac.StructItem.float(), 64),
    groupState = ac.StructItem.array(ac.StructItem.uint32(), 64),
    groupViewEdge = ac.StructItem.array(ac.StructItem.float(), 64),
    diagFrame = ac.StructItem.uint32(),
    diagDt = ac.StructItem.double(),
    diagCarSpeed = ac.StructItem.double(),
    diagElevation = ac.StructItem.double(),
    diagLiftNeeded = ac.StructItem.double(),
    diagLiftCamera = ac.StructItem.double(),
    diagLiftVelocity = ac.StructItem.double(),
    diagLiftAtLimit = ac.StructItem.boolean(),
    diagLiftExit = ac.StructItem.int32(),
    diagLiftJumps = ac.StructItem.int32(),
    diagLiftFirstSurface = ac.StructItem.int32(),
    diagWallHit = ac.StructItem.boolean(),
    diagPullIn = ac.StructItem.double(),
    diagCameraDistance = ac.StructItem.double(),
    diagFov = ac.StructItem.double(),
    diagRays = ac.StructItem.int32(),
    diagReplayHold = ac.StructItem.boolean(),
    diagCarMove = ac.StructItem.double(),
    diagWallState = ac.StructItem.int32(),
    diagGroupExtraFov = ac.StructItem.double(),
    diagGroupExtraDistance = ac.StructItem.double(),
    diagGroupScaleDistance = ac.StructItem.double(),
    diagGroupAimX = ac.StructItem.double(),
    diagGroupAimY = ac.StructItem.double(),
    diagGroupShare = ac.StructItem.double(),
    diagGroupHeroOverflow = ac.StructItem.double(),
    diagGroupHeroViolation = ac.StructItem.double(),
    diagGroupKept = ac.StructItem.uint32(),
    diagGroupWeightSum = ac.StructItem.double(),
    diagGroupStage = ac.StructItem.uint32(),
    -- World-space centroid in metres before the screen-angle lead.
    groupBaseTgtX = ac.StructItem.double(),
    groupBaseTgtY = ac.StructItem.double(),
    groupBaseTgtZ = ac.StructItem.double(),
    -- Weighted group velocity in metres per second.
    diagGroupVelocityX = ac.StructItem.double(),
    diagGroupVelocityY = ac.StructItem.double(),
    diagGroupVelocityZ = ac.StructItem.double(),
    diagGroupLeadWeight = ac.StructItem.double(),
    diagGroupProjectedSpeed = ac.StructItem.double(),
    diagGroupLeadDeadband = ac.StructItem.double(),
    -- 0 pass, 1 no visible box, 2 target behind, 3 non-positive dt, 4 solo,
    -- 5 no context weight, 6 replay hold, 7 below deadband.
    diagGroupLeadGate = ac.StructItem.uint32(),
    diagGroupLeadDegrees = ac.StructItem.double(),
    -- Applied lead in camera tangent-plane units.
    diagGroupLeadX = ac.StructItem.double(),
    diagGroupLeadY = ac.StructItem.double(),
    -- Lens angles in degrees, before and after protected-scale correction.
    diagGroupFovTarget = ac.StructItem.double(),
    diagGroupFovBeforeScale = ac.StructItem.double(),
    diagGroupFovAfterScale = ac.StructItem.double(),
    -- Projected hero-box height in NDC.
    diagHeroScaleRef = ac.StructItem.double(),
    diagHeroScaleActual = ac.StructItem.double(),
    -- Car owning each rendered AABB endpoint; -1 means none.
    groupAabbMinXOwner = ac.StructItem.int32(),
    groupAabbMinYOwner = ac.StructItem.int32(),
    groupAabbMaxXOwner = ac.StructItem.int32(),
    groupAabbMaxYOwner = ac.StructItem.int32(),
    -- Hero car indices use -1 for none. Phase: 0 none, 1 gliding, 2 completed.
    diagHeroSwitchFrom = ac.StructItem.int32(),
    diagHeroSwitchTo = ac.StructItem.int32(),
    diagHeroSwitchPhase = ac.StructItem.uint32(),
    diagHeroSwitchGlide = ac.StructItem.double(),
    diagCameraLoadMs = ac.StructItem.double(),
    diagFramingFallback = ac.StructItem.boolean(),
    -- The user's orbit yaw in degrees, before rendered smoothing.
    diagOrbitYaw = ac.StructItem.double(),
    -- Per car: 0 not kept, 1 hero, 2 joined from the rendered group view.
    groupJoinReason = ac.StructItem.array(ac.StructItem.uint32(), 64),
    -- Per car: seconds continuously eligible to join.
    groupDwell = ac.StructItem.array(ac.StructItem.float(), 64),
  }, false, ac.SharedNamespace.Shared)
end

return M
