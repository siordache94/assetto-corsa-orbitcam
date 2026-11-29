-- Collision diagnostics: per-frame numbers from the camera script, a live graph of the
-- ground lift, and a recorder that saves the last few seconds to a CSV for debugging.
local theme = require('modules/theme')

local M = {}

---@type OrbitCamSettingsModule?
local Settings = nil

local enabledStorage = ac.storage('orbitcam.diagnosticsEnabled', 0) --[[@as ac.StoredValue]]
local appLoadCountStorage = ac.storage('orbitcam.appLoadCount', 0) --[[@as ac.StoredValue]]
local cameraReloadCountStorage = ac.storage('orbitcam.cameraReloadCount', 0) --[[@as ac.StoredValue]]
local appLoadCount = tonumber(appLoadCountStorage:get()) or 0
local cameraReloadCount = tonumber(cameraReloadCountStorage:get()) or 0
local appLoadMs = 0.0
local cameraLoadMs = 0.0

---@return boolean
function M.isEnabled()
  return enabledStorage:get() == 1
end

---@param settings OrbitCamSettingsModule
function M.setSettings(settings)
  Settings = settings
end

-- Reload logging is event-only: ordinary frames never read the clock or write storage.
---@param startedClock number
function M.onAppLoaded(startedClock)
  local now = os.preciseClock()
  appLoadCount = appLoadCount + 1
  appLoadCountStorage:set(appLoadCount)
  appLoadMs = math.max((now - startedClock) * 1000, 0)
  ac.log(string.format('[OrbitCam] app load #%d at %.3f s, %.1f ms', appLoadCount, now, appLoadMs))
end

---@param loadMs number?
function M.onCameraReloaded(loadMs)
  local now = os.preciseClock()
  cameraReloadCount = cameraReloadCount + 1
  cameraReloadCountStorage:set(cameraReloadCount)
  cameraLoadMs = loadMs or 0.0
  ac.log(string.format(
    '[OrbitCam] camera reload #%d at %.3f s, load %.1f ms', cameraReloadCount, now, cameraLoadMs
  ))
end

local RECORD_SECONDS = 10
local GRAPH_SECONDS = 5
local MAX_ROWS = 4000
local RECORDING_PREFIX = 'orbitcam-'
-- The graph's width is fixed rather than ui.availableSpaceX(): feeding the window's own width back
-- into its content made the window grow a little on every redraw and never shrink again.
local GRAPH_WIDTH = 560
-- Live text is unreadable faster than this, and every rebuild is a new string.
local TEXT_REFRESH_SECONDS = 0.1

