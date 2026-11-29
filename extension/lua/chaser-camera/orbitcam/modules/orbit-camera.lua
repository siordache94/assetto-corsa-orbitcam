
---@class OrbitCamConfig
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
---@field collisionHandlingMethod number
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
---@field groupLookahead number @Screen-angle lead in degrees.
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

---@class OrbitCamInput
---@field yawStepRad number
---@field pitchStepRad number
---@field zoomStep number
---@field zoomDistanceStep number
---@field zoomFovStep number @Log of the tan(fov/2) scale.
---@field zoomDollyStep number @Log of the distance scale; FOV follows so the subject keeps its size.
---@field recenterPressed boolean
---@field recenterKeepValuesPressed boolean
---@field glanceLeft boolean
---@field glanceRight boolean
---@field glanceBack boolean

---@class OrbitCamPose
---@field position vec3
---@field direction vec3
---@field up vec3
---@field fov number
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
---@field groupBaseTgt vec3
---@field groupFov number
---@field groupDistance number
---@field groupAabbMinX number
---@field groupAabbMinY number
---@field groupAabbMaxX number
---@field groupAabbMaxY number
---@field groupAabbMinXOwner integer
---@field groupAabbMinYOwner integer
---@field groupAabbMaxXOwner integer
---@field groupAabbMaxYOwner integer
---@field groupWeight number[]
---@field groupState integer[]
---@field groupViewEdge number[]
---@field groupJoinReason integer[]
---@field groupDwell number[]

---@class OrbitCamModule
local M = {}

-- Per-frame collision numbers, sent to the app's Diagnostics tab.
M.diagnostics = {
  frame = 0,
  dt = 0.0,
  carSpeed = 0.0,
  elevation = 0.0,
  liftNeeded = 0.0,
  liftCamera = 0.0,
  liftVelocity = 0.0,
  liftAtLimit = false,
  -- 0 not run, 1 clear, 2 wall, 3 surface changed, 4 at the rise limit, 5 out of jumps, 6 stalled.
  liftExit = 0,
  liftJumps = 0,
  -- First contact: 1 ground, -1 ceiling, 0 wall, 2 unreadable, 9 no contact.
  liftFirstSurface = 9,
  wallHit = false,
  -- 0 no wall, 1 expected ahead only, 2 waiting out a thin one, 3 inside a hard wall,
  -- 4 uncorroborated visual obstruction (soft response).
  wallState = 0,
  pullIn = 1.0,
  cameraDistance = 0.0,
  fov = 0.0,
  rays = 0,
  replayHold = false,
  carMove = 0.0,
  groupExtraFov = 0.0,
  groupExtraDistance = 0.0,
  groupScaleDistance = 0.0,
  groupAimX = 0.0,
  groupAimY = 0.0,
  groupShare = 0.0,
  groupHeroOverflow = 0.0,
  groupHeroViolation = 0.0,
  groupKept = 0,
  groupWeightSum = 0.0,
  groupStage = 0,
  orbitYaw = 0.0,
  groupBaseTgtX = 0.0,
  groupBaseTgtY = 0.0,
  groupBaseTgtZ = 0.0,
  groupVelocityX = 0.0,
  groupVelocityY = 0.0,
  groupVelocityZ = 0.0,
  groupLeadWeight = 0.0,
  groupProjectedSpeed = 0.0,
  groupLeadDeadband = 0.0,
  groupLeadGate = 1,
  groupLeadDegrees = 0.0,
  groupLeadX = 0.0,
  groupLeadY = 0.0,
  groupFovTarget = 0.0,
  groupFovBeforeScale = 0.0,
  groupFovAfterScale = 0.0,
  heroScaleRef = 0.0,
  heroScaleActual = 0.0,
  aabbMinXOwner = -1,
  aabbMinYOwner = -1,
  aabbMaxXOwner = -1,
  aabbMaxYOwner = -1,
  heroSwitchFrom = -1,
  heroSwitchTo = -1,
  heroSwitchPhase = 0,
  heroSwitchGlide = 0.0,
  cameraLoadMs = 0.0,
  framingFallback = false,
}
local diagnostics = M.diagnostics
local GROUP_HAND = 1 -- calibrated from ac.getCameraSide()

local cspMajor, cspMinor = (ac.getPatchVersion() or ''):match('^(%d+)%.(%d+)')
local supportsCollisions = (tonumber(cspMajor) or 0) > 0 or (tonumber(cspMinor) or 0) >= 3

local car = nil ---@type ac.StateCar?
local currentCarIndex = -1

---@class (exact) OrbitCamRuntimeConfig
---@field cameraDistance number
---@field cameraFov number
---@field cameraTargetHeightOffset number
---@field cameraPitchRad number
---@field cameraRelaxation number
---@field cameraLowSpeedStabilization boolean
---@field cameraSlopeFollow number
---@field dynamicFovAtSpeed number
---@field dynamicPitchAtSpeedRad number
---@field dynamicHeightAtSpeed number
---@field glanceTransitionDuration number
---@field collisionHandlingMethod number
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
---@field groupLookahead number @Screen-angle lead in degrees.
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

---@type OrbitCamRuntimeConfig
local runtimeConfig = {
  cameraDistance = 5.0,
  cameraFov = 65.0,
  cameraTargetHeightOffset = 0.0,
  cameraPitchRad = math.rad(17.0),
  cameraRelaxation = 6.0,
  cameraLowSpeedStabilization = true,
  cameraSlopeFollow = 1.0,
  dynamicFovAtSpeed = 40.0,
  dynamicPitchAtSpeedRad = math.rad(7.0),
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

local lastCameraPitchDeg = 17.0
local lastDynamicPitchAtSpeedDeg = 7.0

---@type OrbitCamPose
local outputPose = {
  position = vec3(),
  direction = vec3(0, 0, 1),
  up = vec3(0, 1, 0),
  fov = 65.0,
  currentPitch = 17.0,
  currentDistance = 5.0,
  currentFov = 65.0,
  currentHeight = 0.0,
  orbitPitch = 17.0,
  orbitDistance = 5.0,
  orbitFov = 65.0,
  groupActive = false,
  groupN = 0,
  groupHero = 0,
  groupTgt = vec3(),
  groupBaseTgt = vec3(),
  groupFov = 65.0,
  groupDistance = 5.0,
  groupAabbMinX = 0.0,
  groupAabbMinY = 0.0,
  groupAabbMaxX = 0.0,
  groupAabbMaxY = 0.0,
  groupAabbMinXOwner = -1,
  groupAabbMinYOwner = -1,
  groupAabbMaxXOwner = -1,
  groupAabbMaxYOwner = -1,
  groupWeight = {},
  groupState = {},
  groupViewEdge = {},
  groupJoinReason = {},
  groupDwell = {},
}

local WORLD_UP = vec3(0, 1, 0)
local INPUT_ANGLE_EPSILON_RAD = 0.0001
local KMH_TO_MS = 1 / 3.6
local MPH_TO_MS = 0.44704
local T = {
  EPSILON = 1e-30,
  DYNAMIC_FOV_SPEED_KMH = 130.0, -- full-strength speed for km/h users
  DYNAMIC_FOV_SPEED_MPH = 80.0, -- and for mph users
  DYNAMIC_PITCH_LOWER_SPEED = 1.0,
  DYNAMIC_PITCH_UPPER_SPEED = 10.0,
  DYNAMIC_PITCH_MANUAL_DELAY = 1.0,
  DYNAMIC_PITCH_LOW_SPEED_DELAY = 1.5,
  DYNAMIC_PITCH_RISE_RATE = 0.30,
  DYNAMIC_PITCH_FALL_RATE = 0.50,
  RELAXATION_BLEND_END_SPEED = 140*10.0/36.0,
  REPLAY_SCRUB_TOLERANCE = 0.05,
  -- Fraction of the safe frame the group must fall below before a widened lens is released.
  FOV_RELEASE = 0.96,
  -- Fastest the grouped lens may narrow, in degrees per second.
  FOV_FALL_RATE = 40.0,
  -- Fastest the group distance may come in, in metres per second.
  DISTANCE_FALL_RATE = 2.0,
  -- Fastest it may move out, in metres per second.
  DISTANCE_RISE_RATE = 4.0,
  -- Protected-scale corrections use the same bounded travel budget as context distance.
  SCALE_DISTANCE_FALL_RATE = 2.0,
  SCALE_DISTANCE_RISE_RATE = 4.0,
  -- Fastest the grouped/protected-scale lens may move in either direction, in degrees per second.
  FOV_RISE_RATE = 40.0,
  -- Fastest the group aim may swing, in tangent units per second (angle, not NDC).
  AIM_MAX_RATE = 1.2,
  -- Seconds a car is held out of the group after it leaves the pit area. A car coming out of the
  -- pits can become visible on the track between one frame and the next; holding it a moment
  -- keeps that from snapping into the framing.
  PIT_EXIT_HOLD = 1.0,
  -- Membership ramps independently of aim responsiveness, so a fast aim cannot make cars vanish.
  MEMBERSHIP_TAU = 0.2,
  -- Joins ease in slower than leaves, so a newcomer cannot swing the aim or yank the box.
  MEMBERSHIP_JOIN_TAU = 0.6,
  BOX_JOIN_TAU = 0.3,
  BOX_LEAVE_TAU = 0.15,
  -- At the car cap a newcomer displaces a Kept member only by this score margin.
  KEEP_MARGIN = 0.15,
  -- A Hero switch glides from the old hero's orbit point (carried along with the old car) to the
  -- matching point on the new one. Any orbit or zoom input hands control back within GRAB_TIME.
  -- Glide time grows with the distance between the two orbit points: 0.5 * sqrt(metres), between
  -- HERO_SWITCH_MIN_TIME and HERO_SWITCH_TIME (reached at 25 m).
  HERO_SWITCH_TIME = 2.5,
  HERO_SWITCH_MIN_TIME = 0.5,
  HERO_SWITCH_TIME_PER_SQRT_M = 0.5,
  HERO_SWITCH_GRAB_TIME = 0.3,
  -- A car joins only inside the user's own orbit view (NDC edge, 1 is the frame edge) after
  -- staying there JOIN_DWELL seconds; a Kept member leaves only beyond LEAVE_EDGE of the rendered shot.
  JOIN_EDGE = 0.95,
  JOIN_DWELL = 0.3,
  LEAVE_EDGE = 1.15,
  MANUAL_YAW_LOCK_THRESHOLD_RAD = math.rad(10),
  -- A locked camera only swaps hemispheres on a real step in the car's position. A stationary car
  -- still jitters by a fraction of a millimetre, and a replay frame step can land on the same spot;
  -- without this deadband the dot test below flips the view 180 degrees on that noise.
  HEMISPHERE_MIN_SPEED = 0.6, -- metres per second
  GLANCE_MOVEMENT_HEADING_FULL_SPEED = 8.0,
  GLANCE_MOVEMENT_HEADING_START_SPEED = 2.0,
  SPEED_SMOOTHING = 8.0,
  -- Fastest the smoothed car speed may change, in m/s per second: a step in the reported speed
  -- slews the camera instead of teleporting it.
  SPEED_SLEW = 300.0,
}

local CAMERA_DISTANCE_MIN = 3.0
local CAMERA_DISTANCE_MAX = 75.0

local CAMERA_PITCH_MIN_RAD = math.rad(-85)
local CAMERA_PITCH_MAX_RAD = math.rad(85)

-- Subject size on screen goes as 1 / (distance * tan(fov / 2)), so FOV is kept as tan(fov / 2).
local MANUAL_TAN_HALF_FOV_MIN = math.tan(math.rad(10) / 2)
local MANUAL_TAN_HALF_FOV_MAX = math.tan(math.rad(120) / 2)
-- Collision tuning (one table: the file is near Lua's 200-local limit).
local COLLISION = {}

local RELAXATION_SAFE_MIN = 0.5
local RELAXATION_BLEND_START_SPEED = 70*10.0/36.0

COLLISION.ASSUMED_NEAR_CLIP_DISTANCE = 0.0
COLLISION.NEAR_CLIP_HALF_WIDTH = 0.2
COLLISION.NEAR_CLIP_HALF_HEIGHT = 0.1
-- Pull-in by walls: a critically damped spring towards the pulled-in distance, the same in both
-- directions, with its speed (m/s) and acceleration (m/s^2) capped so it eases into a wall.
-- A brief, shallow clip at the start of a wall is the price.
COLLISION.PULL_FREQUENCY = 8.0
COLLISION.PULL_MAX_SPEED = 10.0
COLLISION.PULL_MAX_ACCELERATION = 40.0
-- Far cameras get proportionally higher caps (this fraction of the distance per second), or a big
-- pull-in at 50 m would take seconds to recover.
COLLISION.PULL_MAX_SPEED_PER_METRE = 0.5
COLLISION.PULL_MAJOR_FREQUENCY = 30.0
COLLISION.PULL_MAJOR_MAX_SPEED = 200.0
COLLISION.PULL_MAJOR_MAX_ACCELERATION = 450.0
COLLISION.PULL_MAJOR_MIN_GAP = 5.0
COLLISION.PULL_MAJOR_RATIO = 0.25
-- Visual-only obstructions cannot be identified as trees by CSP. Until physics or the opposite
-- corner corroborates them, give them a gentle response; persistent hits harden as a safety net.
COLLISION.PULL_SOFT_FREQUENCY = 4.0
COLLISION.PULL_SOFT_MAX_SPEED = 3.0
COLLISION.PULL_SOFT_MAX_ACCELERATION = 12.0
COLLISION.SOFT_HARDEN_TIME = 1.0
COLLISION.FOV_DAMPING = 0.2
-- Each wall hit is checked against what was expected: the look-ahead cast the frame before, or
-- the pull-in already in place. Within WALL_MATCH (m, or that fraction of the distance) of it:
-- inside a wall, fixed at once when the gap is small (WALL_SNAP, the same), otherwise by a spring
-- this many times quicker. Much nearer than expected: a surprise, probably a post or a tree going
-- past, waited out for up to WALL_WAIT seconds before it counts.
COLLISION.PULL_FAST_FACTOR = 8.0
COLLISION.WALL_WAIT = 0.15
COLLISION.WALL_MATCH_MIN = 2.0
COLLISION.WALL_MATCH_FRACTION = 0.1
COLLISION.WALL_SNAP_MIN = 0.5
COLLISION.WALL_SNAP_FRACTION = 0.03
-- Hard cap on collision rays per frame. The lift spends what is left after the wall pass's share
-- and carries an unfinished search over to the next frame.
COLLISION.RAY_BUDGET = 15
COLLISION.WALL_RAY_RESERVE = 6
-- A hit within this distance of the previous frame's hit reuses its surface reading.
COLLISION.SURFACE_CACHE_DISTANCE = 1.0
-- Car and requested camera position both within this distance of last frame: reuse its answer.
COLLISION.STATIC_DISTANCE = 0.02
COLLISION.HANDLING_DISABLED = 0
COLLISION.HANDLING_PHYSICS_SHAPES = 1
COLLISION.HANDLING_VISUALS = 2
COLLISION.HANDLING_SMART_PHYSICS_SHAPES = 3
COLLISION.HANDLING_SMART_VISUALS = 4

-- Smart handling: ground (or a tunnel ceiling) between the car and the camera makes the camera
-- orbit over (or under) it instead of pulling in. Surfaces steeper than 30 degrees are walls.
COLLISION.GROUND_MIN_NORMAL_Y = math.cos(math.rad(30))
COLLISION.NORMAL_PROBE_BACK = 0.3
COLLISION.NORMAL_PROBE_SPREAD = 0.1
-- Visuals modes first try the physics shape at the hit: a ray aimed at it from this far (m) off the
-- line, on the open side, so even a line skimming the ground gets a solid hit. Its reading counts
-- only if it lands within the match distance (m) of the visual hit (trees have no physics shape).
COLLISION.NORMAL_PHYSICS_LIFT = 0.2
COLLISION.NORMAL_PHYSICS_MATCH = 0.25
-- The target rise starts from last frame's, lowered a little (that is how the shot returns to the
-- user's framing), and jumps straight over each contact point until the view is clear.
COLLISION.LIFT_MAX_JUMPS = 8
-- A rise or pull-in that is no longer needed is held this long (s) before it lets go, so grazing
-- posts, fences and crests don't flick the camera in and out.
COLLISION.RELEASE_HOLD = 0.2
-- Pulling in stays fast (the camera must stay in front of geometry); letting go is calm. A pull-in
-- that is no longer needed is held this long (s), then the camera backs out on a gentle spring,
-- so a run of walls with gaps doesn't fling it out and back in.
COLLISION.PULL_RELEASE_HOLD = 0.6
COLLISION.PULL_RELEASE_FREQUENCY = 2.5
COLLISION.PULL_RELEASE_MAX_SPEED = 6.0
COLLISION.PULL_RELEASE_SPEED_PER_METRE = 0.15
COLLISION.PULL_RELEASE_MAX_ACCELERATION = 12.0
-- A bottom-corner hit this low (m above the car's base), with the top corner clear, is the floor:
-- the lift rises over it (by this much per second, decaying when clear) instead of pulling in.
COLLISION.GROUND_HIT_MAX_HEIGHT = 0.35
COLLISION.GROUND_BUMP_RATE = math.rad(20)
COLLISION.GROUND_BUMP_MAX = math.rad(20)
COLLISION.GROUND_BUMP_DECAY = 1.0
-- Look-ahead: where the car and the camera will be this long (s) from now, each assumed to stay on
-- the arc it is on (same speed, rate of turn and climb). One ray along that future line of sight,
-- from the rays a frame has left over; a hit raises the lift or pull-in early, never lowers it.
COLLISION.LOOKAHEAD_TIME = 0.25
-- Under a ceiling the look-ahead reaches further: a bridge ends, and the camera should head back
-- up before the car is out from under it.
COLLISION.CEILING_LOOKAHEAD_TIME = 0.6
-- Look-ahead hits this close (m) to the predicted car are the prediction running into a kerb or
-- a wall on a turn, not something on the way to the camera: ignored.
COLLISION.LOOKAHEAD_MIN_HIT = 3.0
-- A predicted wall counts only if the predicted car is within this far (m) of the real one: further
-- out the arc guesses wrong (the road bends, the verge is not in the way) and the real rays are in
-- time anyway. Ground and ceilings are not limited: lifting early is harmless.
COLLISION.LOOKAHEAD_WALL_MAX_TRAVEL = 8.0
-- A predicted wall higher than collisionMaxHitHeight above the car (canopy, tall bank, bridge
-- fascia) only counts if the real rays hit something within this long (s): alone it is as likely
-- to be nothing in the camera's way, and the real rays are in time for a true one.
COLLISION.LOOKAHEAD_HIGH_WALL_CONFIRM = 0.5
-- High, far shots skip the wall rays (see applyCameraCollision): the height half of that gate is
-- collisionMaxHitHeight, the same limit that filters canopies above. With tunnel testing on, a car
-- under something this high (m) overhead for longer than the fallback delay (s) gets every ray
-- back, so a tunnel still pulls the camera in.
COLLISION.COVER_PROBE_HEIGHT = 5.0
COLLISION.COVER_FALLBACK_DELAY = 1.0
-- A ceiling counts only when the car is under cover too: a ray straight up from it must hit
-- something within this far (m) above the ceiling's height.
COLLISION.COVER_MARGIN = 5.0
-- How quickly (1/s) the tracked speed and rate of turn follow the measured ones.
COLLISION.ARC_SMOOTHING = 10.0
COLLISION.LIFT_MIN_DESCENT_SPEED_RAD = math.rad(3)
-- The target rise eases back down at this rate (1/s); the camera follows the target on a
-- critically damped spring at one fixed frequency (rad/s), so it never overshoots.
COLLISION.LIFT_TARGET_RELEASE_RATE = 1.5
COLLISION.LIFT_FOLLOW_FREQUENCY = 8.0
-- A camera caught below the clearance line climbs back to it at least this fast (1/s).
COLLISION.LIFT_CATCH_FREQUENCY = 25.0
-- A camera this close (rad) under the clearance line goes straight to it, like a wall pull-in.
COLLISION.LIFT_SNAP_RAD = math.rad(2)
-- Longest a cached collision answer is reused before the rays are cast again (s).
COLLISION.REUSE_MAX_AGE = 0.25

local orbitYawRad = 0.0
local orbitPitchRad = 0.0
local displayedYawRad = 0.0
local displayedPitchRad = 0.0
-- Car speed for the speed-driven FOV, distance, height and tilt. A replay reports it only every 2-3
-- frames, and those steps showed as the view stuttering.
local smoothedSpeed = nil
-- Measured movement speed in a replay, smoothed so a single long frame cannot cap or spike it.
local replayMoveSpeed = nil
local orbitDistance = 0.0
local displayedDistance = 0.0

-- Camera offset for an orbit around the target. The pitch is a true elevation angle, so the camera
-- stays on a sphere of the requested radius: raising the angle orbits it up and around without
-- changing the distance.
---@param distance number
---@param pitchRad number
---@return number horizontal
---@return number vertical
local function orbitOffset(distance, pitchRad)
  return math.cos(pitchRad) * distance, math.sin(pitchRad) * distance
end
local orbitTanHalfFov = 0.0
local displayedTanHalfFov = 0.0
local orbitInitialized = false
local cameraOrbitActive = false

local effectiveRelaxation = RELAXATION_SAFE_MIN

local lockCamera = false
local accumulatedManualYawRad = 0.0
local lastAppliedFov = runtimeConfig.cameraFov

local headingReference = vec3(0, 0, 1)
local lastValidCarHeading = vec3(0, 0, 1)
local camAnchor = vec3()
local camAnchorPerp = vec3()
local targetPosLast = vec3()
local headingInitialized = false
local glanceTransitionActive = false
local glanceTransitionElapsed = 0.0
local glanceMode = 0

local recenterWorldForward = vec3()

local timeSinceManualRotation = 1000.0
local abovePitchSpeedThreshold = false
local belowPitchThresholdTimer = nil ---@type number?
local dynamicPitchBlend = 0.0
local dynamicPitchVelocity = 0.0

local angleAxisQuat = quat.fromAngleAxis(0, WORLD_UP) -- reused: fromAngleAxis allocates per call
local tmpCrossA = vec3()
local tmpCrossB = vec3()
local tmpHorizontal = vec3()
local tmpMoveDirection = vec3()
local tmpTargetPos = vec3() -- this frame's aim point: car position plus the user's height offset
local lockedCameraDirection = vec3()
local lockedCameraFlipOffset = vec3()
local camPointVector = vec3()
local camPointVectorPerp = vec3()
local normalOrbitForward = vec3()
local movementHeading = vec3()
local glanceBaseHeading = vec3()
local glanceTargetForward = vec3()
local glanceRenderedForward = vec3(0, 0, 1)
local glanceTransitionStartForward = vec3(0, 0, 1)
local glanceStartHorizontal = vec3()
local glanceTargetHorizontal = vec3()
local orbitForward = vec3()
local baseCameraPosition = vec3()
local finalCameraPosition = vec3()
local baseDirection = vec3()
local finalDirection = vec3()
local cameraRight = vec3()
local aabbRearLocal = vec3()
local aabbRearBottomLocal = vec3()
local aabbRearPoint = vec3()
local rearReferencePoint = vec3()
local rearBottomPoint = vec3()
local defaultCameraOffsetLocal = vec3()
local defaultCameraOffsetWorld = vec3()
local toRearReference = vec3()
local toTarget = vec3()
local toRearBottom = vec3()
local carPositionLocal = vec3()

local collisionUseRaycast = true
local collisionWallProbe = vec3()
local collisionPullIn = 0.0
local collisionRayCount = 0
local collisionLastDesiredDistance = 0.0
-- Last frame's collision answer, reused while nothing moves. `liftFinal` is false while the lift
-- is still easing down (or its search was cut short): those frames have to keep solving.
local collisionReuse = {
  age = 0.0, -- seconds of continuous reuse; past COLLISION.REUSE_MAX_AGE the rays are cast again
  liftFinal = false,
  hasPose = false,
  target = vec3(),
  desired = vec3(),
  closestHit = 0.0,
  hitRegistered = false,
  hardHit = false,
}
local collisionPullVelocity = 0.0
local collisionHardPullIn = 0.0
local collisionSoftTime = 0.0
local collisionSoftHardened = false
local collisionPullWasSoft = false
local collisionFovExtra = 0.0
-- Release holds: time left before a falling lift target / pull-in is accepted, and the pull-in held.
-- `final` is last frame's camera elevation (rad), nil after a reset; `goal` the elevation the lift
-- target asked for, so pitching under a lift doesn't drag the remembered target down with it.
local collisionHold = { liftTimer = 0.0, pullTimer = 0.0, pullIn = 0.0, final = nil, goal = 0.0, goalClear = 0.0,
  wallTime = 0.0, coverTime = 0.0, groundBump = 0.0, groundHit = false,
  pitchingDown = false }
local collisionRaysLeft = COLLISION.RAY_BUDGET
local collisionHasLastNearClipCenter = false
local collisionLastNearClipCenter = vec3()
local collisionDirection = vec3()
local collisionRayDirection = vec3()
local collisionCamDirection = vec3()
local collisionCamRight = vec3()
local collisionCamUp = vec3()
local collisionNearClipCenter = vec3()
local collisionRayStart = vec3()
local collisionEdgeDirection = vec3()
local collisionCorrectedPosition = vec3()
local collisionRayDestinations = { vec3(), vec3(), vec3(), vec3() }
local collisionProbeDirection = vec3()
local collisionProbeStart = vec3()
local collisionLiftOffset = vec3()
local collisionLiftHorizontal = vec3()
local collisionLiftSide = vec3()
local collisionLiftProbe = vec3()
local collisionLiftDirection = vec3()
local collisionLiftHit = vec3()
local collisionHitNormal = vec3()
local collisionNormalPhysicsBacked = false
-- The car's up: on banking the track tilts with it, so ground is judged against this too.
local collisionCarUp = vec3(0, 1, 0)
local collisionNormalSideA = vec3()
local collisionNormalSideB = vec3()
local collisionNormalHitA = vec3()
local collisionNormalHitB = vec3()
local collisionNormalAim = vec3()
local collisionLiftAngleRad = 0.0
local collisionLiftVelocity = 0.0
local collisionLiftTarget = 0.0
local collisionLiftAtLimit = false
local collisionLiftComplete = true

---@return {valid: boolean, position: vec3, surface: integer|nil, physicsBacked: boolean}
local function newSurfaceCache()
  return { valid = false, position = vec3(), surface = nil, physicsBacked = false }
end
local liftSurfaceCache = newSurfaceCache()
-- Only corners 1 and 3 are classified (smart modes cast that diagonal).
local cornerSurfaceCaches = { [1] = newSurfaceCache(), [3] = newSurfaceCache() }
local collisionWallHitPoint = vec3()

---@alias CollisionArc {valid: boolean, position: vec3, velocity: vec3, turnRate: number}
---@return CollisionArc
local function newArc()
  return { valid = false, position = vec3(), velocity = vec3(), turnRate = 0.0 }
end
-- Seconds since the real near-clip rays last hit anything; confirms tall look-ahead walls.
local realHitAge = 1000.0
-- Arcs of the car and the camera, the predicted line of sight, and what it asks for (used the
-- frame after it is cast).
local lookahead = {
  targetArc = newArc(),
  cameraArc = newArc(),
  step = vec3(),
  target = vec3(),
  camera = vec3(),
  direction = vec3(),
  hit = vec3(),
  surfaceCache = newSurfaceCache(),
  -- Elevation (rad) the predicted line of sight must stay above (side 1) or below (side -1).
  lift = 0.0,
  liftSide = 0,
  -- The predicted line of sight was cast and hit nothing.
  clear = false,
  pullIn = 0.0,
  hard = false,
}

local replayReversed = false
local lastReplayFrame = nil
-- Camera heading relative to the car, kept up to date on every followed frame. A hold uses the
-- value from before it started: on a scrub the first held frame already has the car somewhere
-- else, so measuring the angle then would compare the old camera with the new car.
local replayHoldYawRad = 0.0

local function resetCollisionState()
  collisionUseRaycast = true
  collisionPullIn = 0.0
  collisionPullVelocity = 0.0
  collisionHardPullIn = 0.0
  collisionSoftTime = 0.0
  collisionSoftHardened = false
  collisionPullWasSoft = false
  collisionFovExtra = 0.0
  collisionLastDesiredDistance = 0.0
  collisionReuse.liftFinal = false
  collisionReuse.hasPose = false
  collisionLiftComplete = true
  diagnostics.liftFirstSurface = 9
  diagnostics.liftJumps = 0
  diagnostics.elevation = 0.0
  liftSurfaceCache.valid = false
  lookahead.surfaceCache.valid = false
  lookahead.hard = false
  cornerSurfaceCaches[1].valid = false
  cornerSurfaceCaches[3].valid = false
  collisionHasLastNearClipCenter = false
  collisionLiftAngleRad = 0.0
  collisionLiftVelocity = 0.0
  collisionLiftTarget = 0.0
  collisionLiftAtLimit = false
  collisionHold.liftTimer = 0.0
  collisionHold.pullTimer = 0.0
  collisionHold.pullIn = 0.0
  collisionHold.final = nil
  collisionHold.goalClear = 0.0
  collisionHold.wallTime = 0.0
  collisionHold.coverTime = 0.0
  collisionHold.groundBump = 0.0
  collisionHold.groundHit = false
  collisionHold.pitchingDown = false
  lookahead.targetArc.valid = false
  lookahead.cameraArc.valid = false
  lookahead.surfaceCache.valid = false
  lookahead.liftSide = 0
  lookahead.clear = false
  lookahead.pullIn = 0.0
  realHitAge = 1000.0
end

---@param fovDeg number
---@return number
local function fovToTanHalf(fovDeg)
  return math.tan(math.rad(fovDeg) * 0.5)
end

---@param tanHalfFov number
---@return number
local function tanHalfToFov(tanHalfFov)
  return math.deg(math.atan(tanHalfFov) * 2)
end

-- Group framing: keeps nearby cars in the frame as well as the hero. The composer is pure Lua;
-- this table owns its scratch state so the file stays under Lua's 200-local chunk limit.
local GROUP = {
  MAX_CARS = 64, -- size of the per-car arrays in the bridge
  MAX_KEEP = 16, -- upper bound of groupMaxCars
  CORNERS = 8,
  FOV_MAX = math.deg(math.atan(MANUAL_TAN_HALF_FOV_MAX) * 2),
  entries = {},
  corners = {},
  targetCars = {},
  weight = {}, -- damped weight by car index, 0 = ignored
  viewEdge = {}, -- max NDC component at the view gate, 0 = not projected
  viewPosition = vec3(),
  viewDirection = vec3(0, 0, 1),
  viewFov = 65.0,
  viewValid = false,
  framingFallback = false,
  preserveMembership = false,
  heroScaleRef = 0.0,
  heroScaleValid = false,
  switch = {
    active = false,
    time = 0.0,
    fromHero = -1,
    toHero = -1,
    phase = 0,
    glide = 0.0,
    fromPosition = vec3(),
    fromDirection = vec3(0, 0, 1),
    lastPosition = vec3(),
    fromCar = -1, -- the car the start pose rides with (old hero; the new one after a grab)
    fromOffset = vec3(), -- start position relative to fromCar
    duration = 2.5,
    grabbed = false,
    lastDirection = vec3(0, 0, 1),
    avoidDirection = vec3(0, 0, -1),
    fromFov = 65.0,
    lastFov = 65.0,
    fallbackPosition = vec3(),
    fallbackDirection = vec3(0, 0, 1),
    fallbackFov = 65.0,
  },
  target = vec3(),
  kept = 0,
  active = false,
  n = 0,
  hero = 0,
  fov = 0.0,
  distance = 0.0,
  framingWeightSum = 0.0,
  -- Camera basis for the per-frame group loops, resolved once instead of per car.
  basisR = { x = 0, y = 0, z = 1 },
  basisU = { x = 0, y = 1, z = 0 },
  -- Basis of the user's own orbit view, where joining is judged.
  userR = { x = 0, y = 0, z = 1 },
  userU = { x = 0, y = 1, z = 0 },
  -- Next build re-forms membership from the user's view with no dwell (reset, seek, toggle).
  rebuild = true,
  lastGroupEnabled = nil,
  -- Basis of the unaimed direction, kept for the whole aim step.
  aimR = { x = 0, y = 0, z = 1 },
  aimU = { x = 0, y = 1, z = 0 },
  shifted = { x = 0, y = 0, z = 1 },
  minX = 0.0,
  minY = 0.0,
  maxX = 0.0,
  maxY = 0.0,
  heroMinX = 0.0,
  heroMinY = 0.0,
  heroMaxX = 0.0,
  heroMaxY = 0.0,
  heroAny = false,
  heroViolation = 0.0,
  any = false,
  tiltRad = 0.0, -- Look up at speed for this frame, already baked into baseDirection
  aimX = 0.0,
  aimY = 0.0,
  aimVX = 0.0,
  aimVY = 0.0,
  lastKept = 0,
  membershipChanged = false,
  -- The point the aim follows (the cars' centroid, no box centre) and this frame's remaining
  -- movement budget in tangent units.
  aimTarget = vec3(),
  baseTarget = vec3(),
  velocity = vec3(),
  leadWeight = 0.0,
  projectedSpeed = 0.0,
  leadDeadband = 0.0,
  leadGate = 1,
  leadDegrees = 0.0,
  leadX = 0.0,
  leadY = 0.0,
  aimBudget = 0.0,
  -- How far the aim has eased into the group's framing: 0 bare camera, 1 full group. It ramps both
  -- ways on the aim damping, so engaging and releasing start at no rate at all instead of at the
  -- aim's full rate cap.
  engage = 0.0,
  fovExtra = 0.0,
  distanceExtra = 0.0,
  scaleDistanceExtra = 0.0,
  scaleFovExtraLimit = math.huge,
  fovTarget = 0.0,
  fovBeforeScale = 0.0,
  fovAfterScale = 0.0,
  heroScaleActual = 0.0,
  aabbMinXOwner = -1,
  aabbMinYOwner = -1,
  aabbMaxXOwner = -1,
  aabbMaxYOwner = -1,
  distanceHeld = false,
  wasEnabled = false,
  cornerLocal = vec3(),
  heroCenter = vec3(),
  -- Hero window midpoint spring (NDC): the clamp acts on this, offset from the real midpoint.
  heroMidX = 0.0, heroMidY = 0.0, heroMidVX = 0.0, heroMidVY = 0.0, heroMidValid = false,
  heroMidActiveX = false, heroMidActiveY = false, heroPullX = 0.0, heroPullY = 0.0,
  unaimed = vec3(),
}

function GROUP.init()
  -- `modules/framing` resolves against the extension's module root when the camera script loads
  -- this file, but against the app's root when the app loads it for the OBS feed, where there is no
  -- framing module. Fall back to the path the app uses, which is the same key settings.lua loads,
  -- so both sides share one instance.
  local ok, framing = pcall(require, 'modules/framing')
  GROUP.framingFallback = not ok
  if not ok then
    framing = require('../../../extension/lua/chaser-camera/orbitcam/modules/framing')
  end
  GROUP.framing = framing
  GROUP.state = {}
  GROUP.counted = {}
  GROUP.wasKept = {}
  GROUP.boxInfluence = {}
  GROUP.inFront = {}
  GROUP.wasInPit = {}
  GROUP.pitExit = {}
  -- Join reason: 0 not kept, 1 hero, 2 joined from the rendered group view.
  GROUP.joinReason = {}
  -- Seconds a car has been continuously eligible (raw weight above zero).
  GROUP.dwell = {}
  for i = 1, GROUP.MAX_CARS do
    GROUP.entries[i] = { index = -1, weight = 0.0, car = nil }
    GROUP.weight[i - 1] = 0.0
    GROUP.viewEdge[i - 1] = 0.0
    GROUP.state[i - 1] = 0
    GROUP.counted[i - 1] = false
    GROUP.wasKept[i - 1] = false
    GROUP.boxInfluence[i - 1] = 0.0
    GROUP.inFront[i - 1] = false
    GROUP.wasInPit[i - 1] = false
    GROUP.pitExit[i - 1] = 0.0
    GROUP.joinReason[i - 1] = 0
    GROUP.dwell[i - 1] = 0.0
  end
  for i = 1, GROUP.MAX_KEEP do
    local corners = {}
    for k = 1, GROUP.CORNERS do corners[k] = vec3() end
    GROUP.corners[i] = corners
    GROUP.targetCars[i] = { p = vec3(), v = vec3(), w = 0.0, aabbWeight = 0.0 }
  end
end
GROUP.init()

function GROUP.resetHeroMid()
  GROUP.heroMidValid = false
  GROUP.heroMidVX, GROUP.heroMidVY = 0.0, 0.0
  GROUP.heroMidActiveX, GROUP.heroMidActiveY = false, false
end

function GROUP.reset()
  if not GROUP.preserveMembership then
    for i = 0, GROUP.MAX_CARS - 1 do GROUP.weight[i] = 0.0 end
    GROUP.viewValid = false
    for i = 0, GROUP.MAX_CARS - 1 do
      GROUP.viewEdge[i] = 0.0
      GROUP.state[i] = 0
      GROUP.counted[i] = false
      GROUP.wasKept[i] = false
      GROUP.boxInfluence[i] = 0.0
      GROUP.inFront[i] = false
      GROUP.wasInPit[i] = false
      GROUP.pitExit[i] = 0.0
      GROUP.joinReason[i] = 0
      GROUP.dwell[i] = 0.0
    end
    GROUP.rebuild = true
  end
  GROUP.preserveMembership = false
  GROUP.heroScaleRef = 0.0
  GROUP.heroScaleValid = false
  GROUP.resetHeroMid()
  GROUP.kept = 0
  GROUP.active = false
  GROUP.n = 0
  GROUP.hero = currentCarIndex >= 0 and currentCarIndex or 0
  GROUP.aimX = 0.0
  GROUP.aimY = 0.0
  GROUP.aimVX = 0.0
  GROUP.aimVY = 0.0
  GROUP.velocity:set(0, 0, 0)
  GROUP.baseTarget:set(0, 0, 0)
  GROUP.leadWeight = 0.0
  GROUP.projectedSpeed = 0.0
  GROUP.leadDeadband = 0.0
  GROUP.leadGate = 1
  GROUP.leadDegrees = 0.0
  GROUP.leadX, GROUP.leadY = 0.0, 0.0
  GROUP.lastKept = 0
  GROUP.membershipChanged = false
  GROUP.engage = 0.0
  GROUP.fovExtra = 0.0
  GROUP.distanceExtra = 0.0
  GROUP.scaleDistanceExtra = 0.0
  GROUP.scaleFovExtraLimit = math.huge
  GROUP.fovTarget = 0.0
  GROUP.fovBeforeScale = 0.0
  GROUP.fovAfterScale = 0.0
  GROUP.heroScaleActual = 0.0
  GROUP.aabbMinXOwner = -1
  GROUP.aabbMinYOwner = -1
  GROUP.aabbMaxXOwner = -1
  GROUP.aabbMaxYOwner = -1
  GROUP.distanceHeld = false
  GROUP.heroAny = false
  GROUP.any = false
  GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY = 0.0, 0.0, 0.0, 0.0
  GROUP.heroMinX, GROUP.heroMinY, GROUP.heroMaxX, GROUP.heroMaxY = 0.0, 0.0, 0.0, 0.0
  GROUP.share = 0.0
  GROUP.heroOverflow = 0.0
  GROUP.heroViolation = 0.0
  GROUP.weightSum = 0.0
  GROUP.framingWeightSum = 0.0
  GROUP.stage = 0
end

-- Group off: drop the damping state once, so re-enabling starts clean. Never touches the camera.
---@param targetPos vec3
function GROUP.off(targetPos)
  if GROUP.wasEnabled then GROUP.reset() end
  GROUP.wasEnabled = false
  GROUP.hero = currentCarIndex >= 0 and currentCarIndex or 0
  GROUP.target:set(targetPos.x, targetPos.y, targetPos.z)
end

function GROUP.clearMembership(i)
  GROUP.weight[i] = 0.0
  GROUP.counted[i] = false
  GROUP.wasKept[i] = false
  GROUP.boxInfluence[i] = 0.0
  GROUP.inFront[i] = false
  GROUP.wasInPit[i] = false
  GROUP.pitExit[i] = 0.0
  GROUP.state[i] = 0
  GROUP.viewEdge[i] = 0.0
  GROUP.joinReason[i] = 0
  GROUP.dwell[i] = 0.0
end

-- Pit lane containment (issue #491): position on the layout's own ai/pit_lane.ai decides "in the pits",
-- so a car counts before AC flips its flags. Many shipped files are unusable — 12-byte stubs, a copy of
-- the whole route, a lane drawn at the wrong altitude — so the lane is validated once per layout, and a
-- rejected one is silent: the isInPit/isInPitlane flags stay the only answer, exactly as before.
-- One local: the module is at Lua's 200-local limit, so the constants live on the table.
local PIT = {
  RECHECK_FRAMES = 60, -- the track id costs one string a second, not one a frame
  RADIUS_M = 6.0,
  MARGIN_M = 8.0, -- the bounding box is the radius plus slack
  MIN_POINTS = 40,
  MIN_LENGTH_M = 80.0,
  MAX_LENGTH_M = 3000.0,
  NEAR_FAST_M = 25.0,
  MAX_SEGMENTS = 250,
  id = nil,
  lane = false, -- false until a validated lane arrives, then the decimated x/z polyline
  frames = 0,
}

-- Little-endian float32 out of a Lua string: CSP runs LuaJIT, which has no string.unpack.
function PIT.f32(s, o)
  local b1, b2, b3, b4 = s:byte(o + 1, o + 4)
  if not b4 then return nil end
  local exp = (b4 % 128) * 2 + math.floor(b3 / 128)
  local mant = (b3 % 128) * 65536 + b2 * 256 + b1
  local sign = b4 >= 128 and -1 or 1
  if exp == 0 then return sign * mant * 2 ^ -149 end
  if exp == 255 then return nil end
  return sign * (1 + mant / 8388608) * 2 ^ (exp - 127)
end

-- Point count of an ai/*.ai file: 4 int32 (version, count, 0, 0), then count rows of x, y, z and
-- cumulative distance as float32 plus an int32, then an extra block that is never read here.
function PIT.pointCount(s, minimum)
  if type(s) ~= 'string' or #s < 20 then return nil end
  local b1, b2, b3, b4 = s:byte(5, 8)
  local n = b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
  if n >= 2147483648 then n = n - 4294967296 end
  if n < minimum or n > 200000 or #s < 16 + n * 20 + 4 then return nil end
  return n
end

-- ai/<name> of the current layout. ac.getTrackDataFilename is layout-aware; the folder fallback covers
-- builds that resolve the name inside the track folder's data/ instead.
function PIT.file(name)
  local dataFilename = ac.getTrackDataFilename
  local text = dataFilename and io.load(dataFilename('ai/' .. name))
  if not text then
    text = io.load(ac.getFolder(ac.FolderID.CurrentTrackLayout) .. '/ai/' .. name)
  end
  return text
end

-- The lane as a decimated x/z polyline, or nil. Reads two files once per layout; a reject is silent.
function PIT.read()
  local text = PIT.file('pit_lane.ai')
  local n = PIT.pointCount(text, PIT.MIN_POINTS)
  if not n then return nil end

  -- The last cumulative distance is the length; rejecting on it first keeps a 66k-point copy of a
  -- route from being decoded at all.
  local declared = PIT.f32(text, 16 + (n - 1) * 20 + 12)
  if declared and declared > 0.0 and (declared < PIT.MIN_LENGTH_M or declared > PIT.MAX_LENGTH_M) then
    return nil
  end

  local px, py, pz = {}, {}, {}
  local lastDist = 0.0
  for i = 0, n - 1 do
    local o = 16 + i * 20
    local x, y, z, d = PIT.f32(text, o), PIT.f32(text, o + 4), PIT.f32(text, o + 8), PIT.f32(text, o + 12)
    if not (x and y and z and d) then return nil end
    px[i + 1], py[i + 1], pz[i + 1] = x, y, z
    lastDist = d
  end

  -- The last cumulative distance is the length; a few layouts ship every distance as 0, so fall back
  -- to summing the segments.
  local length = lastDist
  if not (length > 0.0) then
    length = 0.0
    for i = 2, n do
      local dx, dz = px[i] - px[i - 1], pz[i] - pz[i - 1]
      length = length + math.sqrt(dx * dx + dz * dz)
    end
  end
  if length < PIT.MIN_LENGTH_M or length > PIT.MAX_LENGTH_M then return nil end

  -- The lane's own box, reused for the AI-line filter and for the per-car reject, so it is taken over
  -- every point before anything is decimated.
  local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
  for i = 1, n do
    local x, z = px[i], pz[i]
    if x < minX then minX = x end
    if x > maxX then maxX = x end
    if z < minZ then minZ = z end
    if z > maxZ then maxZ = z end
  end

  -- It has to be a pit lane and not a copy of the route: it must run within 25 m of the AI line. The
  -- test is 3D — a lane drawn far above or below the road passes every 2D test and flags the track.
  -- Points outside the lane's box plus 25 m cannot pass, so they are dropped on x/z without decoding y.
  local fastText = PIT.file('fast_lane.ai')
  local fastN = PIT.pointCount(fastText, 3)
  if not fastN then return nil end
  local near = PIT.NEAR_FAST_M * PIT.NEAR_FAST_M
  local pad = PIT.NEAR_FAST_M
  local boxMinX, boxMaxX, boxMinZ, boxMaxZ = minX - pad, maxX + pad, minZ - pad, maxZ + pad
  local onRoad = false
  local stepPit = math.max(1, math.floor(n / 2000))
  for j = 0, fastN - 1 do
    local o = 16 + j * 20
    local fx, fz = PIT.f32(fastText, o), PIT.f32(fastText, o + 8)
    if fx and fz and fx >= boxMinX and fx <= boxMaxX and fz >= boxMinZ and fz <= boxMaxZ then
      local fy = PIT.f32(fastText, o + 4)
      for i = 1, n, stepPit do
        local dx, dy, dz = px[i] - fx, py[i] - fy, pz[i] - fz
        if dx * dx + dy * dy + dz * dz < near then
          onRoad = true
          break
        end
      end
      if onRoad then break end
    end
  end
  if not onRoad then return nil end

  -- Decimated to PIT.MAX_SEGMENTS: the per-car walk is a segment test, so the spacing may grow.
  local step = math.max(1, math.floor(n / PIT.MAX_SEGMENTS))
  local lane = { xs = {}, zs = {}, n = 0 }
  local xs, zs = lane.xs, lane.zs
  for i = 1, n, step do
    local count = lane.n + 1
    lane.n = count
    xs[count], zs[count] = px[i], pz[i]
  end
  -- Keep the last point: the pit exit can sit past the last sampled one.
  if xs[lane.n] ~= px[n] or zs[lane.n] ~= pz[n] then
    local count = lane.n + 1
    xs[count], zs[count] = px[n], pz[n]
    lane.n = count
  end
  lane.minX, lane.maxX = minX - PIT.MARGIN_M, maxX + PIT.MARGIN_M
  lane.minZ, lane.maxZ = minZ - PIT.MARGIN_M, maxZ + PIT.MARGIN_M
  return lane
end

-- True when the car's 2D position is on the cached lane. The box reject keeps the segment walk for the
-- cars that are actually near the pit lane, and nothing here allocates.
---@param c ac.StateCar
---@param lane table
---@return boolean
function PIT.contains(c, lane)
  local pos = c.position
  local x, z = pos.x, pos.z
  if x < lane.minX or x > lane.maxX or z < lane.minZ or z > lane.maxZ then return false end
  local xs, zs = lane.xs, lane.zs
  local ax, az = xs[1], zs[1]
  local radius2 = PIT.RADIUS_M * PIT.RADIUS_M
  for i = 2, lane.n do
    local bx, bz = xs[i], zs[i]
    local ex, ez = bx - ax, bz - az
    local len2 = ex * ex + ez * ez
    local t = 0.0
    if len2 > 0.0 then
      t = ((x - ax) * ex + (z - az) * ez) / len2
      if t > 1.0 then t = 1.0 elseif t < 0.0 then t = 0.0 end
    end
    local dx, dz = x - (ax + t * ex), z - (az + t * ez)
    if dx * dx + dz * dz <= radius2 then return true end
    ax, az = bx, bz
  end
  return false
end

-- The layout's validated lane, or nil. Re-read only when the track id changes, which only happens at
-- a load: a stale lane can be used for up to a second after it.
function PIT.get()
  PIT.frames = PIT.frames - 1
  if PIT.frames > 0 then return PIT.lane or nil end
  PIT.frames = PIT.RECHECK_FRAMES
  local getFullID = ac.getTrackFullID
  local id = getFullID and getFullID('-') or ''
  if id == PIT.id or id == '' then return PIT.lane or nil end
  PIT.id = id
  PIT.lane = false
  local ok, lane = pcall(PIT.read)
  if ok and lane ~= nil then PIT.lane = lane end
  return PIT.lane or nil
end

---@param c ac.StateCar?
---@param lane table? -- see PIT.get(); nil when this layout has no trustworthy lane
---@return boolean
local function carInPits(c, lane)
  if c == nil then return false end
  if c.isInPit == true or c.isInPitlane == true then return true end
  return lane ~= nil and PIT.contains(c, lane) or false
end

-- Builds this frame's set: hero weight 1, connected cars damped by distance, heaviest kept.
---@param dt number
---@param fovDeg number
---@param aspect number
---@param smoothDt number? @Clamped frame time for membership easing.
---@return boolean
function GROUP.build(dt, fovDeg, aspect, smoothDt)
  local heroCar = car
  local dampingDt = smoothDt or dt
  for i = 0, GROUP.MAX_CARS - 1 do
    GROUP.state[i] = 0
    GROUP.viewEdge[i] = 0.0
  end
  if heroCar == nil then return false end

  local framing, entries, weight, viewEdge = GROUP.framing, GROUP.entries, GROUP.weight, GROUP.viewEdge
  -- Membership is judged from the shot the group actually rendered last frame. Measuring it from
  -- the tighter base orbit made a wider group shot evict the very cars that needed the wider shot.
  local buildPosition = GROUP.viewValid and GROUP.viewPosition or finalCameraPosition
  local buildDirection = GROUP.viewValid and GROUP.viewDirection or baseDirection
  local buildFov = GROUP.viewValid and GROUP.viewFov or fovDeg
  -- Joining is judged in the user's own orbit view, so the group shot cannot pull cars in.
  if GROUP.lastGroupEnabled ~= runtimeConfig.groupEnabled then
    GROUP.toggleRebuild = GROUP.lastGroupEnabled ~= nil -- the first frame after load snaps
    GROUP.lastGroupEnabled = runtimeConfig.groupEnabled
    GROUP.rebuild = true
  end
  local rebuild = GROUP.rebuild
  -- A Group toggle skips the dwell but eases in; seek/reset/focus change snaps (first frame right).
  local snap = rebuild and not GROUP.toggleRebuild
  GROUP.rebuild = false
  GROUP.toggleRebuild = false
  if rebuild then GROUP.resetHeroMid() end -- seek, reset, toggle
  -- A held/paused replay freezes membership and dwell; a rebuild still forms it once.
  local frozen = diagnostics.replayHold and not rebuild
  local userR, userU = GROUP.userR, GROUP.userU
  framing.basisInto(baseDirection, WORLD_UP, GROUP_HAND, userR, userU)
  local userTanHalfFov = math.tan(math.rad(fovDeg) / 2)
  local heroIndex = heroCar.index or currentCarIndex
  local heroPos = heroCar.position
  GROUP.hero = heroIndex

  local heroEntry = entries[1]
  heroEntry.index, heroEntry.weight, heroEntry.car = heroIndex, 1.0, heroCar
  heroEntry.aabbWeight = 1.0
  local count = 1
  if heroIndex >= 0 and heroIndex < GROUP.MAX_CARS then
    weight[heroIndex] = 1.0
    GROUP.state[heroIndex] = 1
    GROUP.counted[heroIndex] = true
  end

  local sim = ac.getSim()
  local carsCount = math.min(sim.carsCount or 0, GROUP.MAX_CARS)
  local inner, outer = runtimeConfig.groupInnerRadius, runtimeConfig.groupOuterRadius
  local trackLength = sim.trackLengthM or 0
  local laneThisFrame = PIT.get()
  local heroInPit = carInPits(heroCar, laneThisFrame)
  if heroIndex >= 0 and heroIndex < GROUP.MAX_CARS then GROUP.inFront[heroIndex] = true end
  local heroProgress = nil
  if trackLength > 0 and heroCar.splinePosition and heroCar.splinePosition >= 0 then
    heroProgress = heroCar.splinePosition * trackLength
  end
  -- One basis for the whole loop: framing.ndc rebuilt it per car.
  local basisR, basisU = GROUP.basisR, GROUP.basisU
  framing.basisInto(buildDirection, WORLD_UP, GROUP_HAND, basisR, basisU)
  local tanHalfFov = math.tan(math.rad(buildFov) / 2)

  for i = 0, GROUP.MAX_CARS - 1 do
    if i ~= heroIndex then
      local w = 0.0
      if i < carsCount then
        local other = ac.getCar(i)
        -- Group framing off lets no other car count; the group itself still frames the hero.
        if other ~= nil and other.isConnected and other.isActive ~= false
            and runtimeConfig.groupEnabled then
          local p = other.position
          local dx, dy, dz = p.x - heroPos.x, p.y - heroPos.y, p.z - heroPos.z
          -- Only cars within 5% of the lap of the hero: nearby-but-elsewhere sections
          -- (the other side of a wall) are not part of this battle.
          local progressFactor = 1.0
          if heroProgress ~= nil and other.splinePosition and other.splinePosition >= 0 then
            local delta = math.abs(other.splinePosition * trackLength - heroProgress)
            if delta > trackLength * 0.5 then delta = trackLength - delta end
            local window = trackLength * 0.05
            if delta >= window then
              progressFactor = 0.0
            elseif delta > window * 0.8 then
              local t = (delta - window * 0.8) / (window * 0.2)
              progressFactor = 1.0 - t * t * (3.0 - 2.0 * t)
            end
          end
          -- In frame (with a margin), not merely "in front". At a wide lens a car well off to the
          -- side still has positive depth, and a depth-only test pulls those into the group and
          -- back out again as the camera moves. NDC scales with the lens and the aim.
          local nx, ny, depth = framing.ndcBasis(
            buildPosition, buildDirection, basisR, basisU, tanHalfFov, aspect, p
          )
          local edge = math.max(math.abs(nx), math.abs(ny))
          viewEdge[i] = edge
          local ux, uy, userDepth = framing.ndcBasis(
            finalCameraPosition, baseDirection, userR, userU, userTanHalfFov, aspect, p
          )
          local userVisible = userDepth > 0.5 and math.max(math.abs(ux), math.abs(uy)) <= T.JOIN_EDGE
          local distanceWeight = framing.weight(math.sqrt(dx * dx + dy * dy + dz * dz), inner, outer)
          local reachable = distanceWeight * progressFactor > 0.0
          local otherInPit = carInPits(other, laneThisFrame)
          local pitMismatch = otherInPit ~= heroInPit
          -- inFront is the membership flag: joined from the user's view, kept until beyond LEAVE_EDGE.
          local member = GROUP.inFront[i] or false
          local pitExit = GROUP.pitExit[i] or 0.0
          if not frozen then
            -- Keep the absolute pit state as well as the mismatch: a car that has just left the pit
            -- area is on the track now, but its model may only just have appeared there.
            local wasInPit = GROUP.wasInPit[i] or false
            GROUP.wasInPit[i] = otherInPit
            pitExit = math.max(pitExit - dt, 0.0)
            if otherInPit then
              pitExit = 0.0
            elseif wasInPit then
              pitExit = T.PIT_EXIT_HOLD
            end
            GROUP.pitExit[i] = pitExit
            -- Dwell restarts whenever the car leaves the user's view; it runs alongside the pit
            -- hold, so the two combine as the longer of the two.
            GROUP.dwell[i] = userVisible and (GROUP.dwell[i] or 0.0) + dampingDt or 0.0
            if member then
              member = depth > 0.5 and edge <= T.LEAVE_EDGE and reachable
            else
              member = userVisible and reachable and pitExit <= 0.0
                and (rebuild or GROUP.dwell[i] >= T.JOIN_DWELL)
            end
            GROUP.inFront[i] = member
          end
          -- A pit-exit hold delays a genuine new join. It never evicts a member already framed:
          -- AC's pit flags and the lane geometry both flicker near pit entry/exit.
          local pitJoinDelay = pitExit > 0.0 and not member
          local raw = member and distanceWeight * progressFactor or 0.0
          local influence = GROUP.boxInfluence[i] or 0.0
          if frozen then
            w = weight[i] or 0.0
          elseif snap then
            w = raw
          else
            local prev = weight[i] or 0.0
            w = framing.smooth(prev, raw, dampingDt, raw > prev and T.MEMBERSHIP_JOIN_TAU or T.MEMBERSHIP_TAU)
          end
          if w < 0.0005 then w = 0.0 end
          -- The fitted box has its own influence. Members use their real box; entering and
          -- departing cars contract smoothly so a binary membership change cannot yank the AABB.
          local influenceTarget = raw > 0.0001 and 1.0 or 0.0
          local offView = raw <= 0.0001 and (depth <= 0.5 or edge > T.LEAVE_EDGE)
          if frozen then
            -- held replay: the box keeps its influence
          elseif snap then
            influence = influenceTarget
          elseif offView then
            -- Off-screen cars stop driving lens/distance immediately, but their damped weight
            -- below still eases the centroid out.
            influence = 0.0
          else
            local influenceTau = influenceTarget > influence and T.BOX_JOIN_TAU or T.BOX_LEAVE_TAU
            influence = framing.smooth(influence, influenceTarget, dampingDt, influenceTau)
            if influence < 0.001 then influence = 0.0 end
          end
          GROUP.boxInfluence[i] = influence
          local wasCounted = GROUP.counted[i] or false
          local isCounted = wasCounted
          if w >= framing.COUNT_W + 0.02 then
            isCounted = true
          elseif w <= framing.COUNT_W - 0.02 then
            isCounted = false
          end
          GROUP.counted[i] = isCounted
          if raw <= 0.0001 then
            if not userVisible then
              GROUP.state[i] = 6 -- outside the view margin
            elseif distanceWeight <= 0.0 then
              GROUP.state[i] = 2 -- outside the radius
            elseif progressFactor <= 0.0 then
              GROUP.state[i] = 3 -- outside the 5% lap window
            elseif pitJoinDelay then
              GROUP.state[i] = 8 -- just left the pits, held a moment before it can join
            else
              GROUP.state[i] = 9 -- visible in the user's view, waiting out its dwell
            end
          elseif isCounted then
            GROUP.state[i] = 1
          elseif pitMismatch then
            GROUP.state[i] = 7 -- pits vs track mismatch, but not an eviction gate
          elseif w > 0.001 then
            GROUP.state[i] = 5 -- still fading in/out
          end
          -- Box influence fades independently of diagnostic weight, so joins and exits are ramps.
          -- An off-screen car keeps its fading centroid weight with a zero-size box contribution.
          if influence > 0.001 or w > 0.001 then
            count = count + 1
            local entry = entries[count]
            entry.index, entry.weight, entry.car = i, w, other
            entry.aabbWeight = influence
            entry.score = w + ((GROUP.wasKept[i] and T.KEEP_MARGIN) or 0.0)
              - (influence <= 0.001 and 1.0 or 0.0)
          end
        else
          GROUP.clearMembership(i)
        end
      else
        GROUP.clearMembership(i)
      end
      weight[i] = w
    end
  end

  local maxKeep = math.clamp(runtimeConfig.groupMaxCars, 1, GROUP.MAX_KEEP)
  -- Heaviest first (entries[1] is the hero and stays first).
  for a = 2, count do
    local item = entries[a]
    local b = a - 1
    while b >= 2 and entries[b].score < item.score do
      entries[b + 1] = entries[b]
      b = b - 1
    end
    entries[b + 1] = item
  end

  local kept = math.min(count, maxKeep)
  GROUP.kept = kept
  local membershipChanged = kept ~= GROUP.lastKept
  if not membershipChanged then
    for slot = 1, kept do
      if not GROUP.wasKept[entries[slot].index] then
        membershipChanged = true
        break
      end
    end
  end
  GROUP.membershipChanged = membershipChanged
  if membershipChanged then
    GROUP.aimVX, GROUP.aimVY = 0.0, 0.0
  end
  GROUP.lastKept = kept
  GROUP.n = 0
  for i = 0, GROUP.MAX_CARS - 1 do GROUP.wasKept[i] = false end
  for slot = 1, kept do GROUP.wasKept[entries[slot].index] = true end
  for i = 0, GROUP.MAX_CARS - 1 do
    if not GROUP.wasKept[i] then
      GROUP.joinReason[i] = 0
    elseif i == heroIndex then
      GROUP.joinReason[i] = 1
    elseif GROUP.joinReason[i] == 0 then
      GROUP.joinReason[i] = rebuild and 3 or 2 -- 2 user view after dwell, 3 rebuild without dwell
    end
  end
  for slot = kept + 1, count do
    local entry = entries[slot]
    if GROUP.counted[entry.index] then GROUP.state[entry.index] = 4 end -- over the car cap
  end
  local weightSum = 0.0
  local framingWeightSum = 0.0
  for slot = 1, kept do
    local entry = entries[slot]
    weightSum = weightSum + entry.weight
    if (entry.aabbWeight or 0.0) > 0.001 then
      framingWeightSum = framingWeightSum + entry.weight
    end
    local c = entry.car
    local center, size = c.aabbCenter, c.aabbSize
    local hx, hy, hz = math.abs(size.x) * 0.5, math.abs(size.y) * 0.5, math.abs(size.z) * 0.5
    local corners = GROUP.corners[slot]
    local point = 0
    for sx = -1, 1, 2 do
      for sy = -1, 1, 2 do
        for sz = -1, 1, 2 do
          point = point + 1
          GROUP.cornerLocal:set(
            center.x + hx * sx,
            center.y + hy * sy,
            center.z + hz * sz
          )
          c.bodyTransform:transformPointTo(corners[point], GROUP.cornerLocal)
          -- Fully eligible cars keep their real box. Only the short entry/exit transition contracts.
          local influence = entry.aabbWeight or 1.0
          if influence < 0.9999 then
            corners[point]:set(
              heroPos.x + (corners[point].x - heroPos.x) * influence,
              heroPos.y + (corners[point].y - heroPos.y) * influence,
              heroPos.z + (corners[point].z - heroPos.z) * influence
            )
          end
        end
      end
    end
    local tc = GROUP.targetCars[slot]
    tc.p:set(c.position)
    tc.v:set(c.velocity)
    tc.w = entry.weight
    tc.aabbWeight = entry.aabbWeight or 0.0
    if GROUP.counted[entry.index] then GROUP.n = GROUP.n + 1 end
  end
  GROUP.weightSum = weightSum
  GROUP.framingWeightSum = framingWeightSum
  for slot = kept + 1, GROUP.MAX_KEEP do
    GROUP.targetCars[slot].w = 0.0
    GROUP.targetCars[slot].aabbWeight = 0.0
  end

  -- Raw weighted centroid; screen-angle look-ahead is applied later in GROUP.aim, where the
  -- current lens, aspect and projected group direction are available.
  local tx, ty, tz = framing.targetSum(GROUP.targetCars, 0.0)
  if weightSum <= 1.0001 then
    -- A solo camera follows the car's position, not its rotating box centre. The box still drives
    -- the Hero window and protected scale; using it for aim made a parked car drift as it yawed.
    tx = heroCar.position.x
    ty = heroCar.position.y + runtimeConfig.cameraTargetHeightOffset
    tz = heroCar.position.z
  end
  GROUP.target:set(tx, ty, tz)
  return true
end

-- Final-frame union for the guides: same camera position, direction and FOV as the
-- rendered frame (after dynamic pitch and collision), so the overlay lines up with the cars.
---@param fovDeg number
---@param aspect number
function GROUP.publish(fovDeg, aspect)
  if not GROUP.active then return end
  local framing = GROUP.framing
  local minX, minY, maxX, maxY = 1e9, 1e9, -1e9, -1e9
  local hMinX, hMinY, hMaxX, hMaxY = 1e9, 1e9, -1e9, -1e9
  local any, heroAny = false, false
  GROUP.aabbMinXOwner = -1
  GROUP.aabbMinYOwner = -1
  GROUP.aabbMaxXOwner = -1
  GROUP.aabbMaxYOwner = -1

  -- One basis for the whole loop: framing.unionNdc rebuilt it for every car.
  local basisR, basisU = GROUP.basisR, GROUP.basisU
  framing.basisInto(finalDirection, WORLD_UP, GROUP_HAND, basisR, basisU)
  local tanHalfFov = math.tan(math.rad(fovDeg) / 2)

  for slot = 1, GROUP.kept do
    local x0, y0, x1, y1, visible = framing.unionNdcBasis(
      finalCameraPosition, finalDirection, basisR, basisU, tanHalfFov, aspect, GROUP.corners[slot]
    )
    if visible then
      any = true
      local carIndex = GROUP.entries[slot].index
      if x0 < minX then minX = x0; GROUP.aabbMinXOwner = carIndex end
      if y0 < minY then minY = y0; GROUP.aabbMinYOwner = carIndex end
      if x1 > maxX then maxX = x1; GROUP.aabbMaxXOwner = carIndex end
      if y1 > maxY then maxY = y1; GROUP.aabbMaxYOwner = carIndex end
      if slot == 1 then
        heroAny = true
        hMinX, hMinY, hMaxX, hMaxY = x0, y0, x1, y1
      end
    end
  end

  if any then
    GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY = minX, minY, maxX, maxY
  else
    GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY = 0.0, 0.0, 0.0, 0.0
  end
  if heroAny then
    GROUP.heroMinX, GROUP.heroMinY, GROUP.heroMaxX, GROUP.heroMaxY = hMinX, hMinY, hMaxX, hMaxY
    GROUP.heroScaleActual = hMaxY - hMinY
    local heroCX, heroHalfX, heroCY, heroHalfY = GROUP.heroZone()
    -- How far the hero box pokes out of its own (shifted, stretched) zone, in NDC.
    local overX = math.max(
      0.0,
      (heroCX - heroHalfX) - hMinX,
      hMaxX - (heroCX + heroHalfX)
    )
    local overY = math.max(
      0.0,
      (heroCY - heroHalfY) - hMinY,
      hMaxY - (heroCY + heroHalfY)
    )
    GROUP.heroOverflow = math.max(overX, overY)
    local centreX, centreY = (hMinX + hMaxX) * 0.5, (hMinY + hMaxY) * 0.5
    GROUP.heroViolation = math.max(
      0.0,
      (heroCX - heroHalfX) - centreX,
      centreX - (heroCX + heroHalfX),
      (heroCY - heroHalfY) - centreY,
      centreY - (heroCY + heroHalfY)
    )
  else
    GROUP.heroMinX, GROUP.heroMinY, GROUP.heroMaxX, GROUP.heroMaxY = 0.0, 0.0, 0.0, 0.0
    GROUP.heroScaleActual = 0.0
    -- No visible hero corner is an escape, not a clean zero-overflow frame.
    GROUP.heroOverflow = framing.NDC_LIMIT
    GROUP.heroViolation = framing.NDC_LIMIT
  end
  GROUP.viewPosition:set(finalCameraPosition)
  GROUP.viewDirection:set(finalDirection)
  GROUP.viewFov = fovDeg
  GROUP.viewValid = true
end

-- Screen-space union of the kept cars' boxes, and the hero's box on its own.
---@param fovDeg number
---@param aspect number
---@return boolean
function GROUP.project(fovDeg, aspect)
  local framing = GROUP.framing
  local minX, minY, maxX, maxY = 1e9, 1e9, -1e9, -1e9
  local hMinX, hMinY, hMaxX, hMaxY = 1e9, 1e9, -1e9, -1e9
  local any, heroAny = false, false

  local basisR, basisU = GROUP.basisR, GROUP.basisU
  framing.basisInto(baseDirection, WORLD_UP, GROUP_HAND, basisR, basisU)
  local tanHalfFov = math.tan(math.rad(fovDeg) / 2)

  for slot = 1, GROUP.kept do
    local x0, y0, x1, y1, visible = framing.unionNdcBasis(
      finalCameraPosition, baseDirection, basisR, basisU, tanHalfFov, aspect, GROUP.corners[slot]
    )
    if visible then
      any = true
      if x0 < minX then minX = x0 end
      if y0 < minY then minY = y0 end
      if x1 > maxX then maxX = x1 end
      if y1 > maxY then maxY = y1 end
      if GROUP.entries[slot].index == GROUP.hero then
        heroAny = true
        hMinX, hMinY, hMaxX, hMaxY = x0, y0, x1, y1
      end
    end
  end

  GROUP.any = any
  GROUP.heroAny = heroAny
  if any then
    GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY = minX, minY, maxX, maxY
  else
    GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY = 0.0, 0.0, 0.0, 0.0
  end
  if heroAny then
    GROUP.heroMinX, GROUP.heroMinY, GROUP.heroMaxX, GROUP.heroMaxY = hMinX, hMinY, hMaxX, hMaxY
  else
    GROUP.heroMinX, GROUP.heroMinY, GROUP.heroMaxX, GROUP.heroMaxY = 0.0, 0.0, 0.0, 0.0
  end
  return any
end

-- Rotates baseDirection up by this frame's Look up at speed. Applied before the group aim/snap (and
-- after every GROUP.place) so the dead, soft and hero zones act on the tilted picture.
function GROUP.tilt()
  if math.abs(GROUP.tiltRad) <= 0.000001 then return end
  WORLD_UP:cross(baseDirection, cameraRight)
  if #cameraRight <= 0.0001 then return end
  cameraRight:normalize()
  angleAxisQuat:setAngleAxis(GROUP.tiltRad, cameraRight)
  baseDirection:rotate(angleAxisQuat, finalDirection)
  baseDirection:set(finalDirection)
  baseDirection:normalize()
end

-- Moves the camera back along the current orbit (same yaw/pitch) and re-aims it at the target.
---@param targetPos vec3
---@param distance number
---@param heightOffset number
function GROUP.place(targetPos, distance, heightOffset)
  local horizontal, vertical = orbitOffset(distance, displayedPitchRad)
  -- Written as components: the vector operators build a fresh vec3 each, and this runs every frame
  -- while the group holds a distance.
  baseCameraPosition:set(
    targetPos.x - orbitForward.x * horizontal,
    targetPos.y - orbitForward.y * horizontal + vertical,
    targetPos.z - orbitForward.z * horizontal
  )
  finalCameraPosition:set(
    baseCameraPosition.x,
    baseCameraPosition.y + heightOffset,
    baseCameraPosition.z
  )
  -- Aim from the camera that is actually rendered, not the pre-height orbit pivot:
  -- otherwise the dynamic height drops the subject down the frame as the distance grows.
  baseDirection:set(
    targetPos.x - finalCameraPosition.x,
    targetPos.y - finalCameraPosition.y,
    targetPos.z - finalCameraPosition.z
  )
  if #baseDirection > 0.0001 then
    baseDirection:normalize()
  else
    baseDirection:set(orbitForward)
  end
  GROUP.tilt()
end

function GROUP.clearHeroSwitch()
  local switch = GROUP.switch
  switch.active = false
  switch.fromHero = -1
  switch.toHero = -1
  switch.phase = 0
  switch.glide = 0.0
end

---Anchors the glide's start pose to a car, so it keeps travelling with that car in world space.
---@param carIndex integer
---@param position vec3
function GROUP.anchorSwitchStart(carIndex, position)
  local switch = GROUP.switch
  local anchor = ac.getCar(carIndex)
  switch.fromCar = anchor ~= nil and carIndex or -1
  if anchor ~= nil then
    switch.fromOffset:set(position.x - anchor.position.x, position.y - anchor.position.y,
      position.z - anchor.position.z)
  else
    switch.fromOffset:set(position)
  end
end

function GROUP.startHeroSwitch(fromHero, toHero, position, direction, fov)
  local switch = GROUP.switch
  switch.active = true
  switch.time = 0.0
  switch.duration = T.HERO_SWITCH_TIME -- replaced on the first glide frame from the distance
  switch.grabbed = false
  switch.fromHero = fromHero
  switch.toHero = toHero
  switch.phase = 1
  switch.glide = 0.0
  GROUP.anchorSwitchStart(fromHero, position)
  switch.fromPosition:set(position)
  switch.fromDirection:set(direction)
  switch.lastPosition:set(position)
  switch.lastDirection:set(direction)
  local target = ac.getCar(toHero)
  if target ~= nil then
    local dx, dy, dz = position.x - target.position.x,
      position.y - target.position.y - runtimeConfig.cameraTargetHeightOffset,
      position.z - target.position.z
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length > 0.0001 then
      switch.avoidDirection:set(dx / length, dy / length, dz / length)
    else
      switch.avoidDirection:set(0, 0, -1)
    end
  end
  switch.fromFov = fov
  switch.lastFov = fov
  GROUP.resetHeroMid()
end

---The user took the camera during a glide: drop the old hero's pose and land on the user's pose
---within HERO_SWITCH_GRAB_TIME, starting from what was on screen (now riding with the new hero).
function GROUP.grabHeroSwitch()
  local switch = GROUP.switch
  if not switch.active or switch.grabbed then return end
  switch.grabbed = true
  switch.time = 0.0
  switch.duration = T.HERO_SWITCH_GRAB_TIME
  GROUP.anchorSwitchStart(switch.toHero, switch.lastPosition)
  switch.fromDirection:set(switch.lastDirection)
  switch.fromFov = switch.lastFov
end

---Orbit centre of a car: the point the camera orbits, at the aim height.
---@return number?, number?, number?
function GROUP.switchOrbitCentre(carIndex)
  local c = carIndex >= 0 and ac.getCar(carIndex) or nil
  if c == nil then return nil end
  return c.position.x, c.position.y + runtimeConfig.cameraTargetHeightOffset, c.position.z
end

function GROUP.applyHeroSwitch(dt, aspect, desiredFov)
  local switch = GROUP.switch
  if not switch.active then return desiredFov end
  local desiredX, desiredY, desiredZ = finalCameraPosition.x, finalCameraPosition.y, finalCameraPosition.z
  local desiredDX, desiredDY, desiredDZ = finalDirection.x, finalDirection.y, finalDirection.z

  -- Start orbit: rides with its car (the old hero; the new one after a grab).
  local anchor = switch.fromCar >= 0 and ac.getCar(switch.fromCar) or nil
  if anchor ~= nil then
    switch.fromPosition:set(anchor.position.x + switch.fromOffset.x, anchor.position.y + switch.fromOffset.y,
      anchor.position.z + switch.fromOffset.z)
  end
  local fx, fy, fz = GROUP.switchOrbitCentre(switch.fromCar)
  local tx, ty, tz = GROUP.switchOrbitCentre(GROUP.hero)

  -- The duration is fixed on the first frame from how far apart the two orbit points are.
  if switch.time == 0.0 and not switch.grabbed then
    local gap = math.sqrt((desiredX - switch.fromPosition.x) ^ 2 + (desiredY - switch.fromPosition.y) ^ 2
      + (desiredZ - switch.fromPosition.z) ^ 2)
    switch.duration = math.clamp(T.HERO_SWITCH_TIME_PER_SQRT_M * math.sqrt(gap),
      T.HERO_SWITCH_MIN_TIME, T.HERO_SWITCH_TIME)
  end
  switch.time = switch.time + math.max(dt, 0)
  local t = math.clamp(switch.time / math.max(switch.duration, 0.001), 0.0, 1.0)
  local blend = t * t * (3.0 - 2.0 * t) -- ease in, ease out
  switch.phase = 1
  switch.glide = blend

  local px, py, pz
  if fx ~= nil and tx ~= nil then
    -- Lerp between the two orbits: the centre moves from the old car to the new one while yaw,
    -- pitch and radius around it ease from the start orbit to the target orbit.
    local ax, ay, az = switch.fromPosition.x - fx, switch.fromPosition.y - fy, switch.fromPosition.z - fz
    local bx, by, bz = desiredX - tx, desiredY - ty, desiredZ - tz
    local ra = math.max(math.sqrt(ax * ax + ay * ay + az * az), 1e-4)
    local rb = math.max(math.sqrt(bx * bx + by * by + bz * bz), 1e-4)
    local yawA, yawB = math.atan2(ax, az), math.atan2(bx, bz)
    local pitchA, pitchB = math.asin(math.clamp(ay / ra, -1, 1)), math.asin(math.clamp(by / rb, -1, 1))
    local dyaw = (yawB - yawA + math.pi) % (2 * math.pi) - math.pi -- shortest way round
    local yaw = yawA + dyaw * blend
    local pitch = pitchA + (pitchB - pitchA) * blend
    local radius = ra + (rb - ra) * blend
    local cx, cy, cz = fx + (tx - fx) * blend, fy + (ty - fy) * blend, fz + (tz - fz) * blend
    local cp = math.cos(pitch)
    px, py, pz = cx + math.sin(yaw) * cp * radius, cy + math.sin(pitch) * radius, cz + math.cos(yaw) * cp * radius
  else
    px = switch.fromPosition.x + (desiredX - switch.fromPosition.x) * blend
    py = switch.fromPosition.y + (desiredY - switch.fromPosition.y) * blend
    pz = switch.fromPosition.z + (desiredZ - switch.fromPosition.z) * blend
  end
  -- The minimum radius around the new Hero car still holds mid-glide. Collision runs after.
  if tx ~= nil then
    local dx, dy, dz = px - tx, py - ty, pz - tz
    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    local minimum = math.max(runtimeConfig.collisionMinDistance, 3.0)
    if distance < minimum then
      px, py, pz = tx + switch.avoidDirection.x * minimum,
        ty + switch.avoidDirection.y * minimum,
        tz + switch.avoidDirection.z * minimum
    end
  end

  local dx = switch.fromDirection.x + (desiredDX - switch.fromDirection.x) * blend
  local dy = switch.fromDirection.y + (desiredDY - switch.fromDirection.y) * blend
  local dz = switch.fromDirection.z + (desiredDZ - switch.fromDirection.z) * blend
  local length = math.sqrt(dx * dx + dy * dy + dz * dz)
  if length > 0.0001 then dx, dy, dz = dx / length, dy / length, dz / length end

  local fov = math.max(10.0, switch.fromFov + (desiredFov - switch.fromFov) * blend)

  finalCameraPosition:set(px, py, pz)
  finalDirection:set(dx, dy, dz)
  baseDirection:set(finalDirection)
  -- The Hero window's pull on the new hero fades in with the glide: at full strength on the first
  -- frame it snapped the aim before the glide had moved. Exact solving resumes after the switch.
  GROUP.clampHeroCenter(fov, aspect)
  dx = dx + (baseDirection.x - dx) * blend
  dy = dy + (baseDirection.y - dy) * blend
  dz = dz + (baseDirection.z - dz) * blend
  length = math.sqrt(dx * dx + dy * dy + dz * dz)
  if length > 0.0001 then dx, dy, dz = dx / length, dy / length, dz / length end
  baseDirection:set(dx, dy, dz)
  finalDirection:set(baseDirection)
  switch.lastPosition:set(finalCameraPosition)
  switch.lastDirection:set(finalDirection)
  switch.lastFov = fov
  if t >= 1.0 then
    switch.active = false
    switch.phase = 2
    switch.glide = 1.0
  end
  return fov
end

-- Re-applies the persisted aim offset after a distance-only move. Context may move the camera
-- back, but it must not run the composer again and feed lens/distance changes into the angle.
function GROUP.applyAimOffset()
  if GROUP.aimX == 0.0 and GROUP.aimY == 0.0 then return end
  local framing = GROUP.framing
  local aimR, aimU = GROUP.aimR, GROUP.aimU
  framing.basisInto(baseDirection, WORLD_UP, GROUP_HAND, aimR, aimU)
  local shifted = framing.shiftInto(baseDirection, aimR, aimU, GROUP.aimX, GROUP.aimY, GROUP.shifted)
  baseDirection:set(shifted.x, shifted.y, shifted.z)
end

-- Projected hero height for a concrete camera pose, used by the optional fixed-scale guard.
---@param fovDeg number
---@param aspect number
---@param rendered boolean? @use the final rendered direction after collision
---@return number
function GROUP.heroHeight(fovDeg, aspect, rendered)
  local framing = GROUP.framing
  local direction = rendered and finalDirection or baseDirection
  local basisR, basisU = GROUP.basisR, GROUP.basisU
  framing.basisInto(direction, WORLD_UP, GROUP_HAND, basisR, basisU)
  local tv = math.tan(math.rad(fovDeg) * 0.5)
  local minY, maxY = 1e9, -1e9
  for i = 1, GROUP.CORNERS do
    local nx, ny, z = framing.ndcBasis(
      finalCameraPosition, direction, basisR, basisU, tv, aspect, GROUP.corners[1][i]
    )
    if z < 0.1 or math.abs(nx) >= 3.999999 or math.abs(ny) >= 3.999999 then return 0.0 end
    minY = math.min(minY, ny)
    maxY = math.max(maxY, ny)
  end
  return maxY >= minY and maxY - minY or 0.0
end

function GROUP.placeAndMeasureHero(targetPos, baseDistance, heightOffset, aspect, baseFov)
  GROUP.place(targetPos, baseDistance + GROUP.distanceExtra + GROUP.scaleDistanceExtra, heightOffset)
  GROUP.applyAimOffset()
  GROUP.clampHeroCenter(baseFov + GROUP.fovExtra, aspect)
  return GROUP.heroHeight(baseFov + GROUP.fovExtra, aspect)
end

-- Keeps the protected hero size by trading distance against aim/context changes. Context FOV
-- is authoritative: narrowing it here to protect scale made the group lens and scale solver
-- alternate every frame. Cancel context distance first, then use a signed scale trim.
function GROUP.fitHeroScale(targetPos, baseDistance, heightOffset, aspect, baseFov)
  if not runtimeConfig.collisionKeepSubjectSize or not GROUP.heroScaleValid then
    GROUP.clampHeroCenter(baseFov + GROUP.fovExtra, aspect)
    return baseFov + GROUP.fovExtra
  end
  local minDistance = math.min(CAMERA_DISTANCE_MIN, baseDistance)
  local scaleTravel = baseDistance * 0.25
  local totalDistance = baseDistance + GROUP.distanceExtra + GROUP.scaleDistanceExtra
  local atDistanceBound = totalDistance <= minDistance + 0.001
    or totalDistance >= CAMERA_DISTANCE_MAX - 0.001
    or math.abs(GROUP.scaleDistanceExtra) >= scaleTravel - 0.001
  if not atDistanceBound then GROUP.scaleFovExtraLimit = math.huge end
  for attempt = 1, 12 do
    local height = GROUP.placeAndMeasureHero(targetPos, baseDistance, heightOffset, aspect, baseFov)
    -- Solve to the exact Hero scale; the trim rate limits in GROUP.step pace the approach.
    if math.abs(height - GROUP.heroScaleRef) <= GROUP.heroScaleRef * 0.00001 then
      return baseFov + GROUP.fovExtra
    end
    if height <= 0.0001 then break end
    local currentDistance = baseDistance + GROUP.distanceExtra + GROUP.scaleDistanceExtra
    local desiredDistance = currentDistance * height / GROUP.heroScaleRef
    if desiredDistance < currentDistance and GROUP.distanceExtra > 0.0001 then
      local positiveScale = math.max(GROUP.scaleDistanceExtra, 0.0)
      GROUP.distanceExtra = math.clamp(
        desiredDistance - baseDistance - positiveScale, 0.0, GROUP.distanceExtra
      )
    end
    local minAllowedDistance = math.max(
      minDistance, baseDistance + GROUP.distanceExtra - scaleTravel
    )
    local maxAllowedDistance = math.min(
      CAMERA_DISTANCE_MAX, baseDistance + GROUP.distanceExtra + scaleTravel
    )
    GROUP.scaleDistanceExtra = math.clamp(
      desiredDistance - baseDistance - GROUP.distanceExtra,
      minAllowedDistance - baseDistance - GROUP.distanceExtra,
      maxAllowedDistance - baseDistance - GROUP.distanceExtra
    )
    if (height < GROUP.heroScaleRef and desiredDistance < minAllowedDistance)
        or (height > GROUP.heroScaleRef and desiredDistance > maxAllowedDistance) then
      -- Distance has reached its safety/range bound. Narrow or widen the lens once, then publish
      -- the cap so next frame's context controller cannot immediately undo it.
      local boundedHeight = GROUP.placeAndMeasureHero(targetPos, baseDistance, heightOffset, aspect, baseFov)
      if boundedHeight > 0.0001 and GROUP.fovExtra > 0.0001 then
        local currentFov = baseFov + GROUP.fovExtra
        local desiredFov = 2 * math.deg(math.atan(
          math.tan(math.rad(currentFov) * 0.5) * boundedHeight / GROUP.heroScaleRef
        ))
        if boundedHeight < GROUP.heroScaleRef then
          GROUP.fovExtra = math.clamp(desiredFov - baseFov, 0.0, GROUP.fovExtra)
        else
          GROUP.fovExtra = math.max(GROUP.fovExtra, desiredFov - baseFov)
        end
        GROUP.scaleFovExtraLimit = GROUP.fovExtra
      end
    end
  end
  return baseFov + GROUP.fovExtra
end

function GROUP.heroShift(current, target)
  local denominator = 1.0 + target * current
  if math.abs(denominator) < 0.000001 then return 0.0 end
  return (current - target) / denominator
end

function GROUP.heroZone()
  local framing = GROUP.framing
  local halfX = math.clamp(runtimeConfig.groupHeroZone * runtimeConfig.groupHeroScaleX, 0.0, 1.0)
  local halfY = math.clamp(runtimeConfig.groupHeroZone * runtimeConfig.groupHeroScaleY, 0.0, 1.0)
  local centreX, nestedHalfX = framing.nest(runtimeConfig.groupHeroOffsetX, halfX, 0.0, 1.0)
  local centreY, nestedHalfY = framing.nest(runtimeConfig.groupHeroOffsetY, halfY, 0.0, 1.0)
  return centreX, nestedHalfX, centreY, nestedHalfY
end

-- Collision owns position; this directional clamp keeps the projected hero-box centre inside the
-- single hero window. It never moves the camera, so it cannot undo a wall pull-in or ground lift.
function GROUP.clampHeroCenter(fovDeg, aspect, direction, sprung)
  direction = direction or baseDirection
  local framing = GROUP.framing
  local heroCX, heroHalfX, heroCY, heroHalfY = GROUP.heroZone()
  local tv = math.tan(math.rad(fovDeg) * 0.5)
  local th = tv * aspect
  local basisR, basisU = GROUP.basisR, GROUP.basisU
  local cx, cy, cz = 0.0, 0.0, 0.0
  for i = 1, GROUP.CORNERS do
    local corner = GROUP.corners[1][i]
    cx, cy, cz = cx + corner.x, cy + corner.y, cz + corner.z
  end
  cx, cy, cz = cx / GROUP.CORNERS, cy / GROUP.CORNERS, cz / GROUP.CORNERS
  GROUP.heroCenter:set(cx, cy, cz)
  for _ = 1, 12 do
    framing.basisInto(direction, WORLD_UP, GROUP_HAND, basisR, basisU)
    local minX, minY, maxX, maxY, visible = framing.unionNdcBasis(
      finalCameraPosition, direction, basisR, basisU, tv, aspect, GROUP.corners[1]
    )
    if visible then
      -- Constrain the midpoint of the projected 2D box, not the projection of its world-space
      -- centre. Perspective makes those different for close or off-axis cars.
      local nx, ny = (minX + maxX) * 0.5, (minY + maxY) * 0.5
      local targetX = math.clamp(nx, heroCX - heroHalfX, heroCX + heroHalfX)
      local targetY = math.clamp(ny, heroCY - heroHalfY, heroCY + heroHalfY)
      -- The aim pass holds each engaged or easing axis at its sprung midpoint (within the
      -- window margin); an absolute target cannot compound over the iterations.
      if sprung then
        if GROUP.heroMidActiveX then targetX = GROUP.heroMidX end
        if GROUP.heroMidActiveY then targetY = GROUP.heroMidY end
      end
      local moveX = GROUP.heroShift(nx * th, targetX * th)
      local moveY = GROUP.heroShift(ny * tv, targetY * tv)
      if math.abs(moveX) + math.abs(moveY) < 0.0000001 then return end
      local shifted = framing.shiftInto(direction, basisR, basisU, moveX, moveY, GROUP.shifted)
      direction:set(shifted.x, shifted.y, shifted.z)
    else
      local dx, dy, dz = cx - finalCameraPosition.x, cy - finalCameraPosition.y, cz - finalCameraPosition.z
      local length = math.sqrt(dx * dx + dy * dy + dz * dz)
      if length > 0.0001 then direction:set(dx / length, dy / length, dz / length) end
    end
  end
end

-- Once per frame after the aim spring: the Hero window's pull on the Hero box midpoint (windowed
-- minus real) is sprung with the aim stiffness, so the clamp engages and releases smoothly and
-- does nothing while the car sits inside. Snaps when the real midpoint is outside the window by
-- more than its margin.
function GROUP.stepHeroMid(fovDeg, aspect, h)
  if GROUP.switch.active then GROUP.resetHeroMid() return end
  local framing = GROUP.framing
  local basisR, basisU = GROUP.basisR, GROUP.basisU
  framing.basisInto(baseDirection, WORLD_UP, GROUP_HAND, basisR, basisU)
  local tv = math.tan(math.rad(fovDeg) * 0.5)
  local minX, minY, maxX, maxY, visible = framing.unionNdcBasis(
    finalCameraPosition, baseDirection, basisR, basisU, tv, aspect, GROUP.corners[1]
  )
  if not visible then GROUP.resetHeroMid() return end
  local rx, ry = (minX + maxX) * 0.5, (minY + maxY) * 0.5
  local heroCX, heroHalfX, heroCY, heroHalfY = GROUP.heroZone()
  local tx = math.clamp(rx, heroCX - heroHalfX, heroCX + heroHalfX)
  local ty = math.clamp(ry, heroCY - heroHalfY, heroCY + heroHalfY)
  local margin = runtimeConfig.groupHardMargin
  local pullX, pullY = tx - rx, ty - ry
  if not GROUP.heroMidValid or math.abs(pullX) > margin or math.abs(pullY) > margin then
    -- Snapped: carry the pull's own rate, so easing resumes without a speed step.
    if GROUP.heroMidValid and h > 0.0 then
      GROUP.heroMidVX, GROUP.heroMidVY = (pullX - GROUP.heroPullX) / h, (pullY - GROUP.heroPullY) / h
    else
      GROUP.heroMidVX, GROUP.heroMidVY = 0.0, 0.0
    end
    GROUP.heroPullX, GROUP.heroPullY = pullX, pullY
    GROUP.heroMidValid = true
  else
    if GROUP.membershipChanged then GROUP.heroMidVX, GROUP.heroMidVY = 0.0, 0.0 end
    local omega = 2.0 / math.max(runtimeConfig.groupAimDamping, 0.001)
    local decay = math.exp(-omega * h)
    local errorX, errorY = GROUP.heroPullX - pullX, GROUP.heroPullY - pullY
    local springX = GROUP.heroMidVX + omega * errorX
    local springY = GROUP.heroMidVY + omega * errorY
    GROUP.heroPullX = pullX + (errorX + springX * h) * decay
    GROUP.heroPullY = pullY + (errorY + springY * h) * decay
    GROUP.heroMidVX = (GROUP.heroMidVX - omega * springX * h) * decay
    GROUP.heroMidVY = (GROUP.heroMidVY - omega * springY * h) * decay
  end
  GROUP.heroMidX = math.clamp(rx + GROUP.heroPullX, -1.0, 1.0)
  GROUP.heroMidY = math.clamp(ry + GROUP.heroPullY, -1.0, 1.0)
  GROUP.heroMidActiveX = pullX ~= 0.0 or math.abs(GROUP.heroPullX) > 0.000001
  GROUP.heroMidActiveY = pullY ~= 0.0 or math.abs(GROUP.heroPullY) > 0.000001
end

-- Exact solo/group centering with one critically damped tangent-space stage. The hard hero
-- window is applied after filtering so it cannot contaminate the stored centroid demand.
---@param fovDeg number
---@param aspect number
---@param dt number
function GROUP.aim(fovDeg, aspect, dt)
  local framing = GROUP.framing
  local unaimed = GROUP.unaimed
  unaimed:set(baseDirection)
  local aimR, aimU = GROUP.aimR, GROUP.aimU
  framing.basisInto(unaimed, WORLD_UP, GROUP_HAND, aimR, aimU)
  local vx, vy, vz, weightSum = 0.0, 0.0, 0.0, 0.0
  for slot = 1, GROUP.kept do
    local tc = GROUP.targetCars[slot]
    if tc.aabbWeight > 0.001 then
      vx, vy, vz = vx + tc.v.x * tc.w, vy + tc.v.y * tc.w, vz + tc.v.z * tc.w
      weightSum = weightSum + tc.w
    end
  end
  if weightSum > 0.0001 then
    GROUP.velocity:set(vx / weightSum, vy / weightSum, vz / weightSum)
  else
    GROUP.velocity:set(0, 0, 0)
  end
  GROUP.baseTarget:set(GROUP.aimTarget)
  GROUP.leadWeight = math.clamp(weightSum - 1.0, 0.0, 1.0)
  GROUP.projectedSpeed = 0.0
  GROUP.leadDeadband = 0.0
  GROUP.leadGate = GROUP.kept == 0 and 1 or 0
  GROUP.leadDegrees = 0.0
  GROUP.leadX, GROUP.leadY = 0.0, 0.0
  if not GROUP.project(fovDeg, aspect) then
    GROUP.aimVX, GROUP.aimVY = 0.0, 0.0
    return
  end

  local tv = math.tan(math.rad(fovDeg) * 0.5)
  local th = tv * aspect
  local txn, tyn, tz = framing.ndcBasis(
    finalCameraPosition, unaimed, aimR, aimU, tv, aspect, GROUP.aimTarget
  )
  if tz < 0.1 then
    GROUP.leadGate = 2
    GROUP.aimVX, GROUP.aimVY = 0.0, 0.0
    local shifted = framing.shiftInto(unaimed, aimR, aimU, GROUP.aimX, GROUP.aimY, GROUP.shifted)
    baseDirection:set(shifted.x, shifted.y, shifted.z)
    GROUP.clampHeroCenter(fovDeg, aspect)
    return
  end

  local h = math.clamp(dt, 0.0, 0.1)
  if h <= 0.0 then
    GROUP.leadGate = 3
    local shifted = framing.shiftInto(unaimed, aimR, aimU, GROUP.aimX, GROUP.aimY, GROUP.shifted)
    baseDirection:set(shifted.x, shifted.y, shifted.z)
    GROUP.clampHeroCenter(fovDeg, aspect)
    return
  end

  local leadX, leadY = 0.0, 0.0
  local velocitySpeed = math.sqrt(
    GROUP.velocity.x * GROUP.velocity.x + GROUP.velocity.y * GROUP.velocity.y
      + GROUP.velocity.z * GROUP.velocity.z
  )
  local projectedVX = GROUP.velocity.x * aimR.x + GROUP.velocity.y * aimR.y + GROUP.velocity.z * aimR.z
  local projectedVY = GROUP.velocity.x * aimU.x + GROUP.velocity.y * aimU.y + GROUP.velocity.z * aimU.z
  local projectedSpeed = math.sqrt(projectedVX * projectedVX + projectedVY * projectedVY)
  local leadDeadband = math.max(0.05, velocitySpeed * 0.02)
  GROUP.projectedSpeed = projectedSpeed
  GROUP.leadDeadband = leadDeadband
  if GROUP.n <= 1 then
    GROUP.leadGate = 4
  elseif weightSum <= 1.0001 then
    GROUP.leadGate = 5
  elseif diagnostics.replayHold then
    GROUP.leadGate = 6
  elseif projectedSpeed <= leadDeadband then
    GROUP.leadGate = 7
  else
    GROUP.leadGate = 0
    GROUP.leadDegrees = runtimeConfig.groupLookahead * GROUP.leadWeight
    leadX, leadY = framing.lookaheadTangent(projectedVX, projectedVY, fovDeg, aspect, GROUP.leadDegrees)
    GROUP.leadX, GROUP.leadY = leadX, leadY
    GROUP.aimTarget:set(
      GROUP.aimTarget.x + (aimR.x * leadX + aimU.x * leadY) * tz,
      GROUP.aimTarget.y + (aimR.y * leadX + aimU.y * leadY) * tz,
      GROUP.aimTarget.z + (aimR.z * leadX + aimU.z * leadY) * tz
    )
  end
  local targetX = math.clamp(txn * th + leadX, -4.0, 4.0)
  local targetY = math.clamp(tyn * tv + leadY, -4.0, 4.0)
  if GROUP.membershipChanged or diagnostics.replayHold then
    GROUP.aimVX, GROUP.aimVY = 0.0, 0.0
  end
  local omega = 2.0 / math.max(runtimeConfig.groupAimDamping, 0.001)
  local decay = math.exp(-omega * h)
  local errorX, errorY = GROUP.aimX - targetX, GROUP.aimY - targetY
  local springX = GROUP.aimVX + omega * errorX
  local springY = GROUP.aimVY + omega * errorY
  local proposedX = targetX + (errorX + springX * h) * decay
  local proposedY = targetY + (errorY + springY * h) * decay
  local velocityX = (GROUP.aimVX - omega * springX * h) * decay
  local velocityY = (GROUP.aimVY - omega * springY * h) * decay

  local oldX, oldY = GROUP.aimX, GROUP.aimY
  local budget = GROUP.aimBudget
  local offsetX, offsetY, moved = framing.stepToward(oldX, oldY, proposedX, proposedY, budget)
  local requested = math.sqrt((proposedX - oldX) ^ 2 + (proposedY - oldY) ^ 2)
  if moved < requested - 0.0000001 then
    velocityX = (offsetX - oldX) / h
    velocityY = (offsetY - oldY) / h
  end
  if math.abs(offsetX - targetX) + math.abs(offsetY - targetY) < 0.000001
      and math.abs(velocityX) + math.abs(velocityY) < 0.00001 then
    offsetX, offsetY = targetX, targetY
    velocityX, velocityY = 0.0, 0.0
  end
  GROUP.aimX, GROUP.aimY = offsetX, offsetY
  GROUP.aimVX, GROUP.aimVY = velocityX, velocityY
  GROUP.aimBudget = budget - moved
  local shifted = framing.shiftInto(unaimed, aimR, aimU, offsetX, offsetY, GROUP.shifted)
  baseDirection:set(shifted.x, shifted.y, shifted.z)
  GROUP.stepHeroMid(fovDeg, aspect, h)
  GROUP.clampHeroCenter(fovDeg, aspect, nil, GROUP.heroMidValid)
end

-- Runs the group after baseCameraPosition/baseDirection (already tilted) and before collision.
-- Returns the lens angle and distance the rest of the frame should use.
---@param dt number
---@param frameDt number -- dt clamped against long frames, update()'s clamp
---@param targetPos vec3
---@param aspect number
---@param baseFov number
---@param baseDistance number
---@param heightOffset number
---@return number fov
---@return number distance
function GROUP.step(dt, frameDt, targetPos, aspect, baseFov, baseDistance, heightOffset)
  GROUP.active = false
  -- One path for any number of cars. `groupEnabled` only decides whether other cars may join
  -- (see GROUP.build); with none counted the hero is framed by the group's own composition.
  if not GROUP.build(dt, baseFov, aspect, frameDt) then
    GROUP.off(targetPos) -- no hero car: drop the damping state once
    return baseFov, baseDistance
  end
  GROUP.wasEnabled = true
  local framing = GROUP.framing
  local stepDt = math.max(dt, 0)
  -- Snapshot before collision clearance clamps the requested extras. The final limiter below
  -- must bound those state changes too; collision still owns the rendered position afterward.
  local previousDistanceExtra = GROUP.distanceExtra
  local previousScaleDistance = GROUP.scaleDistanceExtra
  -- The user-only orbit pose, after mandatory hero-zone containment, is the scale reference.
  -- Measuring before that correction compared two different valid framings.
  GROUP.project(baseFov, aspect)
  GROUP.clampHeroCenter(baseFov, aspect)
  GROUP.heroScaleRef = GROUP.heroHeight(baseFov, aspect)
  GROUP.heroScaleValid = GROUP.heroScaleRef > 0.0001
  -- Collision wins over the group's distance extension. While a wall pulls the camera in, the
  -- group may not sit farther out than the wall leaves clear, and any extension it already had is
  -- cut to that limit too: otherwise the group would hold its extra distance and spring back out
  -- into the wall the moment the hit cleared.
  local collisionExtraLimit = math.huge
  if collisionPullIn > 0.001 then
    -- The collision answer is measured from the target to the camera, including the dynamic
    -- height offset; take that back out so the limit is in orbit-distance units.
    local clearDistance = math.max(
      collisionLastDesiredDistance - collisionPullIn - math.max(heightOffset, 0.0), 0.0
    )
    collisionExtraLimit = math.max(clearDistance - baseDistance, 0.0)
    if GROUP.distanceExtra > collisionExtraLimit then
      GROUP.distanceExtra = collisionExtraLimit
    end
    local scaleExtraLimit = math.max(0.0, collisionExtraLimit - GROUP.distanceExtra)
    if GROUP.scaleDistanceExtra > scaleExtraLimit then
      GROUP.scaleDistanceExtra = scaleExtraLimit
    end
  end
  GROUP.active = true

  -- Engage ramp. The aim's rate cap is in tangent units, which at a narrow lens is several degrees
  -- of frame movement a frame, so the first frame of a group used to spend the whole cap in one
  -- step and settle over the next three. Ramp the cap up on the aim's own damping instead: the
  -- frame eases into the group's framing instead of taking the cap at once.
  GROUP.engage = framing.smooth(
    GROUP.engage, 1.0, stepDt, math.max(runtimeConfig.groupAimDamping, 1e-3)
  )

  local safe = math.max(runtimeConfig.groupSafeFrame, 0.01)
  local cap = math.max(math.min(runtimeConfig.groupFovSoftMax, GROUP.FOV_MAX), baseFov)
  local currentFov = math.clamp(baseFov + GROUP.fovExtra, baseFov, cap)

  -- This frame's whole aim budget, in tangent units. The aim offset cannot move faster than this,
  -- however large the exact-centering demand is. On the clamped frame
  -- length like every other eased quantity: a 1 s frame (alt-tab, replay seek) would otherwise
  -- swing the aim the full 1.2.
  GROUP.aimBudget = frameDt * T.AIM_MAX_RATE * GROUP.engage
  -- Group centroid plus the user's aim-point offset; a solo hero uses its non-rotating position.
  GROUP.aimTarget:set(GROUP.target)
  if GROUP.weightSum > 1.0001 then
    GROUP.aimTarget.y = GROUP.target.y + runtimeConfig.cameraTargetHeightOffset
  end

  -- Start from the camera the last frame used, so aim and size are measured consistently.
  local appliedDistance = math.min(baseDistance + GROUP.distanceExtra + GROUP.scaleDistanceExtra, CAMERA_DISTANCE_MAX)
  if appliedDistance > baseDistance + 0.0001 then
    GROUP.place(targetPos, appliedDistance, heightOffset)
  end
  GROUP.aim(currentFov, aspect, frameDt)

  -- Lens first: widen towards fov * share / safe, damped, until the group fits or the soft max.
  local previousFovExtra = GROUP.fovExtra
  local share = 0.0
  if GROUP.project(currentFov, aspect) then
    share = framing.frameShare(GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY)
  end
  local targetExtra = 0.0
  if share > safe then
    -- tan(fov/2) form; revert to `currentFov * share / safe` if it misbehaves (GitHub issue #377).
    local want = math.min(2 * math.deg(math.atan(math.tan(math.rad(currentFov) * 0.5) * share / safe)), cap)
    if want > baseFov then targetExtra = want - baseFov end
  elseif GROUP.fovExtra > 0.0001 and share > safe * T.FOV_RELEASE then
    -- Hold the widened lens while the group still fills most of the frame. Without this the lens
    -- springs back as soon as the AABB just fits, which no longer fits at the narrower angle, so
    -- the group bounces between wide and narrow whenever a car sits near the edge.
    targetExtra = currentFov - baseFov
  end
  -- The lens and distance extensions exist to fit the *other* cars of the group. The hero is
  -- always framed by the user's own lens and distance, exactly as the camera did before group
  -- framing existed: with no other car there is nothing to fit, so neither controller runs. Left
  -- ungated, a lone car's projected box drove the lens on its own (the 16:50 recording pumps
  -- 12.8 -> 37.5 deg and back with the car parked at 17.8 m, because the projected size grows as
  -- the car nears the frame edge, which widens the lens, which moves it back in).
  local extraCars = math.clamp(GROUP.framingWeightSum - 1.0, 0.0, 1.0)
  targetExtra = targetExtra * extraCars
  if runtimeConfig.collisionKeepSubjectSize then
    targetExtra = math.min(targetExtra, GROUP.scaleFovExtraLimit)
  end
  GROUP.fovTarget = baseFov + targetExtra
  local nextExtra = math.clamp(
    framing.smooth(GROUP.fovExtra, targetExtra, stepDt, runtimeConfig.groupFovDamping),
    0.0,
    cap - baseFov
  )
  -- A long frame must not snap the lens in: cap how fast it narrows.
  local maxFall = stepDt * T.FOV_FALL_RATE
  if nextExtra < GROUP.fovExtra - maxFall then
    nextExtra = math.max(GROUP.fovExtra - maxFall, 0.0)
  end
  nextExtra = math.min(nextExtra, math.max(cap - baseFov, 0.0)) -- the limiter must not lift it past the cap
  GROUP.fovExtra = nextExtra
  if GROUP.fovExtra < 0.0001 then GROUP.fovExtra = 0.0 end
  local effectiveFov = baseFov + GROUP.fovExtra

  -- Distance only once the lens is at the soft max, with hysteresis so it does not hunt.
  -- Collision wins: the target is clamped to the distance the collision leaves clear.
  local wantDistance = false
  local effectiveShare = share
  if effectiveFov >= cap - 0.05 and GROUP.project(effectiveFov, aspect) then
    effectiveShare = framing.frameShare(GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY)
    if GROUP.distanceHeld then
      -- Hold across the whole band. Releasing at `safe` puts the controller on its own release
      -- threshold: at equilibrium the share sits exactly at `safe`, flicks to "release", the
      -- distance springs back in, the share rises and it engages again — a visible zoom cycle.
      wantDistance = effectiveShare > safe - runtimeConfig.groupHysteresis
    else
      wantDistance = effectiveShare > safe + runtimeConfig.groupHysteresis
    end
  end
  GROUP.distanceHeld = wantDistance
  local distanceTarget = 0.0
  if wantDistance then
    distanceTarget = math.min((baseDistance + GROUP.distanceExtra) * effectiveShare / safe, CAMERA_DISTANCE_MAX)
      - baseDistance
    if distanceTarget < 0.0 then distanceTarget = 0.0 end
  end
  -- The collision limit also caps the target: never ask for more distance than the wall leaves
  -- clear. Releasing (moving in) is always allowed.
  if distanceTarget > collisionExtraLimit then distanceTarget = collisionExtraLimit end
  distanceTarget = distanceTarget * extraCars
  local maxExtra = math.min(
    math.max(CAMERA_DISTANCE_MAX - baseDistance, 0.0),
    baseDistance * 0.75
  )
  local nextExtra = math.clamp(
    framing.smooth(GROUP.distanceExtra, distanceTarget, stepDt, runtimeConfig.groupDistanceDamping),
    0.0,
    maxExtra
  )
  -- Ease the distance in. A car crossing the frame edge drops the measured share for a frame, and
  -- without this the distance would snap in and then pump back out.
  local maxFall = stepDt * T.DISTANCE_FALL_RATE
  if nextExtra < GROUP.distanceExtra - maxFall then
    nextExtra = math.max(GROUP.distanceExtra - maxFall, 0.0)
  end
  -- Same going out: a target jump must not kick the camera back in one frame.
  local maxRise = stepDt * T.DISTANCE_RISE_RATE
  if nextExtra > GROUP.distanceExtra + maxRise then
    nextExtra = GROUP.distanceExtra + maxRise
  end
  nextExtra = math.min(nextExtra, maxExtra) -- the fall limiter must not lift it past maxExtra
  GROUP.distanceExtra = nextExtra
  if GROUP.distanceExtra < 0.0001 then GROUP.distanceExtra = 0.0 end
  if GROUP.distanceExtra > 0.0 then
    -- Move back along the same orbit without re-composing the angle from the new context.
    GROUP.place(targetPos, baseDistance + GROUP.distanceExtra + GROUP.scaleDistanceExtra, heightOffset)
    GROUP.applyAimOffset()
  elseif appliedDistance > baseDistance + 0.0001 then
    -- The extra decayed away this frame: back to the base orbit, same composed angle.
    GROUP.place(targetPos, baseDistance, heightOffset)
    GROUP.applyAimOffset()
  end
  -- Context is optional, but it cannot buy extra cars by pushing the hero out of its hard zone
  -- or resizing it when the keep-size guard is active.
  GROUP.fovBeforeScale = effectiveFov
  effectiveFov = GROUP.fitHeroScale(targetPos, baseDistance, heightOffset, aspect, baseFov)

  -- The scale solver above is allowed to solve its exact target in one pass. Limit only the
  -- applied correction afterwards, so a membership/lens step cannot trade metres for degrees in
  -- one frame. Collision runs later and still owns the final safe position.
  local scaleMaxFall = frameDt * T.SCALE_DISTANCE_FALL_RATE
  local scaleMaxRise = frameDt * T.SCALE_DISTANCE_RISE_RATE
  local limitedScaleDistance = math.clamp(
    GROUP.scaleDistanceExtra,
    previousScaleDistance - scaleMaxFall,
    previousScaleDistance + scaleMaxRise
  )
  local limitedDistanceExtra = math.clamp(
    GROUP.distanceExtra,
    previousDistanceExtra - frameDt * T.DISTANCE_FALL_RATE,
    previousDistanceExtra + frameDt * T.DISTANCE_RISE_RATE
  )
  local fovMaxStep = frameDt * T.FOV_RISE_RATE
  local limitedFovExtra = math.clamp(
    GROUP.fovExtra,
    previousFovExtra - fovMaxStep,
    previousFovExtra + fovMaxStep
  )
  if limitedDistanceExtra ~= GROUP.distanceExtra
      or limitedScaleDistance ~= GROUP.scaleDistanceExtra or limitedFovExtra ~= GROUP.fovExtra then
    GROUP.distanceExtra = limitedDistanceExtra
    GROUP.scaleDistanceExtra = limitedScaleDistance
    GROUP.fovExtra = limitedFovExtra
    effectiveFov = baseFov + GROUP.fovExtra
    GROUP.place(targetPos, baseDistance + GROUP.distanceExtra + GROUP.scaleDistanceExtra, heightOffset)
    GROUP.applyAimOffset()
    GROUP.clampHeroCenter(effectiveFov, aspect)
  end
  GROUP.fovAfterScale = effectiveFov

  if GROUP.project(effectiveFov, aspect) then
    GROUP.share = framing.frameShare(GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY)
  else
    GROUP.share = 0.0
  end
  GROUP.stage = GROUP.distanceExtra > 0.0001 and 3
    or (GROUP.fovExtra > 0.0001 and 2
    or ((GROUP.aimX ~= 0.0 or GROUP.aimY ~= 0.0) and 1 or 0))
  GROUP.fov = effectiveFov
  GROUP.distance = baseDistance + GROUP.distanceExtra + GROUP.scaleDistanceExtra
  return effectiveFov, GROUP.distance
end

---@param keepView boolean? keep the orbit view (yaw, pitch, distance, lens and manual-orbit state)
local function resetCameraState(keepView)
  if not keepView then
    orbitInitialized = false
    cameraOrbitActive = false

    lockCamera = false
    accumulatedManualYawRad = 0.0
    lastAppliedFov = runtimeConfig.cameraFov
  end

  headingReference:set(0, 0, 1)
  lastValidCarHeading:set(0, 0, 1)
  headingInitialized = false
  glanceTransitionActive = false
  glanceTransitionElapsed = 0.0
  glanceMode = 0
  glanceRenderedForward:set(0, 0, 1)
  glanceTransitionStartForward:set(0, 0, 1)

  timeSinceManualRotation = 1000.0
  abovePitchSpeedThreshold = false
  belowPitchThresholdTimer = nil
  dynamicPitchBlend = 0.0
  dynamicPitchVelocity = 0.0

  replayReversed = false
  lastReplayFrame = nil
  replayHoldYawRad = 0.0
  smoothedSpeed = nil
  replayMoveSpeed = nil

  resetCollisionState()
  GROUP.reset()
end

local function updateRearReference()
  rearReferencePoint:set(aabbRearPoint)
end

---@param value number
---@return number
local function clampDistance(value)
  return math.clamp(value, CAMERA_DISTANCE_MIN, CAMERA_DISTANCE_MAX)
end

---@param config OrbitCamConfig
local function applyRuntimeConfig(config)
  if config == nil then return end

  local cameraDistance = config.cameraDistance or runtimeConfig.cameraDistance
  local cameraFov = config.cameraFov or runtimeConfig.cameraFov
  local cameraTargetHeightOffset = config.cameraTargetHeightOffset or runtimeConfig.cameraTargetHeightOffset
  local cameraPitchDeg = config.cameraPitch or lastCameraPitchDeg
  local cameraRelaxation = config.cameraRelaxation or runtimeConfig.cameraRelaxation
  local dynamicFovAtSpeed = config.dynamicFovAtSpeed or runtimeConfig.dynamicFovAtSpeed
  local dynamicPitchAtSpeedDeg = config.dynamicPitchAtSpeed or lastDynamicPitchAtSpeedDeg
  local dynamicHeightAtSpeed = config.dynamicHeightAtSpeed or runtimeConfig.dynamicHeightAtSpeed
  local collisionHandlingMethod = math.clamp(
    math.floor(
      tonumber(config.collisionHandlingMethod)
        or runtimeConfig.collisionHandlingMethod
    ),
    COLLISION.HANDLING_DISABLED,
    COLLISION.HANDLING_SMART_VISUALS
  )
  local disableCollisionWhenRecentered =
    config.disableCollisionWhenRecentered == true
  local collisionKeepSubjectSize = config.collisionKeepSubjectSize ~= false
  runtimeConfig.keepViewOnCarSwitch = config.keepViewOnCarSwitch == true
  runtimeConfig.glanceTransitionDuration = math.clamp(
    tonumber(config.glanceTransitionDuration) or runtimeConfig.glanceTransitionDuration, 0, 1)

  local distanceChanged = math.abs(cameraDistance - runtimeConfig.cameraDistance) > 0.000001
  local fovChanged = math.abs(cameraFov - runtimeConfig.cameraFov) > 0.000001
  local pitchChanged = math.abs(cameraPitchDeg - lastCameraPitchDeg) > 0.000001
  local collisionMaxFov = math.clamp(
    tonumber(config.collisionMaxFov) or runtimeConfig.collisionMaxFov, 30.0, 170.0
  )
  local collisionMaxHitHeight = math.clamp(
    tonumber(config.collisionMaxHitHeight) or runtimeConfig.collisionMaxHitHeight, 0.5, 50.0
  )
  local collisionIgnoreBeyondDistance = math.clamp(
    tonumber(config.collisionIgnoreBeyondDistance) or runtimeConfig.collisionIgnoreBeyondDistance,
    5.0,
    100.0
  )
  local collisionTestTunnels = config.collisionTestTunnels ~= false
  local collisionGroundClearance = math.clamp(
    tonumber(config.collisionGroundClearance) or runtimeConfig.collisionGroundClearance, 0.05, 5.0
  )
  local collisionConfigChanged =
    collisionHandlingMethod ~= runtimeConfig.collisionHandlingMethod
    or disableCollisionWhenRecentered
      ~= runtimeConfig.disableCollisionWhenRecentered
    or collisionKeepSubjectSize ~= runtimeConfig.collisionKeepSubjectSize
    or collisionMaxFov ~= runtimeConfig.collisionMaxFov
    or collisionMaxHitHeight ~= runtimeConfig.collisionMaxHitHeight
    or collisionIgnoreBeyondDistance ~= runtimeConfig.collisionIgnoreBeyondDistance
    or collisionTestTunnels ~= runtimeConfig.collisionTestTunnels
    or collisionGroundClearance ~= runtimeConfig.collisionGroundClearance

  runtimeConfig.cameraDistance = cameraDistance
  runtimeConfig.cameraFov = cameraFov
  runtimeConfig.cameraTargetHeightOffset = cameraTargetHeightOffset
  runtimeConfig.cameraRelaxation = cameraRelaxation
  runtimeConfig.cameraLowSpeedStabilization = config.cameraLowSpeedStabilization ~= false
  runtimeConfig.cameraSlopeFollow = math.clamp(
    tonumber(config.cameraSlopeFollow) or runtimeConfig.cameraSlopeFollow, 0, 1
  )
  runtimeConfig.dynamicFovAtSpeed = dynamicFovAtSpeed
  runtimeConfig.dynamicHeightAtSpeed = dynamicHeightAtSpeed
  runtimeConfig.collisionHandlingMethod = collisionHandlingMethod
  runtimeConfig.disableCollisionWhenRecentered =
    disableCollisionWhenRecentered
  runtimeConfig.collisionKeepSubjectSize = collisionKeepSubjectSize
  runtimeConfig.collisionMaxFov = collisionMaxFov
  runtimeConfig.collisionMinDistance = math.clamp(
    tonumber(config.collisionMinDistance) or runtimeConfig.collisionMinDistance,
    0.1,
    CAMERA_DISTANCE_MAX
  )
  runtimeConfig.collisionMaxHitHeight = collisionMaxHitHeight
  runtimeConfig.collisionIgnoreBeyondDistance = collisionIgnoreBeyondDistance
  runtimeConfig.collisionTestTunnels = collisionTestTunnels
  runtimeConfig.collisionGroundClearance = collisionGroundClearance
  runtimeConfig.groupEnabled = config.groupEnabled == true
  runtimeConfig.groupInnerRadius = math.clamp(
    tonumber(config.groupInnerRadius) or runtimeConfig.groupInnerRadius,
    1.0,
    100.0
  )
  local groupOuterRadius = math.clamp(
    tonumber(config.groupOuterRadius) or runtimeConfig.groupOuterRadius,
    5.0,
    300.0
  )
  runtimeConfig.groupOuterRadius = math.max(groupOuterRadius, runtimeConfig.groupInnerRadius)
  runtimeConfig.groupMaxCars = math.clamp(
    math.floor(tonumber(config.groupMaxCars) or runtimeConfig.groupMaxCars),
    1,
    GROUP.MAX_KEEP
  )
  runtimeConfig.groupLookahead = math.clamp(
    tonumber(config.groupLookahead) or runtimeConfig.groupLookahead, 0.0, 10.0
  )
  runtimeConfig.groupAimDamping = math.clamp(
    tonumber(config.groupAimDamping) or runtimeConfig.groupAimDamping, 0.01, 3.0
  )
  runtimeConfig.groupDeadZone = math.clamp(
    tonumber(config.groupDeadZone) or runtimeConfig.groupDeadZone, 0.0, 0.5
  )
  runtimeConfig.groupSoftZone = math.clamp(
    tonumber(config.groupSoftZone) or runtimeConfig.groupSoftZone, 0.1, 1.0
  )
  runtimeConfig.groupHardMargin = math.clamp(
    tonumber(config.groupHardMargin) or runtimeConfig.groupHardMargin, 0.0, 0.3
  )
  runtimeConfig.groupSafeFrame = math.clamp(
    tonumber(config.groupSafeFrame) or runtimeConfig.groupSafeFrame, 0.4, 1.0
  )
  runtimeConfig.groupFovSoftMax = math.clamp(
    tonumber(config.groupFovSoftMax) or runtimeConfig.groupFovSoftMax, 20.0, 120.0
  )
  runtimeConfig.groupFovDamping = math.clamp(
    tonumber(config.groupFovDamping) or runtimeConfig.groupFovDamping, 0.01, 3.0
  )
  runtimeConfig.groupDistanceDamping = math.clamp(
    tonumber(config.groupDistanceDamping) or runtimeConfig.groupDistanceDamping, 0.01, 3.0
  )
  runtimeConfig.groupHysteresis = math.clamp(
    tonumber(config.groupHysteresis) or runtimeConfig.groupHysteresis, 0.0, 0.2
  )
  runtimeConfig.groupHeroZone = math.clamp(
    tonumber(config.groupHeroZone) or runtimeConfig.groupHeroZone, 0.2, 1.0
  )
  runtimeConfig.groupDeadOffsetX = math.clamp(
    tonumber(config.groupDeadOffsetX) or runtimeConfig.groupDeadOffsetX, -0.5, 0.5
  )
  runtimeConfig.groupDeadOffsetY = math.clamp(
    tonumber(config.groupDeadOffsetY) or runtimeConfig.groupDeadOffsetY, -0.5, 0.5
  )
  runtimeConfig.groupDeadScaleX = math.clamp(
    tonumber(config.groupDeadScaleX) or runtimeConfig.groupDeadScaleX, 0.25, 2.0
  )
  runtimeConfig.groupDeadScaleY = math.clamp(
    tonumber(config.groupDeadScaleY) or runtimeConfig.groupDeadScaleY, 0.25, 2.0
  )
  runtimeConfig.groupSoftOffsetX = math.clamp(
    tonumber(config.groupSoftOffsetX) or runtimeConfig.groupSoftOffsetX, -0.5, 0.5
  )
  runtimeConfig.groupSoftOffsetY = math.clamp(
    tonumber(config.groupSoftOffsetY) or runtimeConfig.groupSoftOffsetY, -0.5, 0.5
  )
  runtimeConfig.groupSoftScaleX = math.clamp(
    tonumber(config.groupSoftScaleX) or runtimeConfig.groupSoftScaleX, 0.25, 2.0
  )
  runtimeConfig.groupSoftScaleY = math.clamp(
    tonumber(config.groupSoftScaleY) or runtimeConfig.groupSoftScaleY, 0.25, 2.0
  )
  runtimeConfig.groupHardOffsetX = math.clamp(
    tonumber(config.groupHardOffsetX) or runtimeConfig.groupHardOffsetX, -0.5, 0.5
  )
  runtimeConfig.groupHardOffsetY = math.clamp(
    tonumber(config.groupHardOffsetY) or runtimeConfig.groupHardOffsetY, -0.5, 0.5
  )
  runtimeConfig.groupHardScaleX = math.clamp(
    tonumber(config.groupHardScaleX) or runtimeConfig.groupHardScaleX, 0.25, 2.0
  )
  runtimeConfig.groupHardScaleY = math.clamp(
    tonumber(config.groupHardScaleY) or runtimeConfig.groupHardScaleY, 0.25, 2.0
  )
  runtimeConfig.groupHeroOffsetX = math.clamp(
    tonumber(config.groupHeroOffsetX) or runtimeConfig.groupHeroOffsetX, -0.5, 0.5
  )
  runtimeConfig.groupHeroOffsetY = math.clamp(
    tonumber(config.groupHeroOffsetY) or runtimeConfig.groupHeroOffsetY, -0.5, 0.5
  )
  runtimeConfig.groupHeroScaleX = math.clamp(
    tonumber(config.groupHeroScaleX) or runtimeConfig.groupHeroScaleX, 0.25, 2.0
  )
  runtimeConfig.groupHeroScaleY = math.clamp(
    tonumber(config.groupHeroScaleY) or runtimeConfig.groupHeroScaleY, 0.25, 2.0
  )
  -- The frame target leaves room for the independent hero window.
  local heroHX = math.min(runtimeConfig.groupHeroZone * runtimeConfig.groupHeroScaleX, 1.0)
  local heroHY = math.min(runtimeConfig.groupHeroZone * runtimeConfig.groupHeroScaleY, 1.0)
  runtimeConfig.groupSafeFrame = math.max(runtimeConfig.groupSafeFrame, heroHX, heroHY)

  if collisionConfigChanged then
    resetCollisionState()
    if not collisionKeepSubjectSize then
      GROUP.scaleDistanceExtra = 0.0
      GROUP.scaleFovExtraLimit = math.huge
    end
  end

  if pitchChanged then
    runtimeConfig.cameraPitchRad = math.clamp(
      math.rad(cameraPitchDeg),
      CAMERA_PITCH_MIN_RAD,
      CAMERA_PITCH_MAX_RAD
    )
    lastCameraPitchDeg = cameraPitchDeg
  end

  if math.abs(dynamicPitchAtSpeedDeg - lastDynamicPitchAtSpeedDeg) > 0.000001 then
    runtimeConfig.dynamicPitchAtSpeedRad = math.max(0, math.rad(dynamicPitchAtSpeedDeg))
    lastDynamicPitchAtSpeedDeg = dynamicPitchAtSpeedDeg
  end

  if orbitInitialized then
    if distanceChanged then orbitDistance = clampDistance(cameraDistance) end
    if pitchChanged then orbitPitchRad = runtimeConfig.cameraPitchRad end
    if fovChanged then orbitTanHalfFov = fovToTanHalf(cameraFov) end
  end
end

-- Writes the source's horizontal part into `out`; false when it has none.
---@param source vec3
---@param out vec3
---@return boolean
local function planarHeading(source, out)
  local x, z = source.x, source.z
  local length = math.sqrt(x * x + z * z)
  if length < 0.0001 then return false end
  out:set(x / length, 0, z / length)
  return true
end

---@param angleRad number
---@return number
local function wrapAngle(angleRad)
  return (angleRad + math.pi) % (2 * math.pi) - math.pi
end

---@param currentAngleRad number
---@param targetAngleRad number
---@return number
local function shortestAngleDifference(currentAngleRad, targetAngleRad)
  return (targetAngleRad - currentAngleRad + math.pi) % (2 * math.pi) - math.pi
end

---@param from vec3
---@param to vec3
---@return number
local function signedHeadingError(from, to)
  from:cross(to, tmpCrossA)
  return math.atan2(tmpCrossA:dot(WORLD_UP), math.clamp(from:dot(to), -1, 1))
end

---@param from vec3
---@param to vec3
---@param t number
---@param out vec3
local function interpolateForward(from, to, t, out)
  local fromLength = #from
  local toLength = #to
  if fromLength <= 0.0001 or toLength <= 0.0001 then
    out:set(to)
    return
  end

  glanceStartHorizontal:set(from.x, 0, from.z)
  glanceTargetHorizontal:set(to.x, 0, to.z)
  local startHorizontalLength = #glanceStartHorizontal
  local targetHorizontalLength = #glanceTargetHorizontal
  if startHorizontalLength <= 0.0001 or targetHorizontalLength <= 0.0001 then
    out:set(from * (1 - t) + to * t)
    if #out > 0.0001 then out:normalize() end
    return
  end

  glanceStartHorizontal:set(glanceStartHorizontal / startHorizontalLength)
  glanceTargetHorizontal:set(glanceTargetHorizontal / targetHorizontalLength)
  local yawDelta = signedHeadingError(glanceStartHorizontal, glanceTargetHorizontal)
  glanceStartHorizontal:rotate(
    quat.fromAngleAxis(yawDelta * t, WORLD_UP),
    out
  )

  local fromPitch = math.asin(math.clamp(from.y / fromLength, -1, 1))
  local toPitch = math.asin(math.clamp(to.y / toLength, -1, 1))
  local pitch = fromPitch + (toPitch - fromPitch) * t
  local horizontalScale = math.cos(pitch)
  out:set(out.x * horizontalScale, math.sin(pitch), out.z * horizontalScale)
  out:normalize()
end

---@param dt number
---@param input OrbitCamInput
---@param carHeading vec3
---@param velocity vec3
---@param normalForward vec3
---@param out vec3
local function updateGlanceForward(dt, input, carHeading, velocity, normalForward, out)
  local glanceLeft = input.glanceLeft == true
  local glanceRight = input.glanceRight == true
  local glanceBack = input.glanceBack == true
  local nextGlanceMode = glanceBack and (glanceLeft ~= glanceRight and (glanceLeft and 4 or 5) or 3)
    or glanceLeft ~= glanceRight and (glanceLeft and 1 or 2)
    or 0 ---@type integer

  if nextGlanceMode ~= 0 then
    movementHeading:set(velocity.x, 0, velocity.z)
    local movementSpeed = #movementHeading
    if movementSpeed > 0.0001 then
      movementHeading:set(movementHeading / movementSpeed)
      local movementBlend = math.clamp(
        (movementSpeed - T.GLANCE_MOVEMENT_HEADING_START_SPEED)
          / (T.GLANCE_MOVEMENT_HEADING_FULL_SPEED - T.GLANCE_MOVEMENT_HEADING_START_SPEED),
        0,
        1
      )
      carHeading:rotate(
        quat.fromAngleAxis(
          signedHeadingError(carHeading, movementHeading) * movementBlend,
          WORLD_UP
        ),
        glanceBaseHeading
      )
    else
      glanceBaseHeading:set(carHeading)
    end

    if nextGlanceMode == 3 then
      glanceTargetForward:set(glanceBaseHeading * -1)
    else
      local glanceAngle = (nextGlanceMode == 4 or nextGlanceMode == 5) and math.pi * 0.75 or math.pi * 0.5
      if nextGlanceMode == 2 or nextGlanceMode == 5 then glanceAngle = -glanceAngle end
      glanceBaseHeading:rotate(
        quat.fromAngleAxis(glanceAngle, WORLD_UP),
        glanceTargetForward
      )
    end
  else
    glanceTargetForward:set(normalForward)
  end
  glanceTargetForward:normalize()

  if nextGlanceMode ~= glanceMode then
    if glanceMode == 0 and not glanceTransitionActive then
      glanceRenderedForward:set(normalForward)
    end
    glanceTransitionStartForward:set(glanceRenderedForward)
    glanceTransitionElapsed = 0.0
    glanceTransitionActive = true
    glanceMode = nextGlanceMode
  end

  if runtimeConfig.glanceTransitionDuration == 0 then
    glanceTransitionActive = false
  end

  if glanceTransitionActive then
    glanceTransitionElapsed = glanceTransitionElapsed + math.max(dt, 0)
    local glanceT = math.clamp(glanceTransitionElapsed / runtimeConfig.glanceTransitionDuration, 0, 1)
    glanceT = glanceT * glanceT * (3 - 2 * glanceT)
    interpolateForward(
      glanceTransitionStartForward,
      glanceTargetForward,
      glanceT,
      out
    )
    glanceRenderedForward:set(out)

    if glanceTransitionElapsed >= runtimeConfig.glanceTransitionDuration then
      glanceTransitionActive = false
      glanceRenderedForward:set(glanceTargetForward)
      out:set(glanceTargetForward)
    end
  else
    out:set(glanceTargetForward)
    glanceRenderedForward:set(out)
  end
end

---@param state number
---@param previousVelocity number
---@param sample number
---@param dt number
---@param rateLimit number
---@param startAcceleration number
---@param stopAcceleration number
---@return number, number
local function temporalSigmoidGetWithRateAccel(
    state,
    previousVelocity,
    sample,
    dt,
    rateLimit,
    startAcceleration,
    stopAcceleration
)
  if dt <= 0 then
    return state, previousVelocity
  end

  local difference = sample - state
  local previousVelocityInTargetDirection = previousVelocity
    * math.max(math.sign(previousVelocity * difference), 0)
  local velocitySquared = previousVelocityInTargetDirection
    * previousVelocityInTargetDirection
  local absoluteDifference = math.abs(difference)
  local differenceSign = math.sign(difference)

  local accelerationDelta = 0.0
  local doubleAbsoluteDifference = absoluteDifference * 2
  if velocitySquared > doubleAbsoluteDifference * stopAcceleration
      and doubleAbsoluteDifference > 0 then
    accelerationDelta = -differenceSign * math.min(
      (velocitySquared / doubleAbsoluteDifference) * dt,
      math.abs(previousVelocityInTargetDirection)
    )
  else
    accelerationDelta = differenceSign * startAcceleration * dt
  end

  state = state + differenceSign * math.min(
    math.min(
      math.abs(previousVelocityInTargetDirection + 0.5 * accelerationDelta),
      rateLimit
    ) * dt,
    absoluteDifference
  )

  previousVelocity = differenceSign * math.min(
    math.abs(previousVelocityInTargetDirection + accelerationDelta),
    rateLimit
  )

  return state, previousVelocity
end

---@param speed number
---@return number
local function getEffectiveRelaxation(speed)
  local configuredRelaxation = runtimeConfig.cameraRelaxation

  if configuredRelaxation >= RELAXATION_SAFE_MIN
      or not runtimeConfig.cameraLowSpeedStabilization then
    return configuredRelaxation
  end

  local t = math.clamp(
    (speed - RELAXATION_BLEND_START_SPEED)
      / (T.RELAXATION_BLEND_END_SPEED - RELAXATION_BLEND_START_SPEED),
    0,
    1
  )

  t = t * t * (3 - 2 * t)

  return RELAXATION_SAFE_MIN
    + (configuredRelaxation - RELAXATION_SAFE_MIN) * t
end

---@param targetPos vec3
---@param carHeading vec3
local function initializeHeading(targetPos, carHeading)
  headingReference:set(carHeading)
  camAnchor:set(targetPos - carHeading * effectiveRelaxation)

  WORLD_UP:cross(carHeading, tmpCrossA)
  local rightLength = #tmpCrossA
  if rightLength > 0.0001 then
    camAnchorPerp:set(targetPos + tmpCrossA * (-effectiveRelaxation * 0.8 / rightLength))
  else
    camAnchorPerp:set(targetPos)
  end

  targetPosLast:set(targetPos)
  headingInitialized = true
end

---@param targetPos vec3
---@param dt number
---@param replayActive boolean
local function handleLockedCameraHemisphere(targetPos, dt, replayActive)
  -- In a replay the camera is meant to keep its angle to the car (rewinding, scrubbing, or moving
  -- between frames). Flipping to the other hemisphere is a live-driving behaviour, and a frame
  -- step would otherwise turn a parked car's camera around.
  if not lockCamera or not headingInitialized or replayActive then return end

  lockedCameraDirection:set(targetPosLast - camAnchor)
  if #lockedCameraDirection < 0.0001 then return end

  tmpMoveDirection:set(targetPos - targetPosLast)
  if #tmpMoveDirection / math.max(dt, 1e-6) < T.HEMISPHERE_MIN_SPEED then return end

  if tmpMoveDirection:dot(lockedCameraDirection) < 0 then
    orbitYawRad = wrapAngle(orbitYawRad + math.pi)
    displayedYawRad = wrapAngle(displayedYawRad + math.pi)

    lockedCameraFlipOffset:set(
      lockedCameraDirection.x,
      -lockedCameraDirection.y,
      lockedCameraDirection.z
    )
    camAnchor:set(targetPos + lockedCameraFlipOffset)

    WORLD_UP:cross(lockedCameraDirection, tmpCrossA)
    local rightLength = #tmpCrossA
    if rightLength > 0.0001 then
      camAnchorPerp:set(
        targetPos + tmpCrossA * (-effectiveRelaxation * 0.8 / rightLength)
      )
    else
      camAnchorPerp:set(targetPos)
    end
  end
end

---@param targetPos vec3
---@param carHeading vec3
---@param dt number
---@param replayActive boolean
local function updateMovementHeading(targetPos, carHeading, dt, replayActive)
  if not headingInitialized then
    initializeHeading(targetPos, carHeading)
    return
  end
  targetPos:sub(targetPosLast, tmpMoveDirection)
  if dt > 0.5 or #tmpMoveDirection > 25.0 then
    -- Stepping through a replay (or a long pause) is not a new direction of travel. Re-initialising
    -- behind the car would put the view on the other side after every frame step, so keep the angle
    -- the camera already had to the car instead.
    if replayActive then
      angleAxisQuat:setAngleAxis(replayHoldYawRad, WORLD_UP)
      carHeading:rotate(angleAxisQuat, headingReference)
      headingReference:normalize()
      camAnchor:set(
        targetPos.x - headingReference.x * effectiveRelaxation,
        targetPos.y - headingReference.y * effectiveRelaxation,
        targetPos.z - headingReference.z * effectiveRelaxation
      )
      WORLD_UP:cross(headingReference, tmpCrossA)
      local rightLength = #tmpCrossA
      if rightLength > 0.0001 then
        local perpScale = -effectiveRelaxation * 0.8 / rightLength
        camAnchorPerp:set(
          targetPos.x + tmpCrossA.x * perpScale,
          targetPos.y + tmpCrossA.y * perpScale,
          targetPos.z + tmpCrossA.z * perpScale
        )
      else
        camAnchorPerp:set(targetPos)
      end
      targetPosLast:set(targetPos)
      return
    end
    initializeHeading(targetPos, carHeading)
    return
  end

  targetPos:sub(camAnchor, camPointVector)
  camAnchorPerp:sub(targetPos, camPointVectorPerp)

  local pointLength = #camPointVector
  local perpLength = #camPointVectorPerp

  if pointLength < effectiveRelaxation and perpLength > effectiveRelaxation * 0.8 then
    targetPos:sub(targetPosLast, tmpMoveDirection)
    local moveLength = #tmpMoveDirection
    if moveLength > 0.0001 and pointLength > 0.0001 and perpLength > 0.0001 then
      tmpMoveDirection:set(
        tmpMoveDirection.x / moveLength,
        tmpMoveDirection.y / moveLength,
        tmpMoveDirection.z / moveLength
      )
      tmpHorizontal:set(
        camPointVector.x / pointLength,
        camPointVector.y / pointLength,
        camPointVector.z / pointLength
      )
      local pointAlongMove = math.abs(tmpHorizontal:dot(tmpMoveDirection))
      tmpHorizontal:set(
        camPointVectorPerp.x / perpLength,
        camPointVectorPerp.y / perpLength,
        camPointVectorPerp.z / perpLength
      )
      local perpAlongMove = math.abs(tmpHorizontal:dot(tmpMoveDirection))

      if pointAlongMove > perpAlongMove then
        camPointVector:cross(camPointVectorPerp, tmpCrossA)
        tmpCrossA:cross(camPointVectorPerp, tmpCrossB)
        local correctedLength = #tmpCrossB
        if correctedLength > 0.0001 then
          camAnchor:set(
            targetPos.x + tmpCrossB.x / correctedLength,
            targetPos.y + tmpCrossB.y / correctedLength,
            targetPos.z + tmpCrossB.z / correctedLength
          )
          targetPos:sub(camAnchor, camPointVector)
          pointLength = #camPointVector
        end
      end
    end
  end

  if pointLength > 0.0001 then
    headingReference:set(
      camPointVector.x / pointLength,
      camPointVector.y / pointLength,
      camPointVector.z / pointLength
    )
  else
    headingReference:set(carHeading)
  end

  tmpHorizontal:set(headingReference.x, 0, headingReference.z)
  local horizontalLength = #tmpHorizontal
  if horizontalLength > 0.0001 then
    local coefficient = math.sqrt(math.max(0, 1 - horizontalLength))
    local keepScale = math.max(0, 1 - coefficient)
    local pullScale = coefficient / (horizontalLength + T.EPSILON)
    headingReference:set(
      headingReference.x * keepScale + tmpHorizontal.x * pullScale,
      headingReference.y * keepScale + tmpHorizontal.y * pullScale,
      headingReference.z * keepScale + tmpHorizontal.z * pullScale
    )
    local tiltLength = #headingReference
    if tiltLength > 1e-6 then
      headingReference:set(
        headingReference.x / tiltLength,
        headingReference.y / tiltLength,
        headingReference.z / tiltLength
      )
    end
  end

  -- The rope's vertical angle comes from where the car was a rope length ago, so a long rope over
  -- crests and dips tilts the camera a lot. Scale it down; the anchor itself still follows fully.
  local slopeFollow = runtimeConfig.cameraSlopeFollow
  if slopeFollow < 1 then
    headingReference.y = headingReference.y * slopeFollow
    if #headingReference > 0.0001 then
      headingReference:normalize()
    else
      headingReference:set(carHeading)
    end
  end

  camAnchor:sub(targetPos, camPointVector)
  local anchorLength = #camPointVector
  if anchorLength > 0.0001 then
    local anchorScale = effectiveRelaxation / anchorLength
    camAnchor:set(
      targetPos.x + camPointVector.x * anchorScale,
      targetPos.y + camPointVector.y * anchorScale,
      targetPos.z + camPointVector.z * anchorScale
    )
  else
    camAnchor:set(
      targetPos.x - headingReference.x * effectiveRelaxation,
      targetPos.y - headingReference.y * effectiveRelaxation,
      targetPos.z - headingReference.z * effectiveRelaxation
    )
  end

  WORLD_UP:cross(headingReference, tmpCrossA)
  local rightLength = #tmpCrossA
  if rightLength > 0.0001 then
    local perpScale = -effectiveRelaxation * 0.8 / rightLength
    camAnchorPerp:set(
      targetPos.x + tmpCrossA.x * perpScale,
      targetPos.y + tmpCrossA.y * perpScale,
      targetPos.z + tmpCrossA.z * perpScale
    )
  else
    camAnchorPerp:set(targetPos)
  end

  targetPosLast:set(targetPos)
end

-- The rope heading above trails the direction of travel, so in a replay anything other than
-- plain forward playback drags the camera around: rewinding pulls it to the front, scrubbing
-- yanks it along every jump. In those cases hold the camera's angle to the car instead.
-- Scrubbing shows up as the car moving by a different amount than its own speed says (a paused,
-- scrubbed replay reports zero speed while the car jumps). The car moving tail-first catches a
-- rewind on its first frame, before the frame counter does.
---@param sim ac.StateSim
---@param targetPos vec3
---@param carHeading vec3
---@param carSpeed number
---@param dt number
---@return boolean
local function shouldHoldReplayCamera(sim, targetPos, carHeading, carSpeed, dt)
  targetPos:sub(targetPosLast, tmpMoveDirection)
  local moved = #tmpMoveDirection
  diagnostics.carMove = moved

  if not sim.isReplayActive then
    replayReversed = false
    lastReplayFrame = nil
    return false
  end

  local frame = sim.replayCurrentFrame
  if (sim.replayPlaybackRate or 0) < 0 then
    replayReversed = true
  elseif lastReplayFrame ~= nil and frame ~= lastReplayFrame then
    replayReversed = frame < lastReplayFrame
  end
  lastReplayFrame = frame

  local movingTailFirst = headingInitialized
    and tmpMoveDirection:dot(carHeading) < -0.001

  local playbackRate = sim.replayPlaybackRate or 1
  local paused = sim.isPaused == true or playbackRate == 0
  -- Paused (rate 0) expects no movement; reversed is held by replayReversed anyway.
  local expectedMove = carSpeed * math.max(dt, 0) * (paused and 0 or playbackRate > 0 and playbackRate or 1)
  local scrubbing = headingInitialized
    and math.abs(moved - expectedMove) > T.REPLAY_SCRUB_TOLERANCE + expectedMove * 0.5

  return paused or replayReversed or movingTailFirst or scrubbing
end

---@param targetPos vec3
---@param carHeading vec3
local function holdCameraToCar(targetPos, carHeading)
  if not headingInitialized then initializeHeading(targetPos, carHeading) end

  angleAxisQuat:setAngleAxis(replayHoldYawRad, WORLD_UP)
  carHeading:rotate(angleAxisQuat, headingReference)
  headingReference:normalize()

  camAnchor:set(
    targetPos.x - headingReference.x * effectiveRelaxation,
    targetPos.y - headingReference.y * effectiveRelaxation,
    targetPos.z - headingReference.z * effectiveRelaxation
  )
  WORLD_UP:cross(headingReference, tmpCrossA)
  local rightLength = #tmpCrossA
  if rightLength > 0.0001 then
    local perpScale = -effectiveRelaxation * 0.8 / rightLength
    camAnchorPerp:set(
      targetPos.x + tmpCrossA.x * perpScale,
      targetPos.y + tmpCrossA.y * perpScale,
      targetPos.z + tmpCrossA.z * perpScale
    )
  else
    camAnchorPerp:set(targetPos)
  end

  targetPosLast:set(targetPos)
end

---@param step number
local function applyFovZoom(step)
  orbitTanHalfFov = math.clamp(
    orbitTanHalfFov * math.exp(step),
    MANUAL_TAN_HALF_FOV_MIN,
    MANUAL_TAN_HALF_FOV_MAX
  )
end

-- Moves the camera and changes FOV together so distance * tan(fov / 2) stays constant:
-- the subject keeps its size and only perspective compression changes.
---@param step number
local function applyDollyZoom(step)
  local subjectSize = orbitDistance * orbitTanHalfFov
  local minDistance = math.max(CAMERA_DISTANCE_MIN, subjectSize / MANUAL_TAN_HALF_FOV_MAX)
  local maxDistance = math.min(CAMERA_DISTANCE_MAX, subjectSize / MANUAL_TAN_HALF_FOV_MIN)
  if minDistance > maxDistance then return end

  orbitDistance = math.clamp(orbitDistance * math.exp(step), minDistance, maxDistance)
  orbitTanHalfFov = subjectSize / orbitDistance
end

---@param keepPitchAndDistance boolean
---@param targetPos vec3
---@param carHeading vec3
local function requestRecenter(keepPitchAndDistance, targetPos, carHeading)
  headingReference:rotate(quat.fromAngleAxis(displayedYawRad, WORLD_UP), recenterWorldForward)
  if #recenterWorldForward > 0.0001 then
    recenterWorldForward:normalize()
  else
    recenterWorldForward:set(carHeading)
  end

  initializeHeading(targetPos, carHeading)
  displayedYawRad = signedHeadingError(carHeading, recenterWorldForward)
  orbitYawRad = 0.0

  if keepPitchAndDistance then
    displayedPitchRad = math.clamp(
      displayedPitchRad + collisionLiftAngleRad,
      CAMERA_PITCH_MIN_RAD,
      CAMERA_PITCH_MAX_RAD
    )
    orbitPitchRad = displayedPitchRad
  else
    orbitPitchRad = runtimeConfig.cameraPitchRad
    orbitDistance = runtimeConfig.cameraDistance
    orbitTanHalfFov = fovToTanHalf(runtimeConfig.cameraFov)
  end

  lockCamera = false
  cameraOrbitActive = false
  accumulatedManualYawRad = 0.0
  resetCollisionState()
end

---@param targetPos vec3
---@param carHeading vec3
---@param recenterPressed boolean
---@param recenterKeepValuesPressed boolean
local function updateControlButtons(targetPos, carHeading, recenterPressed, recenterKeepValuesPressed)
  if recenterPressed then
    requestRecenter(false, targetPos, carHeading)
  end

  if recenterKeepValuesPressed then
    requestRecenter(true, targetPos, carHeading)
  end
end

---@param speed number
---@param manualRotationActive boolean
---@param dt number
local function updateDynamicPitchState(speed, manualRotationActive, dt)
  if runtimeConfig.dynamicPitchAtSpeedRad <= 0 then
    abovePitchSpeedThreshold = false
    belowPitchThresholdTimer = nil
    dynamicPitchBlend = 0.0
    dynamicPitchVelocity = 0.0
    return
  end

  if manualRotationActive then
    timeSinceManualRotation = 0.0
  else
    timeSinceManualRotation = timeSinceManualRotation + dt
  end

  if timeSinceManualRotation <= T.DYNAMIC_PITCH_MANUAL_DELAY then
    return
  end

  local upperSpeed = T.DYNAMIC_PITCH_UPPER_SPEED
  local lowerSpeed = T.DYNAMIC_PITCH_LOWER_SPEED

  if abovePitchSpeedThreshold then
    if speed < lowerSpeed then
      if belowPitchThresholdTimer == nil then
        belowPitchThresholdTimer = dynamicPitchBlend >= 0.995
          and T.DYNAMIC_PITCH_LOW_SPEED_DELAY
          or 0
      end

      belowPitchThresholdTimer = belowPitchThresholdTimer - dt
      if belowPitchThresholdTimer <= 0 then
        abovePitchSpeedThreshold = false
        belowPitchThresholdTimer = nil
      end
    else
      belowPitchThresholdTimer = nil
    end
  else
    abovePitchSpeedThreshold = speed > upperSpeed
  end

  local target = abovePitchSpeedThreshold and 1 or 0
  local rate = target > dynamicPitchBlend
    and T.DYNAMIC_PITCH_RISE_RATE
    or T.DYNAMIC_PITCH_FALL_RATE

  dynamicPitchBlend, dynamicPitchVelocity = temporalSigmoidGetWithRateAccel(
    dynamicPitchBlend,
    dynamicPitchVelocity,
    target,
    dt,
    rate,
    rate,
    rate
  )
end

local function updateAabbReferences()
  if car == nil then return end

  local center = car.aabbCenter
  local size = car.aabbSize

  local halfLength = math.abs(size.z) * 0.5

  aabbRearLocal:set(center.x, center.y, center.z - halfLength)
  car.bodyTransform:transformPointTo(aabbRearPoint, aabbRearLocal)

  car.worldToLocal:transformPointTo(carPositionLocal, car.position)
  aabbRearBottomLocal:set(center.x, carPositionLocal.y, center.z - halfLength)
  car.bodyTransform:transformPointTo(rearBottomPoint, aabbRearBottomLocal)
end

-- How far the view may tilt up (car moves lower in frame, more sky) before the car's rear leaves the
-- frame, from the camera's current
-- pitch and distance (not the defaults: zoomed, the car fills a different part of the frame).
---@param targetPos vec3
---@param baseFov number
---@param pitchRad number
---@param distance number
---@return number
local function calculateDynamicPitchLimit(targetPos, baseFov, pitchRad, distance)
  if car == nil then return 0 end

  defaultCameraOffsetLocal:set(
    0,
    math.sin(pitchRad) * distance,
    -math.cos(pitchRad) * distance
  )
  car.bodyTransform:transformVectorTo(defaultCameraOffsetWorld, defaultCameraOffsetLocal)

  rearBottomPoint:sub(targetPos, toRearBottom)
  toRearBottom:sub(defaultCameraOffsetWorld, toRearBottom)
  toTarget:set(-defaultCameraOffsetWorld.x, -defaultCameraOffsetWorld.y, -defaultCameraOffsetWorld.z)

  local targetLength = #toTarget
  local rearLength = #toRearBottom
  if targetLength < 0.0001 or rearLength < 0.0001 then return 0 end

  toTarget:set(toTarget.x / targetLength, toTarget.y / targetLength, toTarget.z / targetLength)
  toRearBottom:set(
    toRearBottom.x / rearLength,
    toRearBottom.y / rearLength,
    toRearBottom.z / rearLength
  )
  local separationAngleRad = math.acos(math.clamp(toTarget:dot(toRearBottom), -1, 1))
  return math.max(math.rad(baseFov * 0.5) - separationAngleRad, 0)
end

---@param targetDistance number
---@param smoothedDistance number
---@param speed number
---@param targetPos vec3
---@return number dynamicFov, number dynamicDistance
local function calculateDynamicFovAndDistance(targetDistance, smoothedDistance, speed, targetPos)
  local baseFov = tanHalfToFov(displayedTanHalfFov)

  -- Full-strength speed in the user's UI unit (ac.getUI().useImperialUnits), converted to m/s.
  local fullSpeed = ac.getUI().useImperialUnits and T.DYNAMIC_FOV_SPEED_MPH * MPH_TO_MS
    or T.DYNAMIC_FOV_SPEED_KMH * KMH_TO_MS
  local dynamicFov = math.clamp(
    baseFov + runtimeConfig.dynamicFovAtSpeed * math.min(1, speed / fullSpeed),
    10, 160)

  rearReferencePoint:sub(targetPos, toRearReference)
  local refToRear = #toRearReference
  local halfToRad = math.pi / 360
  local ratio = math.tan(baseFov * halfToRad) / math.tan(dynamicFov * halfToRad)

  local fovDistanceDifference = (targetDistance - refToRear) * (ratio - 1)
  local dynamicDistance = math.max(0.1, smoothedDistance + fovDistanceDifference)
  return dynamicFov, dynamicDistance
end

---@param speed number
---@return number
local function calculateDynamicHeight(speed)
  local velocity = math.min(speed, 70)
  local smoothedVelocity = math.max(velocity * 0.05 - 0.2, 0.0)
  local lengthValue = math.min((1.4 * smoothedVelocity) / (smoothedVelocity + 4.1), 1)
  return lengthValue * runtimeConfig.dynamicHeightAtSpeed
end

---@param startPos vec3
---@param direction vec3
---@param rayLength number
---@return number
local function castCollisionRay(startPos, direction, rayLength)
  if rayLength <= 0.0001 or collisionRaysLeft <= 0 then return rayLength end
  collisionRaysLeft = collisionRaysLeft - 1
  collisionRayCount = collisionRayCount + 1

  collisionRayDirection:set(direction)
  local directionLength = #collisionRayDirection
  if directionLength <= 0.0001 then return rayLength end
  collisionRayDirection:set(collisionRayDirection / directionLength)

  local method = runtimeConfig.collisionHandlingMethod
  local hitDistance ---@type number
  if method == COLLISION.HANDLING_VISUALS
      or method == COLLISION.HANDLING_SMART_VISUALS then
    hitDistance = render.createRay(
      startPos,
      collisionRayDirection,
      rayLength
    ):track()
  elseif method == COLLISION.HANDLING_PHYSICS_SHAPES
      or method == COLLISION.HANDLING_SMART_PHYSICS_SHAPES then
    hitDistance = render.createRay(
      startPos,
      collisionRayDirection,
      rayLength
    ):physics()
  else
    return rayLength
  end

  if hitDistance == nil or hitDistance < 0 then return rayLength end
  return math.min(hitDistance, rayLength)
end

---@return boolean
local function isPhysicsShapeCollision()
  return runtimeConfig.collisionHandlingMethod == COLLISION.HANDLING_PHYSICS_SHAPES
    or runtimeConfig.collisionHandlingMethod == COLLISION.HANDLING_SMART_PHYSICS_SHAPES
end

---@return boolean
local function isSmartCollision()
  return runtimeConfig.collisionHandlingMethod == COLLISION.HANDLING_SMART_PHYSICS_SHAPES
    or runtimeConfig.collisionHandlingMethod == COLLISION.HANDLING_SMART_VISUALS
end

-- Casts from collisionProbeStart towards hitPos + offset; writes the contact to out.
---@param hitPos vec3
---@param offset vec3
---@param out vec3
---@return boolean
local function probeNearHit(hitPos, offset, out)
  collisionNormalAim:set(hitPos + offset * COLLISION.NORMAL_PROBE_SPREAD - collisionProbeStart)
  local aimLength = #collisionNormalAim
  if aimLength < 0.0001 then return false end
  collisionNormalAim:set(collisionNormalAim / aimLength)
  local probeLength = aimLength * 3
  local distance = castCollisionRay(collisionProbeStart, collisionNormalAim, probeLength)
  if distance >= probeLength then return false end
  out:set(collisionProbeStart + collisionNormalAim * distance)
  return true
end

-- Normal of the surface a ray hit, facing back along the ray; zero when it can't be found.
-- Physics shapes report it. For visuals the physics shape at the hit is tried first; failing that
-- the normal comes from two more rays fired from just short of the hit at nearby points.
---@param hitPos vec3
---@param rayDirection vec3 @Normalized.
---@param outNormal vec3
local function findHitNormal(hitPos, rayDirection, outNormal)
  outNormal:set(0, 0, 0)
  collisionNormalPhysicsBacked = false
  collisionProbeStart:set(hitPos - rayDirection * COLLISION.NORMAL_PROBE_BACK)

  if runtimeConfig.collisionHandlingMethod == COLLISION.HANDLING_SMART_PHYSICS_SHAPES then
    if collisionRaysLeft <= 0 then return end
    render.createRay(collisionProbeStart, rayDirection, COLLISION.NORMAL_PROBE_BACK * 2)
      :physics(nil, outNormal)
    collisionRaysLeft = collisionRaysLeft - 1
    collisionRayCount = collisionRayCount + 1
    collisionNormalPhysicsBacked = #outNormal >= 0.5
  else
    if collisionRaysLeft <= 0 then return end
    local liftSide = rayDirection.y <= 0 and 1 or -1
    collisionProbeStart:set(collisionProbeStart + WORLD_UP * (liftSide * COLLISION.NORMAL_PHYSICS_LIFT))
    collisionNormalAim:set(hitPos - collisionProbeStart)
    local aimLength = #collisionNormalAim
    collisionNormalAim:set(collisionNormalAim / aimLength)
    local physicsDistance = render.createRay(collisionProbeStart, collisionNormalAim, aimLength * 2)
      :physics(nil, outNormal)
    collisionRaysLeft = collisionRaysLeft - 1
    collisionRayCount = collisionRayCount + 1
    if physicsDistance == nil or physicsDistance < 0
        or math.abs(physicsDistance - aimLength) > COLLISION.NORMAL_PHYSICS_MATCH then
      outNormal:set(0, 0, 0)
    else
      collisionNormalPhysicsBacked = #outNormal >= 0.5
    end
  end

  if #outNormal < 0.0001
      and runtimeConfig.collisionHandlingMethod ~= COLLISION.HANDLING_SMART_PHYSICS_SHAPES then
    collisionProbeStart:set(hitPos - rayDirection * COLLISION.NORMAL_PROBE_BACK)
    rayDirection:cross(WORLD_UP, collisionNormalSideA)
    if #collisionNormalSideA < 0.0001 then collisionNormalSideA:set(1, 0, 0) end
    collisionNormalSideA:normalize()
    collisionNormalSideA:cross(rayDirection, collisionNormalSideB)
    collisionNormalSideB:normalize()

    local hasA = probeNearHit(hitPos, collisionNormalSideA, collisionNormalHitA)
      or probeNearHit(hitPos, collisionNormalSideA * -1, collisionNormalHitA)
    local hasB = probeNearHit(hitPos, collisionNormalSideB, collisionNormalHitB)
      or probeNearHit(hitPos, collisionNormalSideB * -1, collisionNormalHitB)
    if not hasA or not hasB then return end

    collisionNormalSideA:set(collisionNormalHitA - hitPos)
    collisionNormalSideB:set(collisionNormalHitB - hitPos)
    collisionNormalSideA:cross(collisionNormalSideB, outNormal)
  end

  local normalLength = #outNormal
  if normalLength < 0.0001 then
    outNormal:set(0, 0, 0)
    return
  end
  outNormal:set(outNormal / normalLength)
  if outNormal:dot(rayDirection) > 0 then outNormal:set(outNormal * -1) end
end

-- 1 for ground, -1 for a ceiling, 0 for a wall (anything steeper than 30 degrees, both from
-- level and from the car's own tilt, so banking is ground), nil when the surface angle can't be
-- read.
---@param hitPos vec3
---@param rayDirection vec3 @Normalized.
---@return integer|nil
---@return boolean physicsBacked
local function classifySurface(hitPos, rayDirection)
  findHitNormal(hitPos, rayDirection, collisionHitNormal)
  if #collisionHitNormal < 0.5 then return nil, false end
  local alongCarUp = collisionHitNormal:dot(collisionCarUp)
  local minNormal = COLLISION.GROUND_MIN_NORMAL_Y
  if collisionHitNormal.y >= minNormal or alongCarUp >= minNormal then return 1, collisionNormalPhysicsBacked end
  if collisionHitNormal.y <= -minNormal or alongCarUp <= -minNormal then return -1, collisionNormalPhysicsBacked end
  return 0, collisionNormalPhysicsBacked
end

---@return integer
local function classifyRayCost()
  return runtimeConfig.collisionHandlingMethod == COLLISION.HANDLING_SMART_PHYSICS_SHAPES and 1 or 5
end

-- classifySurface, reusing the previous reading when the hit is close to the previous hit (or
-- when the frame's ray budget can't pay for a new one).
---@param cache {valid: boolean, position: vec3, surface: integer|nil, physicsBacked: boolean}
---@param hitPos vec3
---@param rayDirection vec3 @Normalized.
---@return integer|nil
---@return boolean physicsBacked
local function classifySurfaceCached(cache, hitPos, rayDirection)
  if cache.valid and hitPos:distanceSquared(cache.position)
      < COLLISION.SURFACE_CACHE_DISTANCE * COLLISION.SURFACE_CACHE_DISTANCE then
    return cache.surface, cache.physicsBacked
  end
  -- Never lend a stale surface or its hard/soft confidence to a different hit just because this
  -- frame cannot afford another classification.
  if collisionRaysLeft < classifyRayCost() then return nil, false end
  local surface, physicsBacked = classifySurface(hitPos, rayDirection)
  cache.valid = true
  cache.position:set(hitPos)
  cache.surface = surface
  cache.physicsBacked = physicsBacked
  return surface, physicsBacked
end

-- Camera offset from the target after orbiting it vertically by angleRad, written to collisionLiftProbe.
---@param angleRad number
---@param elevationRad number
---@param offsetLength number
local function setLiftedOffset(angleRad, elevationRad, offsetLength)
  local liftedElevation = elevationRad + angleRad
  collisionLiftProbe:set(
    collisionLiftHorizontal * (math.cos(liftedElevation) * offsetLength)
      + WORLD_UP * (math.sin(liftedElevation) * offsetLength)
  )
end

-- Whether the camera's own, unlifted spot is clear: the line from the car to it and, unless
-- the lift is under a ceiling, the clearance below it. Two rays at most.
---@param targetPos vec3
---@param elevationRad number
---@param offsetLength number
---@param liftSign number
---@return boolean|nil @nil when the frame has no rays left for it.
local function isLiftGoalClear(targetPos, elevationRad, offsetLength, liftSign)
  local clearance = runtimeConfig.collisionGroundClearance
  local probeLength = offsetLength + clearance
  if collisionRaysLeft - COLLISION.WALL_RAY_RESERVE < 2 then return nil end
  setLiftedOffset(0, elevationRad, offsetLength)
  collisionLiftDirection:set(collisionLiftProbe / offsetLength)
  if castCollisionRay(targetPos, collisionLiftDirection, probeLength) < probeLength then
    return false
  end
  if liftSign < 0 then return true end
  collisionProbeStart:set(targetPos + collisionLiftProbe)
  collisionProbeDirection:set(0, -1, 0)
  return castCollisionRay(collisionProbeStart, collisionProbeDirection, clearance) >= clearance
end

-- Whether the car is under a bridge or in a tunnel, so a ceiling hit really is one and not the
-- underside of a tree or a sign between the car and a high camera. One ray.
---@param targetPos vec3
---@param ceilingHeight number
---@return boolean
local function isCarUnderCover(targetPos, ceilingHeight)
  local length = math.max(ceilingHeight - targetPos.y, 0) + COLLISION.COVER_MARGIN
  collisionProbeDirection:set(0, 1, 0)
  return castCollisionRay(targetPos, collisionProbeDirection, length) < length
end

-- Vertical orbit (positive is up) at the same distance that keeps the line of sight the ground
-- clearance above the ground (below a ceiling) and the camera that far off the ground under it.
-- Starts from last frame's rise, lowered by a small step: if that is clear, the unlifted spot is
-- checked too, and when it is free the rise lets go at once (the spring brings the camera home);
-- otherwise the lowered step is the answer. When the start is blocked, each pass reads the contact
-- point and jumps straight to the angle that clears it. Usually two to four rays a frame. Walls
-- end the search: pulling in handles them.
---@param targetPos vec3
---@param elevationRad number
---@param offsetLength number
---@param previousLift number
---@param dt number
---@return number lift, boolean atLimit, boolean complete @`atLimit` when the rise is maxed out and
---still blocked; `complete` false when the ray budget or jump count cut the search short.
local function findLiftAngle(targetPos, elevationRad, offsetLength, previousLift, dt)
  local clearance = runtimeConfig.collisionGroundClearance
  -- The rise may go as far as the camera's own pitch range: however far the user pushes the camera
  -- into the ground, it ends up just above it at full distance.
  local minElevation = CAMERA_PITCH_MIN_RAD
  local maxElevation = CAMERA_PITCH_MAX_RAD
  local probeLength = offsetLength + clearance

  local liftSign = math.sign(previousLift)
  local lift = previousLift
  local easingDown = liftSign ~= 0 and collisionLiftComplete
  -- An unfinished search resumes exactly where it stopped; a finished one eases back down.
  if easingDown then
    local descent = math.max(
      math.abs(previousLift) * COLLISION.LIFT_TARGET_RELEASE_RATE,
      COLLISION.LIFT_MIN_DESCENT_SPEED_RAD
    ) * math.max(dt, 0)
    lift = previousLift - liftSign * descent
    if lift * liftSign <= 0 then lift = 0 end
  end
  local liftedElevation = math.clamp(elevationRad + lift, minElevation, maxElevation)

  local searchCut = true
  diagnostics.liftFirstSurface = 9
  diagnostics.liftExit = 5
  collisionReuse.liftFinal = true
  for jump = 1, COLLISION.LIFT_MAX_JUMPS do
    diagnostics.liftJumps = jump
    if collisionRaysLeft - COLLISION.WALL_RAY_RESERVE < 1 + classifyRayCost() then
      collisionReuse.liftFinal = false
      diagnostics.liftExit = 7
      return liftedElevation - elevationRad, false, false
    end
    setLiftedOffset(liftedElevation - elevationRad, elevationRad, offsetLength)
    collisionLiftDirection:set(collisionLiftProbe / offsetLength)

    local surface
    local clearingElevation
    local hitDistance = castCollisionRay(targetPos, collisionLiftDirection, probeLength)
    if hitDistance < probeLength then
      collisionLiftHit:set(targetPos + collisionLiftDirection * hitDistance)
      -- Only the first contact of the frame is read; later ones are the same ground further
      -- along (and often too grazing to read anyway).
      if jump == 1 then
        surface = classifySurfaceCached(liftSurfaceCache, collisionLiftHit, collisionLiftDirection)
        if surface == -1 and not isCarUnderCover(targetPos, collisionLiftHit.y) then
          -- Not a real ceiling: no ducking for it, and an existing duck lets go.
          searchCut = false
          diagnostics.liftFirstSurface = 0
          diagnostics.liftExit = 2
          if liftSign < 0 then return 0, false, true end
          break
        end
        diagnostics.liftFirstSurface = surface or 2
      end
      if surface == nil then surface = liftSign end
      if surface == 0 then
        searchCut = false
        diagnostics.liftExit = 2
        -- A wall across the lowered start says nothing about the ground (an embankment beside
        -- the road reads as a wall): keep last frame's rise rather than letting it sag.
        if jump == 1 and easingDown then return previousLift, collisionLiftAtLimit, true end
        break
      end
      local hitHorizontal = math.max(0.1, math.sqrt(
        (collisionLiftHit.x - targetPos.x) ^ 2 + (collisionLiftHit.z - targetPos.z) ^ 2
      ))
      ---@diagnostic disable-next-line: redundant-parameter
      clearingElevation = math.atan2(
        collisionLiftHit.y + surface * clearance - targetPos.y,
        hitHorizontal
      )
    elseif liftSign >= 0 then
      collisionProbeStart:set(targetPos + collisionLiftProbe)
      collisionProbeDirection:set(0, -1, 0)
      local below = castCollisionRay(collisionProbeStart, collisionProbeDirection, clearance)
      if below >= clearance then
        collisionReuse.liftFinal = jump > 1 or lift == 0
        diagnostics.liftExit = 1
        return liftedElevation - elevationRad, false, true
      end
      -- Resting on the ground under the camera: this rise is exact, no need to re-check it.
      local restingElevation = math.clamp(math.asin(math.clamp(
        (collisionLiftProbe.y + clearance - below) / offsetLength, -1, 1
      )), minElevation, maxElevation)
      if restingElevation > liftedElevation then
        diagnostics.liftExit = 1
        return restingElevation - elevationRad, false, true
      end
      surface = 1
      clearingElevation = restingElevation
    else
      collisionReuse.liftFinal = jump > 1 or lift == 0
      diagnostics.liftExit = 1
      return liftedElevation - elevationRad, false, true
    end

    if liftSign ~= 0 and surface ~= liftSign then
      searchCut = false
      diagnostics.liftExit = 3
      -- The rise being eased is the wrong way round for what is there now: drop it and search
      -- afresh next frame rather than keep a blocked angle.
      if jump == 1 then return 0, false, false end
      break
    end
    liftSign = surface

    local nextElevation = math.clamp(clearingElevation, minElevation, maxElevation)
    if (nextElevation - liftedElevation) * liftSign <= 0.00001 then
      if nextElevation ~= clearingElevation then
        diagnostics.liftExit = 4
        return liftedElevation - elevationRad, true, true
      end
      searchCut = false
      break
    end
    liftedElevation = nextElevation
  end

  if searchCut then
    collisionReuse.liftFinal = false
    diagnostics.liftExit = 6
  end
  return liftedElevation - elevationRad, false, not searchCut
end

---@param arc CollisionArc
---@param position vec3
---@param dt number
local function updateArc(arc, position, dt)
  -- A long frame is integrated, not thrown away: only a jump or a non-positive step re-inits the arc.
  if not arc.valid or dt <= 0 or position:distanceSquared(arc.position) > 625 then
    arc.valid = true
    arc.position:set(position)
    arc.velocity:set(0, 0, 0)
    arc.turnRate = 0
    return
  end
  local step = lookahead.step
  step:set((position - arc.position) / dt)
  -- Rate of turn: the heading change between the tracked and the new horizontal velocity.
  local oldSpeed = math.sqrt(arc.velocity.x * arc.velocity.x + arc.velocity.z * arc.velocity.z)
  local newSpeed = math.sqrt(step.x * step.x + step.z * step.z)
  local turnRate = 0
  if oldSpeed > 0.5 and newSpeed > 0.5 then
    ---@diagnostic disable-next-line: redundant-parameter
    turnRate = math.atan2(
      arc.velocity.z * step.x - arc.velocity.x * step.z,
      arc.velocity.x * step.x + arc.velocity.z * step.z
    ) / dt
  end
  local blend = 1 - math.exp(-COLLISION.ARC_SMOOTHING * dt)
  arc.turnRate = arc.turnRate + (turnRate - arc.turnRate) * blend
  arc.velocity:set(arc.velocity + (step - arc.velocity) * blend)
  arc.position:set(position)
end

-- Where the arc puts its point `time` seconds from now: a circle in the horizontal plane at the
-- tracked speed and rate of turn, and a straight climb.
---@param arc CollisionArc
---@param time number
---@param out vec3
local function predictArc(arc, time, out)
  local velocity = arc.velocity
  out:set(arc.position)
  out.y = out.y + velocity.y * time
  local speed = math.sqrt(velocity.x * velocity.x + velocity.z * velocity.z)
  if speed < 0.0001 then return end
  local dirX, dirZ = velocity.x / speed, velocity.z / speed
  local turn = arc.turnRate * time
  local along, across = speed * time, 0
  if math.abs(turn) > 0.001 then
    local radius = speed / arc.turnRate
    along = radius * math.sin(turn)
    across = radius * (1 - math.cos(turn))
  end
  -- (dirZ, -dirX) is the side a positive rate of turn heads towards.
  out.x = out.x + dirX * along + dirZ * across
  out.z = out.z + dirZ * along - dirX * across
end

-- Casts the predicted line of sight with the frame's leftover rays and records the rise (ground,
-- ceiling) or pull-in (wall) it will need. Nothing found, or no rays left: nothing asked for.
local function castLookahead()
  lookahead.liftSide = 0
  lookahead.clear = false
  lookahead.pullIn = 0
  lookahead.hard = false
  if collisionRaysLeft < 1 or not lookahead.cameraArc.valid then return end
  local time = collisionLiftTarget < 0 and COLLISION.CEILING_LOOKAHEAD_TIME or COLLISION.LOOKAHEAD_TIME
  predictArc(lookahead.targetArc, time, lookahead.target)
  predictArc(lookahead.cameraArc, time, lookahead.camera)
  local direction = lookahead.direction
  direction:set(lookahead.camera - lookahead.target)
  local length = #direction
  if length < 0.5 then return end
  direction:set(direction / length)

  local clearance = runtimeConfig.collisionGroundClearance
  local probeLength = length + clearance
  local hitDistance = castCollisionRay(lookahead.target, direction, probeLength)
  if hitDistance >= probeLength then
    lookahead.clear = true
    return
  end
  if hitDistance < COLLISION.LOOKAHEAD_MIN_HIT then return end
  local hit = lookahead.hit
  hit:set(lookahead.target + direction * hitDistance)
  local surface, physicsBacked = classifySurfaceCached(lookahead.surfaceCache, hit, direction)
  if surface == 0 then
    lookahead.hard = isPhysicsShapeCollision() or physicsBacked
    local travel = lookahead.target:distance(lookahead.targetArc.position)
    local tooHigh = car ~= nil and hit.y - car.position.y > runtimeConfig.collisionMaxHitHeight
    local confirmed = not tooHigh or realHitAge <= COLLISION.LOOKAHEAD_HIGH_WALL_CONFIRM
    if travel <= COLLISION.LOOKAHEAD_WALL_MAX_TRAVEL and confirmed then
      lookahead.pullIn = math.max(0, length - hitDistance)
    end
  elseif surface == 1 then
    -- Ground only: a predicted ceiling would duck the camera for something that may not be there.
    local target = lookahead.target
    local hitHorizontal = math.max(0.1, math.sqrt((hit.x - target.x) ^ 2 + (hit.z - target.z) ^ 2))
    ---@diagnostic disable-next-line: redundant-parameter
    local elevation = math.atan2(direction.y, math.sqrt(direction.x ^ 2 + direction.z ^ 2))
    ---@diagnostic disable-next-line: redundant-parameter
    local clearing = math.atan2(hit.y + surface * clearance - target.y, hitHorizontal)
    -- Kept as an elevation, not a rise: the predicted line may be lower than the camera is now.
    if (clearing - elevation) * surface > 0 then
      lookahead.lift = clearing
      lookahead.liftSide = surface
    end
  end
end

-- Ground or a tunnel ceiling between the car and the camera: orbit the camera over (or under)
-- it at the same distance and keep aiming at the car, instead of pulling the camera in.
---@param targetPos vec3
---@param desiredCameraPosition vec3
---@param desiredCameraDirection vec3
---@param dt number
---@param reuse boolean @Nothing moved: keep last frame's target instead of solving again.
local function applySurfaceLift(targetPos, desiredCameraPosition, desiredCameraDirection, dt, reuse)
  collisionLiftOffset:set(desiredCameraPosition - targetPos)
  local offsetLength = #collisionLiftOffset
  collisionLiftHorizontal:set(collisionLiftOffset.x, 0, collisionLiftOffset.z)
  local horizontalLength = #collisionLiftHorizontal
  if offsetLength <= 0.0001 or horizontalLength <= 0.0001 then
    collisionLiftAngleRad = 0
    collisionLiftVelocity = 0
    collisionLiftTarget = 0
    collisionLiftAtLimit = false
    collisionHold.final = nil
    return
  end
  collisionLiftHorizontal:set(collisionLiftHorizontal / horizontalLength)
  ---@diagnostic disable-next-line: redundant-parameter
  local elevationRad = math.atan2(collisionLiftOffset.y, horizontalLength)

  -- Last frame's target, as the same elevation seen from this frame's pitch. Pitched past it:
  -- nothing to hold any more.
  local previousTarget = 0
  if collisionLiftTarget ~= 0 then
    previousTarget = collisionHold.goal - elevationRad
    if previousTarget * collisionLiftTarget <= 0 then previousTarget = 0 end
  end
  local neededAngle, atLimit, complete
  if reuse then
    neededAngle, atLimit, complete = previousTarget, collisionLiftAtLimit, true
    diagnostics.liftExit = 8
    diagnostics.liftJumps = 0
    diagnostics.liftFirstSurface = 9
  else
    -- The camera's own spot seen clear for a moment: the ground or ceiling was in the way only
    -- briefly (a bridge, a crest), so let go and go there, however the search below is doing.
    -- Under a ceiling, a clear line where the car is heading counts too.
    local goalClear = previousTarget ~= 0
      and isLiftGoalClear(targetPos, elevationRad, offsetLength, math.sign(previousTarget))
    if previousTarget < 0 and lookahead.clear then goalClear = true end
    if goalClear == false or previousTarget == 0 then
      collisionHold.goalClear = 0
    else
      collisionHold.goalClear = collisionHold.goalClear + math.max(dt, 0)
    end
    if collisionHold.goalClear >= COLLISION.RELEASE_HOLD then
      collisionHold.goalClear = 0
      neededAngle, atLimit, complete = 0, false, true
      diagnostics.liftExit = 9
      diagnostics.liftJumps = 0
      diagnostics.liftFirstSurface = 9
    else
      neededAngle, atLimit, complete = findLiftAngle(
        targetPos, elevationRad, offsetLength, previousTarget, dt
      )
      -- Start rising for what is coming.
      local side = lookahead.liftSide
      if side ~= 0 then
        local ahead = math.clamp(lookahead.lift, CAMERA_PITCH_MIN_RAD, CAMERA_PITCH_MAX_RAD)
          - elevationRad
        if ahead * side > 0 and neededAngle * side >= 0 and math.abs(ahead) > math.abs(neededAngle) then
          neededAngle = ahead
        end
      end
      -- Floor seen by the wall rays last frame: rise further over it instead of pulling in.
      local bumpDt = math.max(dt, 0)
      if collisionHold.groundHit then
        collisionHold.groundBump = math.min(COLLISION.GROUND_BUMP_MAX,
          collisionHold.groundBump + COLLISION.GROUND_BUMP_RATE * bumpDt)
      else
        collisionHold.groundBump = collisionHold.groundBump * math.exp(-COLLISION.GROUND_BUMP_DECAY * bumpDt)
      end
      if collisionHold.groundBump > 0.0001 and neededAngle >= 0 then
        neededAngle = math.min(math.max(neededAngle, previousTarget) + collisionHold.groundBump,
          CAMERA_PITCH_MAX_RAD - elevationRad)
      end
      -- Hold a falling rise briefly before letting it go.
      local falling = neededAngle * previousTarget >= 0
        and math.abs(neededAngle) < math.abs(previousTarget)
      if not falling then
        collisionHold.liftTimer = COLLISION.RELEASE_HOLD
      elseif collisionHold.liftTimer > 0 then
        collisionHold.liftTimer = collisionHold.liftTimer - math.max(dt, 0)
        neededAngle, atLimit = previousTarget, collisionLiftAtLimit
      end
    end
  end
  collisionLiftAtLimit = atLimit
  collisionLiftComplete = complete
  collisionLiftTarget = neededAngle
  collisionHold.goal = elevationRad + neededAngle
  local springDt = math.max(dt, 0)

  -- Camera: critically damped spring towards the target, one frequency, no overshoot.
  local frequency = COLLISION.LIFT_FOLLOW_FREQUENCY
  local offset = collisionLiftAngleRad - collisionLiftTarget
  local decay = math.exp(-frequency * springDt)
  local springTerm = (collisionLiftVelocity + frequency * offset) * springDt
  collisionLiftAngleRad = collisionLiftTarget + (offset + springTerm) * decay
  collisionLiftVelocity = (collisionLiftVelocity - frequency * springTerm) * decay
  diagnostics.elevation = math.deg(elevationRad)
  diagnostics.liftNeeded = math.deg(neededAngle)
  diagnostics.liftCamera = math.deg(collisionLiftAngleRad)
  diagnostics.liftVelocity = math.deg(collisionLiftVelocity)
  diagnostics.liftAtLimit = atLimit
  -- Still short of the target: pitching fast into the ground stops dead on the clearance line
  -- instead of dipping in and bouncing back out. Already under it: climb back without sinking.
  local side = math.sign(collisionLiftTarget)
  local final = collisionHold.final
  if final and side ~= 0 and (collisionLiftTarget - collisionLiftAngleRad) * side > 0 then
    local keep = final - elevationRad
    local catch = collisionLiftTarget
    if (collisionLiftTarget - keep) * side > COLLISION.LIFT_SNAP_RAD then
      catch = collisionLiftTarget
        + (keep - collisionLiftTarget) * math.exp(-COLLISION.LIFT_CATCH_FREQUENCY * springDt)
    end
    if (catch - collisionLiftAngleRad) * side > 0 then
      collisionLiftAngleRad = catch
      collisionLiftVelocity = 0
    end
  end
  collisionHold.final = elevationRad + collisionLiftAngleRad

  if math.abs(collisionLiftAngleRad) < 0.0001 and math.abs(collisionLiftVelocity) < 0.0001
      and collisionLiftTarget == 0 then
    collisionLiftAngleRad = 0
    collisionLiftVelocity = 0
    collisionHold.final = elevationRad
    return
  end

  setLiftedOffset(collisionLiftAngleRad, elevationRad, offsetLength)
  desiredCameraPosition:set(targetPos + collisionLiftProbe)

  -- Rotate the view direction by the same vertical orbit so the framing is unchanged.
  local cosAngle = math.cos(collisionLiftAngleRad)
  local sinAngle = math.sin(collisionLiftAngleRad)
  local alongHorizontal = desiredCameraDirection:dot(collisionLiftHorizontal)
  local alongUp = desiredCameraDirection.y
  collisionLiftSide:set(
    desiredCameraDirection
      - collisionLiftHorizontal * alongHorizontal
      - WORLD_UP * alongUp
  )
  desiredCameraDirection:set(
    collisionLiftSide
      + collisionLiftHorizontal * (alongHorizontal * cosAngle - alongUp * sinAngle)
      + WORLD_UP * (alongHorizontal * sinAngle + alongUp * cosAngle)
  )
  desiredCameraDirection:normalize()
end

---@return boolean
local function isObstacleInFrontOfCamera()
  if collisionHasLastNearClipCenter then
    collisionEdgeDirection:set(
      collisionRayDestinations[1] - collisionLastNearClipCenter
    )
    local rayDistance = #collisionEdgeDirection
    if rayDistance > 0.0001
        and castCollisionRay(
          collisionLastNearClipCenter,
          collisionEdgeDirection,
          rayDistance
        ) < rayDistance then
      return true
    end
  end

  for i = 1, 4 do
    local cornerPos = collisionRayDestinations[i] ---@cast cornerPos -?
    local rayDest = collisionRayDestinations[i % 4 + 1] ---@cast rayDest -?
    collisionEdgeDirection:set(rayDest - cornerPos)
    local rayDistance = #collisionEdgeDirection
    if rayDistance > 0.0001
        and castCollisionRay(cornerPos, collisionEdgeDirection, rayDistance) < rayDistance then
      return true
    end
  end

  return false
end

---@param targetPos vec3
---@param desiredCameraPosition vec3
---@param desiredCameraDirection vec3
---@param dt number
---@return number @How much the camera was pulled in: corrected distance / desired distance.
local function applyCameraCollision(targetPos, desiredCameraPosition, desiredCameraDirection, dt)
  collisionRaysLeft = COLLISION.RAY_BUDGET

  local staticDistanceSquared = COLLISION.STATIC_DISTANCE * COLLISION.STATIC_DISTANCE
  local reuse = collisionReuse.hasPose
    and collisionReuse.age < COLLISION.REUSE_MAX_AGE
    and (collisionReuse.liftFinal or not isSmartCollision())
    and targetPos:distanceSquared(collisionReuse.target) < staticDistanceSquared
    and desiredCameraPosition:distanceSquared(collisionReuse.desired) < staticDistanceSquared
  -- Compare against the pose the answer was worked out for, not last frame's: slow movement
  -- (smoothing, a held key) stays under the threshold every frame but adds up.
  if reuse then
    collisionReuse.age = collisionReuse.age + math.max(dt, 0)
  else
    collisionReuse.age = 0
    collisionReuse.target:set(targetPos)
    collisionReuse.desired:set(desiredCameraPosition)
    collisionReuse.hasPose = true
  end

  updateArc(lookahead.targetArc, targetPos, dt)
  updateArc(lookahead.cameraArc, desiredCameraPosition, dt)
  if not isSmartCollision() then
    diagnostics.liftFirstSurface = 9
    diagnostics.liftJumps = 0
    diagnostics.elevation = 0.0
  end
  if reuse or not isSmartCollision() then
    lookahead.liftSide = 0
    lookahead.clear = false
    lookahead.pullIn = 0
    lookahead.hard = false
  end

  if isSmartCollision() then
    applySurfaceLift(targetPos, desiredCameraPosition, desiredCameraDirection, dt, reuse)
    if math.abs(collisionLiftTarget) > 0.000001 and not collisionLiftAtLimit then
      -- A ground/ceiling lift must not inherit a cached wall pull-in. Fresh wall rays decide
      -- whether a real obstacle still exists; otherwise the camera keeps its distance and rises.
      reuse = false
      collisionReuse.hitRegistered = false
      lookahead.pullIn = 0.0
    end
  end

  collisionDirection:set(desiredCameraPosition - targetPos)
  local directionLength = #collisionDirection ---@type number
  collisionLastDesiredDistance = directionLength
  if directionLength <= 0.0001 then
    collisionPullIn = 0
    collisionPullVelocity = 0
    collisionFovExtra = 0
    collisionHardPullIn = 0
    collisionSoftTime = 0
    collisionSoftHardened = false
    collisionPullWasSoft = false
    collisionHasLastNearClipCenter = false
    collisionUseRaycast = true
    return 1
  end

  -- A high shot, far enough out, stops casting the wall rays: up there they only find trees and
  -- banks beside the road. Low or near cameras keep every ray, and a car under cover (tunnel
  -- testing on) gets them all back once it has been under for a moment.
  local highShot = collisionDirection.y > runtimeConfig.collisionMaxHitHeight
    and directionLength > runtimeConfig.collisionIgnoreBeyondDistance
  if highShot and runtimeConfig.collisionTestTunnels then
    if isCarUnderCover(targetPos, targetPos.y + COLLISION.COVER_PROBE_HEIGHT) then
      collisionHold.coverTime = collisionHold.coverTime + math.max(dt, 0)
    else
      collisionHold.coverTime = 0.0
    end
  else
    collisionHold.coverTime = 0.0
  end
  local skipWalls = highShot and collisionHold.coverTime <= COLLISION.COVER_FALLBACK_DELAY

  local assumedNearClipDistance = COLLISION.ASSUMED_NEAR_CLIP_DISTANCE

  collisionCamDirection:set(desiredCameraDirection)
  local camDirectionLength = #collisionCamDirection
  if camDirectionLength > 0.0001 then
    collisionCamDirection:set(collisionCamDirection / camDirectionLength)
  else
    collisionCamDirection:set(collisionDirection * (-1 / directionLength))
  end

  WORLD_UP:cross(collisionCamDirection, collisionCamRight)
  local rightLength = #collisionCamRight
  if rightLength <= 0.0001 then
    collisionCamRight:set(1, 0, 0)
  else
    collisionCamRight:set(collisionCamRight / rightLength)
  end
  collisionCamDirection:cross(collisionCamRight, collisionCamUp)
  local upLength = #collisionCamUp
  if upLength <= 0.0001 then
    collisionCamUp:set(WORLD_UP)
  else
    collisionCamUp:set(collisionCamUp / upLength)
  end
  collisionCamRight:set(collisionCamRight * COLLISION.NEAR_CLIP_HALF_WIDTH)
  collisionCamUp:set(collisionCamUp * COLLISION.NEAR_CLIP_HALF_HEIGHT)

  collisionNearClipCenter:set(
    targetPos
      + collisionDirection
        * ((directionLength - assumedNearClipDistance) / directionLength)
  )

  collisionRayDestinations[1]:set(
    collisionNearClipCenter + collisionCamUp + collisionCamRight
  )
  collisionRayDestinations[2]:set(
    collisionNearClipCenter - collisionCamUp + collisionCamRight
  )
  collisionRayDestinations[3]:set(
    collisionNearClipCenter - collisionCamUp - collisionCamRight
  )
  collisionRayDestinations[4]:set(
    collisionNearClipCenter + collisionCamUp - collisionCamRight
  )

  -- Smart modes always cast the four corners: cheaper than the near-clip edge check plus corners.
  if skipWalls or reuse then
    collisionUseRaycast = false
  elseif isSmartCollision() then
    collisionUseRaycast = true
  elseif not collisionUseRaycast and isObstacleInFrontOfCamera() then
    collisionUseRaycast = true
  end

  local closestHit = directionLength ---@type number
  local hitRegistered = false
  local hardHit = false
  local wallCandidates = 0
  local wallPhysicsBacked = false
  local groundHit, topHit = false, false
  if reuse and not skipWalls then
    -- Only an actual wall hit carries over; with none, the desired distance (which zooming changes)
    -- is free, or a stale "hit" at the old distance would pull the camera in. A skipped wall pass
    -- never carries one over, and writes a clear cache below.
    hitRegistered = collisionReuse.hitRegistered
    hardHit = collisionReuse.hardHit
    if hitRegistered then
      closestHit = math.min(collisionReuse.closestHit, directionLength)
    end
  elseif collisionUseRaycast then
    -- Smart modes cast two opposite corners (top-right, bottom-left) instead of all four: walls
    -- are vertical and the lift handles ground, so the diagonal still covers both sides.
    for i = 1, 4, isSmartCollision() and 2 or 1 do
      local cornerPos = collisionRayDestinations[i]
      collisionRayStart:set(cornerPos - collisionDirection)
      local rayLimit = isSmartCollision() and directionLength or closestHit
      local hitDistance = castCollisionRay(
        collisionRayStart,
        collisionDirection,
        rayLimit
      )
      -- In smart modes ground and ceilings are the lift's job, never a reason to pull in, unless
      -- the lift is maxed out and still blocked. Only walls (or unreadable surfaces) pull in.
      if hitDistance < rayLimit and isSmartCollision() and not collisionLiftAtLimit then
        collisionWallHitPoint:set(collisionRayStart + collisionRayDirection * hitDistance)
        collisionEdgeDirection:set(collisionRayDirection)
        local surface, physicsBacked = classifySurfaceCached(
          cornerSurfaceCaches[i], collisionWallHitPoint, collisionEdgeDirection
        )
        if surface == 1 or surface == -1 then
          hitDistance = closestHit
        else
          -- Unreadable geometry is a valid obstacle but not corroboration: with no ray budget
          -- both corners would otherwise look like a confirmed broad wall.
          if surface == 0 then wallCandidates = wallCandidates + 1 end
          if physicsBacked then wallPhysicsBacked = true end
        end
      end
      -- Physics-shape modes only count what is low enough to be a wall beside the road: a line that
      -- passes through a tree trunk or a tall bank well above the car doesn't pull the camera in.
      if hitDistance < closestHit and car ~= nil and isPhysicsShapeCollision() then
        collisionWallProbe:set(collisionRayStart + collisionRayDirection * hitDistance)
        if collisionWallProbe.y - car.position.y > runtimeConfig.collisionMaxHitHeight then
          hitDistance = closestHit
        end
      end
      -- Smart modes: a low hit on the bottom corner alone is the floor coming up under the line.
      if hitDistance < closestHit and isSmartCollision() and car ~= nil then
        if i == 1 then
          topHit = true
        elseif not topHit then
          collisionWallProbe:set(collisionRayStart + collisionRayDirection * hitDistance)
          if collisionWallProbe.y - car.position.y < COLLISION.GROUND_HIT_MAX_HEIGHT then
            groundHit = true
            hitDistance = closestHit
          end
        end
      end
      if hitDistance < closestHit then
        closestHit = hitDistance
        hitRegistered = true
      end
    end
    closestHit = math.max(closestHit, math.min(runtimeConfig.collisionMinDistance, directionLength))
    hardHit = hitRegistered and (not isSmartCollision() or isPhysicsShapeCollision()
      or collisionLiftAtLimit or wallPhysicsBacked or wallCandidates >= 2)
  end

  if not reuse then collisionHold.groundHit = groundHit and not collisionHold.pitchingDown end
  collisionReuse.closestHit = closestHit
  collisionReuse.hitRegistered = hitRegistered
  collisionReuse.hardHit = hardHit
  if not hitRegistered then
    collisionUseRaycast = false
  end

  -- Ease the pull-in (how far in from the desired distance) rather than the distance itself, so
  -- zooming with no wall around is untouched. Bounded like the switch step, so one long frame
  -- cannot run the soft-harden timer, release hold or hit age.
  local stepDt = math.clamp(dt, 0.0, 0.1)
  local wallPullIn = directionLength - closestHit
  -- Only a hard-confirmed target can confirm the next hit. A softened tree pull-in must not
  -- promote itself into the fast wall path on the following frame.
  local expected = math.max(
    collisionHardPullIn,
    lookahead.hard and lookahead.pullIn or 0.0
  )
  local surprise = hitRegistered and wallPullIn > expected + math.max(
    COLLISION.WALL_MATCH_MIN, directionLength * COLLISION.WALL_MATCH_FRACTION
  )
  if surprise then
    collisionHold.wallTime = collisionHold.wallTime + stepDt
  elseif not reuse then
    collisionHold.wallTime = 0
  end
  local waiting = surprise and collisionHold.wallTime <= COLLISION.WALL_WAIT
  if waiting then wallPullIn = math.min(wallPullIn, expected) end
  -- A skipped wall pass ignores the predicted wall too, or the look-ahead would still pull in.
  local aheadPullIn = skipWalls and 0.0 or lookahead.pullIn
  local targetPullIn = math.max(
    wallPullIn,
    math.min(aheadPullIn, directionLength - runtimeConfig.collisionMinDistance)
  )

  if hardHit then
    collisionSoftTime = 0.0
    collisionSoftHardened = false
  elseif hitRegistered then
    collisionSoftTime = collisionSoftTime + stepDt
    if collisionSoftTime >= COLLISION.SOFT_HARDEN_TIME then collisionSoftHardened = true end
  else
    collisionSoftTime = 0.0
    collisionSoftHardened = false
  end
  local hardened = hitRegistered and not hardHit and not waiting and collisionSoftHardened
  local hardResponse = hardHit or hardened
  if hardResponse then
    collisionHardPullIn = wallPullIn
    collisionPullWasSoft = false
  end
  local inside = hardResponse and not waiting
  local softObstruction = not hardResponse and (
    (hitRegistered and not waiting)
    or (aheadPullIn > 0.0 and not lookahead.hard)
  )
  -- Keep the gentle limits while a soft correction releases, otherwise the return would snap out.
  local softResponse = softObstruction or (collisionPullWasSoft and targetPullIn < collisionPullIn)
  if softObstruction then
    collisionPullWasSoft = true
  elseif collisionPullIn <= targetPullIn + 0.0001 then
    collisionPullWasSoft = false
  end
  diagnostics.wallHit = hitRegistered
  if hitRegistered then realHitAge = 0.0 else realHitAge = realHitAge + stepDt end
  diagnostics.wallState = inside and 3 or waiting and 2
    or (softObstruction and 4) or (aheadPullIn > 0 and 1 or 0)
  -- Hold a falling pull-in briefly before letting it go.
  if targetPullIn >= collisionHold.pullIn then
    collisionHold.pullIn = targetPullIn
    collisionHold.pullTimer = COLLISION.PULL_RELEASE_HOLD
  elseif collisionHold.pullTimer > 0 and (hitRegistered or aheadPullIn > 0.0) then
    collisionHold.pullTimer = collisionHold.pullTimer - stepDt
    targetPullIn = collisionHold.pullIn
  else
    collisionHold.pullIn = targetPullIn
  end
  if stepDt > 0 then
    local integrateDt = math.min(stepDt, 0.1)
    -- Small hard hits stay snappy. Major hard reframes and soft visual-only obstructions have
    -- separate bounded springs, so neither a long wall nor a tree can teleport the camera.
    local major = inside and not softResponse and targetPullIn > math.max(
      COLLISION.PULL_MAJOR_MIN_GAP, directionLength * COLLISION.PULL_MAJOR_RATIO
    )
    local fast = inside and not major and COLLISION.PULL_FAST_FACTOR or 1
    local frequency = softResponse and COLLISION.PULL_SOFT_FREQUENCY
      or (major and COLLISION.PULL_MAJOR_FREQUENCY or COLLISION.PULL_FREQUENCY * fast)
    local offset = collisionPullIn - targetPullIn
    local decay = math.exp(-frequency * integrateDt)
    local springTerm = (collisionPullVelocity + frequency * offset) * integrateDt
    local springPullIn = targetPullIn + (offset + springTerm) * decay
    local springVelocity = (collisionPullVelocity - frequency * springTerm) * decay
    local maxSpeed = softResponse and COLLISION.PULL_SOFT_MAX_SPEED
      or (major and math.min(COLLISION.PULL_MAJOR_MAX_SPEED, math.max(directionLength * 1.5, 20.0))
      or math.max(COLLISION.PULL_MAX_SPEED, directionLength * COLLISION.PULL_MAX_SPEED_PER_METRE) * fast)
    local maxAcceleration = softResponse and COLLISION.PULL_SOFT_MAX_ACCELERATION
      or (major and COLLISION.PULL_MAJOR_MAX_ACCELERATION
      or COLLISION.PULL_MAX_ACCELERATION * (maxSpeed / COLLISION.PULL_MAX_SPEED))
    -- Backing out (the pull-in falling) is always calm, whatever pulled it in.
    if targetPullIn < collisionPullIn then
      frequency = math.min(frequency, COLLISION.PULL_RELEASE_FREQUENCY)
      maxSpeed = math.min(maxSpeed, math.max(COLLISION.PULL_RELEASE_MAX_SPEED,
        directionLength * COLLISION.PULL_RELEASE_SPEED_PER_METRE))
      maxAcceleration = math.min(maxAcceleration, COLLISION.PULL_RELEASE_MAX_ACCELERATION)
      offset = collisionPullIn - targetPullIn
      decay = math.exp(-frequency * integrateDt)
      springTerm = (collisionPullVelocity + frequency * offset) * integrateDt
      springPullIn = targetPullIn + (offset + springTerm) * decay
      springVelocity = (collisionPullVelocity - frequency * springTerm) * decay
    end
    local maxVelocityChange = maxAcceleration * integrateDt
    local velocity = math.clamp(
      math.clamp(
        springVelocity,
        collisionPullVelocity - maxVelocityChange,
        collisionPullVelocity + maxVelocityChange
      ),
      -maxSpeed,
      maxSpeed
    )
    local nextPullIn = velocity == springVelocity and springPullIn
      or collisionPullIn + velocity * integrateDt
    -- Once the wall target falls, inertia must not keep pulling inward. That was the floor shimmy:
    -- the wall was gone but the camera continued closing before the surface lift took over.
    if targetPullIn <= collisionPullIn and nextPullIn > collisionPullIn then
      nextPullIn = collisionPullIn
      velocity = math.min(velocity, 0.0)
    end
    local maxStep = maxSpeed * integrateDt
    collisionPullIn = math.clamp(nextPullIn, collisionPullIn - maxStep, collisionPullIn + maxStep)
    collisionPullVelocity = velocity
    -- Inside a hard wall by a little: no easing in, the camera goes straight to the near side of it.
    -- Soft obstructions never snap.
    local snap = math.max(COLLISION.WALL_SNAP_MIN, directionLength * COLLISION.WALL_SNAP_FRACTION)
    if inside and not softResponse and not major and collisionPullIn < targetPullIn
        and targetPullIn - collisionPullIn <= snap then
      collisionPullIn = targetPullIn
      collisionPullVelocity = 0
    end
  end
  collisionPullIn = math.clamp(
    collisionPullIn,
    0,
    math.max(0, directionLength - runtimeConfig.collisionMinDistance)
  )
  local smoothedDistance = directionLength - collisionPullIn

  collisionLastNearClipCenter:set(collisionNearClipCenter)
  collisionHasLastNearClipCenter = true
  if not reuse and isSmartCollision() then castLookahead() end

  collisionCorrectedPosition:set(
    targetPos
      + collisionDirection
        * ((smoothedDistance + assumedNearClipDistance) / directionLength)
  )
  desiredCameraPosition:set(collisionCorrectedPosition)
  return math.min(1, (smoothedDistance + assumedNearClipDistance) / directionLength)
end

---@param dt number
---@param targetCar ac.StateCar
---@param config OrbitCamConfig
---@param input OrbitCamInput
---@return OrbitCamPose?
function M.update(dt, targetCar, config, input)
  if targetCar == nil then return nil end

  applyRuntimeConfig(config)

  if not GROUP.switch.active and GROUP.switch.phase == 2 then GROUP.clearHeroSwitch() end

  if car == nil or currentCarIndex ~= targetCar.index then
    local nextIndex = targetCar.index or -1
    -- A Kept member, or a car visible in the user's view and in its dwell (state 9), is a nearby
    -- switch: preserve the rendered orbit and ease to it. Everything else recenters.
    local nearbySwitch = car ~= nil and GROUP.active
      and (GROUP.wasKept[nextIndex] or GROUP.state[nextIndex] == 9)
    if nearbySwitch then
      GROUP.preserveMembership = true
      GROUP.startHeroSwitch(currentCarIndex, nextIndex, finalCameraPosition, finalDirection, outputPose.fov)
    else
      GROUP.clearHeroSwitch()
    end
    car = targetCar
    currentCarIndex = nextIndex
    resetCameraState(runtimeConfig.keepViewOnCarSwitch or ac.getSim().isReplayActive or nearbySwitch)
  else
    car = targetCar
  end
  -- The user grabbing the camera mid-glide wins: land on their pose within the grab time.
  if GROUP.switch.active and input ~= nil and (input.yawStepRad ~= 0 or input.pitchStepRad ~= 0
      or input.zoomStep ~= 0 or input.zoomDistanceStep ~= 0 or input.zoomFovStep ~= 0
      or input.zoomDollyStep ~= 0) then
    GROUP.grabHeroSwitch()
  end

  if not orbitInitialized then
    orbitPitchRad = runtimeConfig.cameraPitchRad
    displayedPitchRad = orbitPitchRad
    orbitYawRad = 0
    displayedYawRad = 0
    orbitDistance = runtimeConfig.cameraDistance
    displayedDistance = orbitDistance
    orbitTanHalfFov = fovToTanHalf(runtimeConfig.cameraFov)
    displayedTanHalfFov = orbitTanHalfFov
    orbitInitialized = true
  end

  local carSpeed = math.abs(car.speedMs)

  collisionCarUp:set(car.up)
  local carHeading = lastValidCarHeading
  if not planarHeading(car.look, carHeading) then
    carHeading = headingInitialized and headingReference or lastValidCarHeading
  end

  local carPosition = car.transform.position
  local targetPos = tmpTargetPos
  targetPos:set(
    carPosition.x,
    carPosition.y + runtimeConfig.cameraTargetHeightOffset,
    carPosition.z
  )
  updateAabbReferences()
  updateRearReference()
  local replayActive = ac.getSim().isReplayActive
  local replayHold = shouldHoldReplayCamera(ac.getSim(), targetPos, carHeading, carSpeed, dt)
  diagnostics.replayHold = replayHold
  -- A replay does not always report the car's speed: a paused, scrubbed or spectated replay can
  -- keep the last live value while the car stands still, which pins the speed extras (wider
  -- lens, higher aim) at full and leaves the camera ultra-wide. Cap the speed they see by how
  -- far the car actually moved, smoothed so one long frame cannot spike the cap.
  if replayActive then
    local moveSpeed = diagnostics.carMove / math.max(dt, 1e-6) -- metres per second
    if moveSpeed ~= moveSpeed then moveSpeed = 0.0 end -- never propagate a NaN
    if replayMoveSpeed == nil then
      replayMoveSpeed = moveSpeed
    else
      replayMoveSpeed = replayMoveSpeed
        + (moveSpeed - replayMoveSpeed) * (1 - math.exp(-T.SPEED_SMOOTHING * math.max(dt, 0)))
    end
    carSpeed = math.min(carSpeed, replayMoveSpeed)
  end
  -- A held frame is a step through the replay, not motion: the car jumped, but it is not travelling
  -- at the speed recorded on the frame it landed on. Stepping frame by frame otherwise blips the
  -- speed extras (lens +40°, distance in, aim up) on for that one frame and straight back again.
  if replayHold then carSpeed = 0 end
  if smoothedSpeed == nil then
    smoothedSpeed = carSpeed
  else
    local change = (carSpeed - smoothedSpeed)
      * (1 - math.exp(-T.SPEED_SMOOTHING * math.max(dt, 0)))
    -- Slew a step in the reported speed instead of snapping the camera on it.
    local maxDelta = T.SPEED_SLEW * math.max(dt, 0)
    smoothedSpeed = smoothedSpeed + math.clamp(change, -maxDelta, maxDelta)
  end
  effectiveRelaxation = getEffectiveRelaxation(carSpeed)
  if replayHold then
    holdCameraToCar(targetPos, carHeading)
  else
    handleLockedCameraHemisphere(targetPos, dt, replayActive)
    updateMovementHeading(targetPos, carHeading, dt, replayActive)
    tmpHorizontal:set(headingReference.x, 0, headingReference.z)
    if #tmpHorizontal > 0.0001 then
      tmpHorizontal:normalize()
      replayHoldYawRad = signedHeadingError(carHeading, tmpHorizontal)
    end
  end

  input = input or {}
  local manualYawStepRad = tonumber(input.yawStepRad) or 0.0
  local manualPitchStepRad = tonumber(input.pitchStepRad) or 0.0
  local zoomStep = tonumber(input.zoomStep) or 0.0
  local zoomDistanceStep = tonumber(input.zoomDistanceStep) or 0.0
  local zoomFovStep = tonumber(input.zoomFovStep) or 0.0
  local zoomDollyStep = tonumber(input.zoomDollyStep) or 0.0
  local recenterPressed = input.recenterPressed == true
  local recenterKeepValuesPressed = input.recenterKeepValuesPressed == true

  updateControlButtons(
    targetPos,
    carHeading,
    recenterPressed,
    recenterKeepValuesPressed
  )

  local manualRotationActive = math.abs(manualYawStepRad) > INPUT_ANGLE_EPSILON_RAD
    or math.abs(manualPitchStepRad) > INPUT_ANGLE_EPSILON_RAD
  if manualRotationActive
      or math.abs(zoomStep) > INPUT_ANGLE_EPSILON_RAD
      or math.abs(zoomDistanceStep) > INPUT_ANGLE_EPSILON_RAD
      or math.abs(zoomFovStep) > INPUT_ANGLE_EPSILON_RAD
      or math.abs(zoomDollyStep) > INPUT_ANGLE_EPSILON_RAD then
    cameraOrbitActive = true
  end

  -- Input edits what the user sees. Pitching into the ground (or a ceiling) that holds the camera
  -- is dropped: the lift stays, the camera stays clear, and the pitch doesn't wind away unseen.
  -- Pitching away from it first takes on the real camera pitch, so the first nudge moves the
  -- camera instead of winding back an offset hidden in the ground. Zooming while a wall holds the
  -- camera in does the same with the distance. Without input the requested position is kept, and
  -- the camera returns to it once clear.
  -- The floor rise (a bottom-corner graze) is only a guess, not a surface the lift found: pitching
  -- down cancels it, and it never blocks the input.
  if manualPitchStepRad < -INPUT_ANGLE_EPSILON_RAD and collisionHold.groundBump > 0 then
    collisionLiftTarget = math.max(0, collisionLiftTarget - collisionHold.groundBump)
    collisionHold.groundBump = 0
    collisionHold.groundHit = false
    collisionHold.liftTimer = 0
    collisionReuse.hasPose = false
  end
  local liftHolding = math.abs(collisionLiftTarget) > INPUT_ANGLE_EPSILON_RAD
    and collisionLiftTarget
    or collisionLiftAngleRad
  if liftHolding * manualPitchStepRad < 0 then
    manualPitchStepRad = 0
  end
  if math.abs(manualPitchStepRad) > INPUT_ANGLE_EPSILON_RAD
      and collisionLiftAngleRad * manualPitchStepRad > 0 then
    displayedPitchRad = math.clamp(
      displayedPitchRad + collisionLiftAngleRad,
      CAMERA_PITCH_MIN_RAD,
      CAMERA_PITCH_MAX_RAD
    )
    orbitPitchRad = displayedPitchRad
    collisionLiftAngleRad = 0
    collisionLiftVelocity = 0
    collisionLiftTarget = 0
    collisionLiftComplete = true
    collisionHold.liftTimer = 0
    collisionReuse.hasPose = false
  end
  local zoomInputActive = math.abs(zoomStep) > INPUT_ANGLE_EPSILON_RAD
    or math.abs(zoomDistanceStep) > INPUT_ANGLE_EPSILON_RAD
    or math.abs(zoomFovStep) > INPUT_ANGLE_EPSILON_RAD
    or math.abs(zoomDollyStep) > INPUT_ANGLE_EPSILON_RAD
  -- Sticky: the user asked to go low, so the floor rise stays off until they pitch back up.
  if manualPitchStepRad < -INPUT_ANGLE_EPSILON_RAD then
    collisionHold.pitchingDown = true
  elseif manualPitchStepRad > INPUT_ANGLE_EPSILON_RAD then
    collisionHold.pitchingDown = false
  end
  if zoomInputActive and collisionPullIn > 0.001 and collisionLastDesiredDistance > 0.001 then
    local pullRatio = math.clamp(
      (collisionLastDesiredDistance - collisionPullIn) / collisionLastDesiredDistance,
      0.01,
      1
    )
    orbitDistance = clampDistance(displayedDistance * pullRatio)
    displayedDistance = orbitDistance
    if runtimeConfig.collisionKeepSubjectSize then
      orbitTanHalfFov = math.min(displayedTanHalfFov / pullRatio, MANUAL_TAN_HALF_FOV_MAX)
      displayedTanHalfFov = orbitTanHalfFov
    end
    collisionPullIn = 0
    collisionPullVelocity = 0
    collisionFovExtra = 0
    collisionHardPullIn = 0
    collisionSoftTime = 0
    collisionSoftHardened = false
    collisionPullWasSoft = false
    collisionHold.pullIn = 0
    collisionHold.pullTimer = 0
    collisionHold.wallTime = 0
    collisionReuse.hasPose = false
  end

  orbitYawRad = wrapAngle(orbitYawRad + manualYawStepRad)
  orbitPitchRad = math.clamp(
    orbitPitchRad + manualPitchStepRad,
    CAMERA_PITCH_MIN_RAD,
    CAMERA_PITCH_MAX_RAD
  )

  if math.abs(manualYawStepRad) > INPUT_ANGLE_EPSILON_RAD then
    accumulatedManualYawRad = accumulatedManualYawRad + manualYawStepRad
  end
  if math.abs(accumulatedManualYawRad) > T.MANUAL_YAW_LOCK_THRESHOLD_RAD then
    lockCamera = true
  end

  -- Long frames (loading, alt-tab) integrate over a bounded step instead of snapping the view.
  local frameDt = math.min(math.max(dt, 0), 0.1)
  local rotationSmoothingT = 1 - math.exp(-8 * frameDt) -- 8/s, frame-rate independent
  local maxRenderedYawSpeedRadPerSec = manualRotationActive and 1000 or 4.5
  local yawErrorRad = shortestAngleDifference(displayedYawRad, orbitYawRad)
  local renderedYawStepRad = math.clamp(
    yawErrorRad * rotationSmoothingT,
    -maxRenderedYawSpeedRadPerSec * dt,
    maxRenderedYawSpeedRadPerSec * dt
  )

  displayedYawRad = wrapAngle(displayedYawRad + renderedYawStepRad)
  displayedPitchRad = math.clamp(
    displayedPitchRad + (orbitPitchRad - displayedPitchRad) * rotationSmoothingT,
    CAMERA_PITCH_MIN_RAD,
    CAMERA_PITCH_MAX_RAD
  )

  orbitDistance = clampDistance(
    orbitDistance
      + zoomStep * 0.1 * lastAppliedFov
      + zoomDistanceStep
  )
  applyFovZoom(zoomFovStep)
  applyDollyZoom(zoomDollyStep)

  -- Smoothed in log space so a dolly zoom keeps distance * tan(fov / 2) constant mid-transition.
  local distanceSmoothingT = 1 - math.exp(-8 * frameDt) -- same rate as the rotation above
  displayedDistance = displayedDistance
    * (orbitDistance / displayedDistance) ^ distanceSmoothingT
  displayedTanHalfFov = displayedTanHalfFov
    * (orbitTanHalfFov / displayedTanHalfFov) ^ distanceSmoothingT

  updateDynamicPitchState(smoothedSpeed, manualRotationActive, dt)

  angleAxisQuat:setAngleAxis(displayedYawRad, WORLD_UP)
  headingReference:rotate(angleAxisQuat, normalOrbitForward)
  normalOrbitForward:normalize()

  updateGlanceForward(
    dt,
    input,
    carHeading,
    car.velocity,
    normalOrbitForward,
    orbitForward
  )

  -- Both from the smoothed distance: the zoom target jumps a whole wheel notch at once, and using
  -- it here made the speed-FOV compensation jump (and bounce) ahead of the zoom smoothing.
  local dynamicFov, dynamicDistance = calculateDynamicFovAndDistance(
    displayedDistance,
    displayedDistance,
    smoothedSpeed,
    targetPos
  )
  local horizontalDistance, verticalDistance = orbitOffset(dynamicDistance, displayedPitchRad)

  baseCameraPosition:set(
    targetPos.x - orbitForward.x * horizontalDistance,
    targetPos.y - orbitForward.y * horizontalDistance + verticalDistance,
    targetPos.z - orbitForward.z * horizontalDistance
  )

  local heightOffset = calculateDynamicHeight(smoothedSpeed)
  finalCameraPosition:set(
    baseCameraPosition.x,
    baseCameraPosition.y + heightOffset,
    baseCameraPosition.z
  )

  targetPos:sub(finalCameraPosition, baseDirection)
  if #baseDirection > 0.0001 then
    baseDirection:normalize()
  else
    baseDirection:set(orbitForward)
  end

  local cameraSide = ac.getCameraSide()
  if cameraSide ~= nil then
    local handDot = cameraSide.x * baseDirection.z - cameraSide.z * baseDirection.x
    if math.abs(handDot) > 0.5 then GROUP_HAND = handDot > 0 and 1 or -1 end
  end

  local windowSize = ac.getSim().windowSize
  local aspect = windowSize.y > 0.0001 and windowSize.x / windowSize.y or 1.0

  -- Look up at speed goes first so the group aim, dead zone and hero snap see the tilted picture.
  -- The limit uses the lens and distance before the group widens them (the group's own lens never
  -- fed it: it reads displayedTanHalfFov); pre-group distance is the nearer, more cautious one.
  local dynamicPitchAngleRad = 0.0
  if dynamicPitchBlend > 0.0001 and runtimeConfig.dynamicPitchAtSpeedRad > 0 then
    local pitchLimitRad = calculateDynamicPitchLimit(
      targetPos, tanHalfToFov(displayedTanHalfFov), displayedPitchRad, dynamicDistance
    )
    dynamicPitchAngleRad = -math.min(runtimeConfig.dynamicPitchAtSpeedRad, pitchLimitRad) * dynamicPitchBlend
  end
  GROUP.tiltRad = dynamicPitchAngleRad
  GROUP.tilt()

  if GROUP.switch.active then
    GROUP.switch.fallbackPosition:set(finalCameraPosition)
    GROUP.switch.fallbackDirection:set(baseDirection)
    GROUP.switch.fallbackFov = dynamicFov
  end

  -- Group framing: keep nearby cars in the frame too. Always on: a lone car is framed by the same
  -- composition, and groupEnabled only decides whether other cars may join it.
  dynamicFov, dynamicDistance = GROUP.step(
    dt, frameDt, targetPos, aspect, dynamicFov, dynamicDistance, heightOffset
  )

  -- A nearby hero switch glides the proposed pose before collision, then obeys the same hard
  -- hero-zone and scale rules as every other frame. Collision remains the final safety pass.
  finalDirection:set(baseDirection)
  dynamicFov = GROUP.applyHeroSwitch(dt, aspect, dynamicFov)
  if not GROUP.switch.active then GROUP.clampHeroCenter(dynamicFov, aspect) end
  finalDirection:set(baseDirection)

  local collisionEnabled =
    supportsCollisions
    and runtimeConfig.collisionHandlingMethod ~= COLLISION.HANDLING_DISABLED
    and (
      not runtimeConfig.disableCollisionWhenRecentered
      or cameraOrbitActive
    )
  diagnostics.liftExit = 0
  diagnostics.liftNeeded = 0
  diagnostics.liftCamera = 0
  diagnostics.liftVelocity = 0
  diagnostics.liftAtLimit = false
  diagnostics.wallHit = false
  diagnostics.wallState = 0
  diagnostics.pullIn = 1
  collisionRayCount = 0

  local targetFov = dynamicFov
  if collisionEnabled then
    local pullInRatio = applyCameraCollision(targetPos, finalCameraPosition, finalDirection, dt)
    diagnostics.pullIn = pullInRatio
    if runtimeConfig.collisionKeepSubjectSize and pullInRatio < 1 then
      targetFov = math.max(dynamicFov, tanHalfToFov(math.min(
        fovToTanHalf(dynamicFov) / math.max(pullInRatio, 0.0001),
        fovToTanHalf(runtimeConfig.collisionMaxFov)
      )))
    end
  else
    resetCollisionState()
  end
  local targetFovExtra = math.clamp(targetFov - dynamicFov, 0.0,
    math.max(runtimeConfig.collisionMaxFov - dynamicFov, 0.0))
  local fovGain = 1.0 - math.exp(-math.max(dt, 0) / COLLISION.FOV_DAMPING)
  collisionFovExtra = collisionFovExtra + (targetFovExtra - collisionFovExtra) * fovGain
  local outputFov = dynamicFov + collisionFovExtra

  -- Collision owns the final safe position. Hero framing may adjust direction afterward, but it
  -- must never undo a ground lift or wall pull-in.
  if GROUP.active then
    local sx, sy, sz = finalDirection.x, finalDirection.y, finalDirection.z
    GROUP.clampHeroCenter(outputFov, aspect, finalDirection)
    if GROUP.switch.active then
      -- Mid-glide the clamp fades in with the glide, like the one in applyHeroSwitch.
      local w = GROUP.switch.glide
      local x, y, z = sx + (finalDirection.x - sx) * w, sy + (finalDirection.y - sy) * w,
        sz + (finalDirection.z - sz) * w
      local length = math.sqrt(x * x + y * y + z * z)
      if length > 0.0001 then finalDirection:set(x / length, y / length, z / length) end
    end
    GROUP.publish(outputFov, aspect)
  end
  if GROUP.switch.active then
    -- Collision and the final Hero clamp may have changed the rendered pose after the glide cap.
    -- Measure next frame's allowed movement from what the player actually saw.
    GROUP.switch.lastPosition:set(finalCameraPosition)
    GROUP.switch.lastDirection:set(finalDirection)
  end

  if GROUP.active and GROUP.any then
    GROUP.share = GROUP.framing.frameShare(GROUP.minX, GROUP.minY, GROUP.maxX, GROUP.maxY)
  else
    GROUP.share = 0.0
  end

  outputPose.position:set(finalCameraPosition)
  outputPose.direction:set(finalDirection)
  outputPose.up:set(WORLD_UP)
  outputPose.fov = outputFov
  outputPose.currentPitch = math.deg(displayedPitchRad + dynamicPitchAngleRad)
  outputPose.currentDistance = dynamicDistance
  outputPose.currentFov = outputFov
  outputPose.currentHeight = runtimeConfig.cameraTargetHeightOffset + heightOffset
  outputPose.orbitPitch = math.deg(orbitPitchRad)
  outputPose.orbitDistance = orbitDistance
  outputPose.orbitFov = tanHalfToFov(orbitTanHalfFov)
  lastAppliedFov = outputFov
  diagnostics.frame = (diagnostics.frame + 1) % 4294967296
  diagnostics.dt = dt
  diagnostics.carSpeed = carSpeed
  local cameraDistanceX = finalCameraPosition.x - targetPos.x
  local cameraDistanceY = finalCameraPosition.y - targetPos.y
  local cameraDistanceZ = finalCameraPosition.z - targetPos.z
  diagnostics.cameraDistance = math.sqrt(
    cameraDistanceX * cameraDistanceX + cameraDistanceY * cameraDistanceY
      + cameraDistanceZ * cameraDistanceZ
  )
  diagnostics.fov = outputFov
  diagnostics.rays = collisionRayCount
  diagnostics.groupExtraFov = GROUP.fovExtra
  diagnostics.groupExtraDistance = GROUP.distanceExtra
  diagnostics.groupScaleDistance = GROUP.scaleDistanceExtra
  diagnostics.groupAimX = GROUP.aimX
  diagnostics.groupAimY = GROUP.aimY
  diagnostics.groupShare = GROUP.share
  diagnostics.groupHeroOverflow = GROUP.heroOverflow
  diagnostics.groupHeroViolation = GROUP.heroViolation
  diagnostics.groupKept = GROUP.kept
  diagnostics.groupWeightSum = GROUP.weightSum
  diagnostics.groupStage = GROUP.stage
  diagnostics.orbitYaw = math.deg(orbitYawRad)
  diagnostics.groupBaseTgtX = GROUP.baseTarget.x
  diagnostics.groupBaseTgtY = GROUP.baseTarget.y
  diagnostics.groupBaseTgtZ = GROUP.baseTarget.z
  diagnostics.groupVelocityX = GROUP.velocity.x
  diagnostics.groupVelocityY = GROUP.velocity.y
  diagnostics.groupVelocityZ = GROUP.velocity.z
  diagnostics.groupLeadWeight = GROUP.leadWeight
  diagnostics.groupProjectedSpeed = GROUP.projectedSpeed
  diagnostics.groupLeadDeadband = GROUP.leadDeadband
  diagnostics.groupLeadGate = GROUP.leadGate
  diagnostics.groupLeadDegrees = GROUP.leadDegrees
  diagnostics.groupLeadX = GROUP.leadX
  diagnostics.groupLeadY = GROUP.leadY
  diagnostics.groupFovTarget = GROUP.fovTarget
  diagnostics.groupFovBeforeScale = GROUP.fovBeforeScale
  diagnostics.groupFovAfterScale = GROUP.fovAfterScale
  diagnostics.heroScaleRef = GROUP.heroScaleRef
  diagnostics.heroScaleActual = GROUP.heroScaleActual
  diagnostics.aabbMinXOwner = GROUP.aabbMinXOwner
  diagnostics.aabbMinYOwner = GROUP.aabbMinYOwner
  diagnostics.aabbMaxXOwner = GROUP.aabbMaxXOwner
  diagnostics.aabbMaxYOwner = GROUP.aabbMaxYOwner
  diagnostics.heroSwitchFrom = GROUP.switch.fromHero
  diagnostics.heroSwitchTo = GROUP.switch.toHero
  diagnostics.heroSwitchPhase = GROUP.switch.phase
  diagnostics.heroSwitchGlide = GROUP.switch.glide
  diagnostics.framingFallback = GROUP.framingFallback

  outputPose.groupActive = GROUP.active
  outputPose.groupN = GROUP.n
  outputPose.groupHero = GROUP.hero
  outputPose.groupTgt:set(GROUP.aimTarget)
  outputPose.groupBaseTgt:set(GROUP.baseTarget)
  outputPose.groupFov = outputFov
  outputPose.groupDistance = dynamicDistance
  if GROUP.active then
    outputPose.groupAabbMinX = GROUP.minX
    outputPose.groupAabbMinY = GROUP.minY
    outputPose.groupAabbMaxX = GROUP.maxX
    outputPose.groupAabbMaxY = GROUP.maxY
    outputPose.groupAabbMinXOwner = GROUP.aabbMinXOwner
    outputPose.groupAabbMinYOwner = GROUP.aabbMinYOwner
    outputPose.groupAabbMaxXOwner = GROUP.aabbMaxXOwner
    outputPose.groupAabbMaxYOwner = GROUP.aabbMaxYOwner
  else
    outputPose.groupAabbMinX = 0.0
    outputPose.groupAabbMinY = 0.0
    outputPose.groupAabbMaxX = 0.0
    outputPose.groupAabbMaxY = 0.0
    outputPose.groupAabbMinXOwner = -1
    outputPose.groupAabbMinYOwner = -1
    outputPose.groupAabbMaxXOwner = -1
    outputPose.groupAabbMaxYOwner = -1
  end
  for i = 0, GROUP.MAX_CARS - 1 do
    outputPose.groupWeight[i] = GROUP.weight[i] or 0.0
    outputPose.groupState[i] = GROUP.state[i] or 0
    outputPose.groupViewEdge[i] = GROUP.viewEdge[i] or 0.0
    outputPose.groupJoinReason[i] = GROUP.joinReason[i] or 0
    outputPose.groupDwell[i] = GROUP.dwell[i] or 0.0
  end

  return outputPose
end

---@param keepView boolean?
function M.reset(keepView)
  GROUP.clearHeroSwitch()
  resetCameraState(keepView)
end

-- Replay seeks and car changes should keep the framing the user set up.
ac.onReplay(function()
  GROUP.clearHeroSwitch()
  resetCameraState(true)
end)

return M