local COLUMNS = {
  'diagFrame', 'diagDt', 'diagCarSpeed', 'diagElevation', 'diagLiftNeeded', 'diagLiftCamera',
  'diagLiftVelocity', 'diagLiftAtLimit', 'diagLiftExit', 'diagLiftJumps', 'diagLiftFirstSurface',
  'diagWallHit', 'diagPullIn', 'diagCameraDistance', 'diagFov', 'diagRays', 'orbitPitch',
  'diagReplayHold', 'diagCarMove', 'diagWallState',
  'groupActive', 'groupN', 'groupHero', 'groupFov', 'groupDistance',
  'groupAabbMinX', 'groupAabbMinY', 'groupAabbMaxX', 'groupAabbMaxY',
  'diagGroupExtraFov', 'diagGroupExtraDistance', 'diagGroupScaleDistance', 'diagGroupAimX', 'diagGroupAimY',
  'diagGroupShare', 'diagGroupHeroOverflow', 'diagGroupHeroViolation', 'diagGroupKept', 'diagGroupWeightSum',
  'diagGroupStage', 'groupWeights',
  'groupInnerRadius', 'groupOuterRadius', 'groupMaxCars', 'groupSafeFrame', 'groupFovSoftMax',
  'groupHeroZone', 'groupDeadZone', 'groupSoftZone', 'groupHardMargin', 'groupAimDamping',
  'groupFovDamping', 'groupDistanceDamping', 'groupLookahead', 'groupHysteresis', 'groupEnabled',
  'groupDeadOffsetX', 'groupDeadOffsetY', 'groupDeadScaleX', 'groupDeadScaleY',
  'groupSoftOffsetX', 'groupSoftOffsetY', 'groupSoftScaleX', 'groupSoftScaleY',
  'groupHardOffsetX', 'groupHardOffsetY', 'groupHardScaleX', 'groupHardScaleY',
  'groupHeroOffsetX', 'groupHeroOffsetY', 'groupHeroScaleX', 'groupHeroScaleY',
  -- Appended so every existing CSV column keeps its position.
  'groupBaseTgtX', 'groupBaseTgtY', 'groupBaseTgtZ',
  'diagGroupVelocityX', 'diagGroupVelocityY', 'diagGroupVelocityZ',
  'diagGroupLeadWeight', 'diagGroupProjectedSpeed', 'diagGroupLeadDeadband', 'diagGroupLeadGate',
  'diagGroupLeadDegrees', 'diagGroupLeadX', 'diagGroupLeadY',
  'diagGroupFovTarget', 'diagGroupFovBeforeScale', 'diagGroupFovAfterScale',
  'diagHeroScaleRef', 'diagHeroScaleActual',
  'groupAabbMinXOwner', 'groupAabbMinYOwner', 'groupAabbMaxXOwner', 'groupAabbMaxYOwner',
  'diagHeroSwitchFrom', 'diagHeroSwitchTo', 'diagHeroSwitchPhase', 'diagHeroSwitchGlide',
  'diagCameraLoadMs', 'diagFramingFallback',
  'groupTgtX', 'groupTgtY', 'groupTgtZ', 'diagSampleMs', 'groupViewEdges',
  'cameraLowSpeedStabilization',
  'diagOrbitYaw', 'groupJoinReasons', 'groupDwells',
  'camPosX', 'camPosY', 'camPosZ', 'camDirX', 'camDirY', 'camDirZ',
}
local LOCAL_COLUMNS = {
  groupTgtX = true, groupTgtY = true, groupTgtZ = true, diagSampleMs = true, groupViewEdges = true,
  groupJoinReasons = true, groupDwells = true,
  camPosX = true, camPosY = true, camPosZ = true, camDirX = true, camDirY = true, camDirZ = true,
}
local SETTINGS_KEYS = {
  cameraLowSpeedStabilization = true,
  groupInnerRadius = true, groupOuterRadius = true, groupMaxCars = true, groupSafeFrame = true,
  groupFovSoftMax = true, groupHeroZone = true, groupDeadZone = true, groupSoftZone = true,
  groupHardMargin = true, groupAimDamping = true, groupFovDamping = true,
  groupDistanceDamping = true, groupLookahead = true, groupHysteresis = true, groupEnabled = true,
  groupDeadOffsetX = true, groupDeadOffsetY = true, groupDeadScaleX = true, groupDeadScaleY = true,
  groupSoftOffsetX = true, groupSoftOffsetY = true, groupSoftScaleX = true, groupSoftScaleY = true,
  groupHardOffsetX = true, groupHardOffsetY = true, groupHardScaleX = true, groupHardScaleY = true,
  groupHeroOffsetX = true, groupHeroOffsetY = true, groupHeroScaleX = true, groupHeroScaleY = true,
}

-- Sampling classifies the columns once, so the per-frame loop copies without comparing names.
local BRIDGE_COLUMNS = {}
local PUBLISHED_COLUMNS = {}
for i = 1, #COLUMNS do
  local key = COLUMNS[i]
  if SETTINGS_KEYS[key] then
    PUBLISHED_COLUMNS[#PUBLISHED_COLUMNS + 1] = key
  elseif not LOCAL_COLUMNS[key] and key ~= 'groupWeights' then
    BRIDGE_COLUMNS[#BRIDGE_COLUMNS + 1] = key
  end
end

-- Missing producer fields are expected while the two scripts are updated independently.
local BRIDGE_DEFAULTS = {
  groupAabbMinXOwner = -1, groupAabbMinYOwner = -1,
  groupAabbMaxXOwner = -1, groupAabbMaxYOwner = -1,
  diagHeroSwitchFrom = -1, diagHeroSwitchTo = -1,
  diagFramingFallback = false,
}
local INT_COLUMNS = {
  diagFrame = true, diagRays = true, diagLiftExit = true, diagLiftJumps = true,
  diagLiftFirstSurface = true, diagWallState = true, groupN = true, groupHero = true,
  diagGroupKept = true, diagGroupStage = true, groupMaxCars = true,
  diagGroupLeadGate = true,
  groupAabbMinXOwner = true, groupAabbMinYOwner = true,
  groupAabbMaxXOwner = true, groupAabbMaxYOwner = true,
  diagHeroSwitchFrom = true, diagHeroSwitchTo = true, diagHeroSwitchPhase = true,
}
local LIFT_EXITS = {
  [0] = 'not run', [1] = 'clear', [2] = 'wall', [3] = 'surface changed',
  [4] = 'at rise limit', [5] = 'out of jumps', [6] = 'stalled', [7] = 'ray budget (continues next frame)',
  [8] = 'nothing moved, reused', [9] = 'own spot clear, let go',
}
local WALL_STATES = {
  [0] = 'none', [1] = 'expected ahead', [2] = 'waiting out (thin?)', [3] = 'inside, fixing fast',
  [4] = 'soft visual obstruction',
}
local SURFACES = { [-1] = 'ceiling', [0] = 'wall', [1] = 'ground', [2] = 'unreadable', [9] = 'none' }
local GROUP_STAGES = { [0] = 'settled', [1] = 'aim', [2] = 'FOV', [3] = 'distance' }
local LEAD_GATES = {
  [0] = 'pass', [1] = 'no visible box', [2] = 'target behind', [3] = 'non-positive dt',
  [4] = 'solo', [5] = 'no context weight', [6] = 'replay hold', [7] = 'below deadband',
}
local SWITCH_PHASES = { [0] = 'none', [1] = 'gliding', [2] = 'completed' }

---@param value integer?
---@return string
local function carLabel(value)
  return value ~= nil and value >= 0 and string.format('#%d', value) or 'none'
end

local rows = {}
local firstRow = 1
local rowCount = 0
-- Reused whenever the weight text is rebuilt (tab and CSV), not per sample.
local weightsParts = {}
local lastFrame = nil
local time = 0.0
local lastSavedPath = nil
local lastSaveFailed = false

-- The ring is built on the first sample: rows are reused after MAX_ROWS anyway, so this spends the
-- memory a full recording already reaches up front and makes every later sample an overwrite.
---@return table
local function newRow()
  local row = {
    time = 0.0, groupWeights = {}, weightCount = 0, groupViewEdges = {},
    groupJoinReasons = {}, groupDwells = {},
  }
  for i = 1, #COLUMNS do
    local key = COLUMNS[i]
    if row[key] == nil then row[key] = 0 end
  end
  -- Fixed slots avoid growing either payload table after the ring is allocated.
  for i = 1, 96 do row.groupWeights[i] = 0 end
  for i = 1, 64 do
    row.groupViewEdges[i] = 0
    row.groupJoinReasons[i] = 0
    row.groupDwells[i] = 0
  end
  return row
end

local function ensureRows()
  if rows[MAX_ROWS] ~= nil then return end
  for i = 1, MAX_ROWS do rows[i] = newRow() end
end

local graphOrigin = vec2()
local graphSize = vec2()
local graphEnd = vec2()
local pointA = vec2()
local pointB = vec2()
local saveButtonSize = vec2()
local SAVE_BUTTON_LABEL = 'Save last ' .. RECORD_SECONDS .. ' s'
local NEEDED_COLOR = theme.C.amber
local CAMERA_COLOR = theme.C.blue
local GRAPH_BG = theme.C.bg

-- The tab's lines are a new string each time they are formatted; nobody can read 60 Hz numbers, so
-- rebuild them ten times a second and hand back the same strings in between.
local textCache = {} ---@type table<string, string>
local textCacheTime = -1e9

-- One graph body, two shapes: the lift fits its own range, the group share always runs from 0.
local LIFT_GRAPH = {
  columnA = 'diagLiftNeeded', columnB = 'diagLiftCamera', maxFloor = 1,
  format = 'Lift needed (orange) and camera (blue), last %d s, %.1f° to %.1f°',
  caption = '', captionTime = -1e9,
}
local GROUP_GRAPH = {
  columnA = 'diagGroupShare', columnB = 'diagGroupHeroOverflow', maxFloor = 0.05,
  format = 'Group share (orange) and hero overflow (blue), last %d s, %.0f to %.2f of the frame',
  caption = '', captionTime = -1e9,
}

---Drops the recorded rows and clock; called on session restart and diagnostics toggle-on.
function M.reset()
  -- The ring survives a reset while the recorder is on; only disabling it frees it.
  if not M.isEnabled() then rows = {} end
  firstRow = 1
  rowCount = 0
  time = 0.0
  lastFrame = nil
  textCacheTime = -1e9
  LIFT_GRAPH.captionTime = -1e9
  GROUP_GRAPH.captionTime = -1e9
end

---@param index integer @1-based age order, 1 is oldest.
local function rowAt(index)
  return rows[(firstRow + index - 2) % MAX_ROWS + 1]
end

---@param bridge table
function M.sample(bridge)
  if not M.isEnabled() then return end
  local frame = bridge.diagFrame
  if frame == lastFrame then return end
  lastFrame = frame
  local sampleStarted = os.preciseClock()
  ensureRows()

  local dt = bridge.diagDt
  if dt ~= dt then dt = 0 end -- NaN
  time = time + math.max(dt, 0)

  local row
  if rowCount < MAX_ROWS then
    rowCount = rowCount + 1
    row = rows[(firstRow + rowCount - 2) % MAX_ROWS + 1]
  else
    row = rows[firstRow]
    firstRow = firstRow % MAX_ROWS + 1
  end

  row.time = time
  for i = 1, #BRIDGE_COLUMNS do
    local key = BRIDGE_COLUMNS[i]
    local value = bridge[key]
    if value == nil then value = BRIDGE_DEFAULTS[key] end
    row[key] = value == nil and 0 or value
  end
  -- The published values, not the raw sliders: the app resolves contradictory limits before
  -- publishing, and the log should show what the camera actually used.
  for i = 1, #PUBLISHED_COLUMNS do
    local key = PUBLISHED_COLUMNS[i]
    local published = Settings ~= nil and Settings.cameraConfig[key] or nil
    row[key] = published or (Settings ~= nil and Settings.get(key) or 0)
  end

  local target = bridge.groupTgt
  row.groupTgtX = target and target.x or 0
  row.groupTgtY = target and target.y or 0
  row.groupTgtZ = target and target.z or 0
  -- The rendered camera in world space, so a jump shows up regardless of which car is the hero.
  local position, direction = bridge.posePosition, bridge.poseDirection
  row.camPosX = position and position.x or 0
  row.camPosY = position and position.y or 0
  row.camPosZ = position and position.z or 0
  row.camDirX = direction and direction.x or 0
  row.camDirY = direction and direction.y or 0
  row.camDirZ = direction and direction.z or 0
  cameraLoadMs = bridge.diagCameraLoadMs or cameraLoadMs

  -- Weights stay numbers until the tab or the CSV needs them: a string.format per car per frame was
  -- the recorder's string churn.
  local weights = row.groupWeights
  local viewEdges = row.groupViewEdges
  local viewEdge = bridge.groupViewEdge
  local joinReason, dwell = bridge.groupJoinReason, bridge.groupDwell
  local joinReasons, dwells = row.groupJoinReasons, row.groupDwells
  local count = 0
  for car = 0, 63 do
    local w = bridge.groupWeight[car]
    if w ~= nil and w > 0.001 then
      count = count + 1
      local slot = count * 3 - 2
      weights[slot] = car
      weights[slot + 1] = w
      weights[slot + 2] = bridge.groupState[car] or 0
    end
    local edge = viewEdge and viewEdge[car] or 0.0
    viewEdges[car + 1] = edge
    joinReasons[car + 1] = joinReason and joinReason[car] or 0
    dwells[car + 1] = dwell and dwell[car] or 0.0
  end
  row.weightCount = count
  row.diagSampleMs = math.max((os.preciseClock() - sampleStarted) * 1000, 0)
end

---@param key string
---@param value any
---@return string
local function formatValue(key, value)  if type(value) == 'boolean' then return value and '1' or '0' end
  if type(value) == 'number' then
    if INT_COLUMNS[key] then return string.format('%d', value) end
    return string.format('%.4f', value)
  end
  return tostring(value)
end

---@param row table
---@return string
local function weightsText(row)
  local count = row.weightCount
  if count == 0 then return '' end
  local weights = row.groupWeights
  for i = 1, count do
    local slot = i * 3 - 2
    weightsParts[i] = string.format(
      '#%d:%.2f:%d', weights[slot], weights[slot + 1], weights[slot + 2]
    )
  end
  return table.concat(weightsParts, ' ', 1, count)
end

-- `#car:value` for every car whose value is above zero.
---@param values number[]
---@param format string
---@return string
local function perCarText(values, format)
  local count = 0
  for car = 0, 63 do
    local value = values[car + 1]
    if value > 0.0 then
      count = count + 1
      weightsParts[count] = string.format(format, car, value)
    end
  end
  return count == 0 and '' or table.concat(weightsParts, ' ', 1, count)
end

local function saveRecording()
  if rowCount == 0 then return end
  local latest = rowAt(rowCount).time
  local lines = { 'time,' .. table.concat(COLUMNS, ',') }
  for i = 1, rowCount do
    local row = rowAt(i)
    if row.time >= latest - RECORD_SECONDS then
      local values = { string.format('%.4f', row.time - latest) }
      for _, key in ipairs(COLUMNS) do
        if key == 'groupWeights' then
          values[#values + 1] = weightsText(row)
        elseif key == 'groupViewEdges' then
          values[#values + 1] = perCarText(row.groupViewEdges, '#%d:%.3f')
        elseif key == 'groupJoinReasons' then
          values[#values + 1] = perCarText(row.groupJoinReasons, '#%d:%d')
        elseif key == 'groupDwells' then
          values[#values + 1] = perCarText(row.groupDwells, '#%d:%.3f')
        else
          values[#values + 1] = formatValue(key, row[key])
        end
      end
      lines[#lines + 1] = table.concat(values, ',')
    end
  end

  local path = ac.getFolder(ac.FolderID.Logs) .. '/' .. RECORDING_PREFIX
    .. os.date('%Y%m%d-%H%M%S') .. '.csv'
  lastSaveFailed = not io.save(path, table.concat(lines, '\n') .. '\n')
  lastSavedPath = path
end

-- The logs folder is shared with other tools and the user never wants their recordings deleted, so
-- recordings are the user's to manage.

---Frame the graph at the cursor and find the visible time window.
---@return number? latest
---@return integer? firstShown
local function beginGraph()
  graphOrigin:set(ui.getCursor())
  graphSize:set(GRAPH_WIDTH, 120)
  graphEnd:set(graphOrigin.x + graphSize.x, graphOrigin.y + graphSize.y)
  ui.drawRectFilled(graphOrigin, graphEnd, GRAPH_BG, theme.ROUND, ui.CornerFlags.All)
  ui.dummy(graphSize)
  if rowCount < 2 then return nil end

  local latest = rowAt(rowCount).time
  local firstShown = rowCount
  while firstShown > 1 and rowAt(firstShown - 1).time >= latest - GRAPH_SECONDS do
    firstShown = firstShown - 1
  end
  return latest, firstShown
end

-- Graph state lives at module level so a redraw does not build a mapper closure per frame.
local graphLatest = 0.0
local graphLow = 0.0
local graphRange = 1.0

---@param row table
---@param column string
---@param out vec2
local function rowToPoint(row, column, out)
  -- Clamp to the plot: a row outside the window, or a value outside the sampled range, must not
  -- draw over the rest of the tab (a single early sample used to paint a line across the window).
  local x = (1 - (graphLatest - row.time) / GRAPH_SECONDS) * graphSize.x
  local y = (1 - ((row[column] or 0) - graphLow) / graphRange) * graphSize.y
  out:set(
    graphOrigin.x + math.max(0, math.min(x, graphSize.x)),
    graphOrigin.y + math.max(0, math.min(y, graphSize.y))
  )
end

---@param firstShown integer
---@param column string
---@param color rgbm
local function drawSeries(firstShown, column, color)
  for i = firstShown + 1, rowCount do
    rowToPoint(rowAt(i - 1), column, pointA)
    rowToPoint(rowAt(i), column, pointB)
    ui.drawSimpleLine(pointA, pointB, color, 1.5)
  end
end

---@param graph table
local function drawSeriesGraph(graph)
  local latest, firstShown = beginGraph()
  if latest == nil or firstShown == nil then return end

  local minValue, maxValue = 0, graph.maxFloor
  for i = firstShown, rowCount do
    local row = rowAt(i)
    local a, b = row[graph.columnA] or 0, row[graph.columnB] or 0
    minValue = math.min(minValue, a, b)
    maxValue = math.max(maxValue, a, b)
  end

  graphLatest = latest
  graphLow = minValue
  graphRange = math.max(maxValue - minValue, 0.001)

  drawSeries(firstShown, graph.columnA, NEEDED_COLOR)
  drawSeries(firstShown, graph.columnB, CAMERA_COLOR)

  if time - graph.captionTime >= TEXT_REFRESH_SECONDS then
    graph.captionTime = time
    graph.caption = string.format(graph.format, GRAPH_SECONDS, minValue, maxValue)
  end
  ui.textColored(graph.caption, theme.C.dim)
end

-- The tab's lines are a new string each time they are formatted; nobody can read 60 Hz numbers, so
-- rebuild them ten times a second and hand back the same strings in between.
local textCache = {} ---@type table<string, string>
local textCacheTime = -1e9

---@param row table
---@return table<string, string>
local function liveText(row)
  if time - textCacheTime < TEXT_REFRESH_SECONDS then return textCache end
  textCacheTime = time
  textCache.lifecycle = string.format(
    'App load #%d %.1f ms; camera reload #%d, load %.1f ms; sample %.2f ms',
    appLoadCount, appLoadMs, cameraReloadCount, cameraLoadMs, row.diagSampleMs or 0
  )
  textCache.lift = string.format('Lift needed %.2f°, camera %.2f° (%.1f°/s), view %.1f°',
    row.diagLiftNeeded, row.diagLiftCamera, row.diagLiftVelocity, row.diagElevation)
  textCache.solver = string.format('Solver: %s after %d jump(s), first contact: %s, rise maxed out: %s',
    LIFT_EXITS[row.diagLiftExit] or tostring(row.diagLiftExit), row.diagLiftJumps,
    SURFACES[row.diagLiftFirstSurface] or tostring(row.diagLiftFirstSurface),
    row.diagLiftAtLimit and 'yes' or 'no')
  textCache.wall = string.format('Wall pull-in: %s, camera distance kept: %.0f%%, camera %.2f m, FOV %.1f°',
    WALL_STATES[row.diagWallState] or tostring(row.diagWallState), row.diagPullIn * 100,
    row.diagCameraDistance, row.diagFov)
  textCache.rays = string.format('Rays this frame: %d, replay hold: %s, car moved %.2f m',
    row.diagRays, row.diagReplayHold and 'yes' or 'no', row.diagCarMove)
  textCache.groupActive = string.format('Active %s, %d counted, %d kept, hero #%d, weight sum %.2f',
    row.groupActive and 'yes' or 'no', row.groupN or 0, row.diagGroupKept or 0,
    row.groupHero or 0, row.diagGroupWeightSum or 0)
  textCache.groupTarget = string.format(
    'Base target %.2f / %.2f / %.2f m, velocity %.1f / %.1f / %.1f m/s',
    row.groupBaseTgtX or 0, row.groupBaseTgtY or 0, row.groupBaseTgtZ or 0,
    row.diagGroupVelocityX or 0, row.diagGroupVelocityY or 0, row.diagGroupVelocityZ or 0
  )
  textCache.groupLead = string.format(
    'Lead: %s, %.2f°, weight %.2f, speed %.1f / deadband %.1f m/s, offset %.2f / %.2f',
    LEAD_GATES[row.diagGroupLeadGate or 0] or tostring(row.diagGroupLeadGate),
    row.diagGroupLeadDegrees or 0, row.diagGroupLeadWeight or 0,
    row.diagGroupProjectedSpeed or 0, row.diagGroupLeadDeadband or 0,
    row.diagGroupLeadX or 0, row.diagGroupLeadY or 0
  )
  textCache.groupLens = string.format(
    'FOV %.1f (target %.1f, scale %.1f -> %.1f, extra %.1f), distance %.1f m (context %.1f, scale %.1f), stage: %s',
    row.groupFov or 0, row.diagGroupFovTarget or 0,
    row.diagGroupFovBeforeScale or 0, row.diagGroupFovAfterScale or 0, row.diagGroupExtraFov or 0,
    row.groupDistance or 0, row.diagGroupExtraDistance or 0, row.diagGroupScaleDistance or 0,
    GROUP_STAGES[row.diagGroupStage or 0] or tostring(row.diagGroupStage)
  )
  textCache.groupAim = string.format('Aim %.2f / %.2f, group share %.2f, hero overflow %.2f, violation %.3f',
    row.diagGroupAimX or 0, row.diagGroupAimY or 0,
    row.diagGroupShare or 0, row.diagGroupHeroOverflow or 0, row.diagGroupHeroViolation or 0)
  textCache.groupScale = string.format(
    'Hero height ref %.3f actual %.3f, fallback %s; switch %s -> %s, %s, glide %.2f',
    row.diagHeroScaleRef or 0, row.diagHeroScaleActual or 0,
    row.diagFramingFallback == true and 'yes' or 'no',
    carLabel(row.diagHeroSwitchFrom), carLabel(row.diagHeroSwitchTo),
    SWITCH_PHASES[row.diagHeroSwitchPhase or 0] or tostring(row.diagHeroSwitchPhase),
    row.diagHeroSwitchGlide or 0
  )
  local weights = weightsText(row)
  textCache.weights = 'Weights: ' .. (weights ~= '' and weights or 'none')
  return textCache
end

function M.drawTab()
  local enabled = M.isEnabled()
  if ui.checkbox('Enable diagnostics (records data and logs group changes)', enabled) then
    enabledStorage:set(enabled and 0 or 1)
    M.reset()
  end
  if not enabled then
    ui.textColored('Diagnostics is off. Enable it to collect data.', theme.C.dim)
    return
  end
  ui.newLine()
  ui.text('Ground lift')
  ui.separator()

  if rowCount == 0 then
    ui.textColored('No data yet: the orbit camera has to be active.', theme.C.dim)
  else
    local row = rowAt(rowCount)
    local c = liveText(row)
    ui.text(c.lifecycle)
    ui.text(c.lift)
    ui.text(c.solver)
    ui.text(c.wall)
    ui.text(c.rays)
  end

  ui.newLine()
  drawSeriesGraph(LIFT_GRAPH)

  ui.newLine()
  ui.text('Group')
  ui.separator()
  if rowCount == 0 then
    ui.textColored('No data yet: the orbit camera has to be active.', theme.C.dim)
  else
    local row = rowAt(rowCount)
    local c = liveText(row)
    ui.text(c.groupActive)
    ui.text(c.groupTarget)
    ui.text(c.groupLead)
    ui.text(c.groupLens)
    ui.text(c.groupAim)
    ui.text(c.groupScale)
    ui.text(c.weights)
  end
  ui.newLine()
  drawSeriesGraph(GROUP_GRAPH)

  ui.newLine()
  saveButtonSize:set(ui.availableSpaceX(), 0)
  if ui.button(SAVE_BUTTON_LABEL, saveButtonSize) then
    saveRecording()
  end
  if ui.itemHovered() then
    ui.setTooltip('Writes the last seconds of camera diagnostics to a CSV in Documents/Assetto Corsa/logs.')
  end
  if lastSavedPath ~= nil then
    if lastSaveFailed then
      ui.textColored('Could not save ' .. lastSavedPath, theme.C.red)
    else
      ui.textColored('Saved ' .. lastSavedPath, theme.C.dim)
    end
  end
end

return M
