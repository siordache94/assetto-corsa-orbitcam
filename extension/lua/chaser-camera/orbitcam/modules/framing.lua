-- Group framing composer, pure Lua: no ac.*, no ui.*. Vectors are {x=,y=,z=} tables.
-- Screen space is NDC: x right, y up, -1..1 over the frame; a zone of width w covers +-w
-- (w is a fraction of the frame width/height). The camera core and the app overlay share it.

---@class OrbitCamFramingModule
local M = {}

---@alias OrbitCamXyz {x: number, y: number, z: number}

local exp, tan, sqrt, abs, max, min = math.exp, math.tan, math.sqrt, math.abs, math.max, math.min

local function dot(a, b)
  return a.x * b.x + a.y * b.y + a.z * b.z
end

local function cross(a, b)
  return {
    x = a.y * b.z - a.z * b.y,
    y = a.z * b.x - a.x * b.z,
    z = a.x * b.y - a.y * b.x,
  }
end

local function norm(a)
  local l = sqrt(dot(a, a))
  if l < 1e-9 then return { x = 0, y = 0, z = 1 } end
  return { x = a.x / l, y = a.y / l, z = a.z / l }
end

local function sub(a, b)
  return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }
end

---@param v number
---@param lo number
---@param hi number
---@return number
function M.clamp(v, lo, hi)
  return max(lo, min(hi, v))
end
local clamp = M.clamp

-- Camera basis. hand is +1 when right = up x forward, -1 for the mirrored convention.
---@param f OrbitCamXyz
---@param up OrbitCamXyz
---@param hand number
---@return OrbitCamXyz r
---@return OrbitCamXyz u
function M.basis(f, up, hand)
  local r = norm(cross(up, f))
  r = { x = r.x * hand, y = r.y * hand, z = r.z * hand }
  local u = cross(f, r)
  u = { x = u.x * hand, y = u.y * hand, z = u.z * hand }
  return r, u
end

-- Same basis, written into caller-owned tables. The group loop needs it once per frame, not once
-- per car: each call above allocates six tables.
---@param f OrbitCamXyz
---@param up OrbitCamXyz
---@param hand number
---@param rOut OrbitCamXyz
---@param uOut OrbitCamXyz
function M.basisInto(f, up, hand, rOut, uOut)
  local rx = up.y * f.z - up.z * f.y
  local ry = up.z * f.x - up.x * f.z
  local rz = up.x * f.y - up.y * f.x
  local length = sqrt(rx * rx + ry * ry + rz * rz)
  if length < 1e-9 then
    rx, ry, rz, length = 0, 0, 1, 1
  end
  rOut.x, rOut.y, rOut.z = rx / length * hand, ry / length * hand, rz / length * hand
  local ux = f.y * rOut.z - f.z * rOut.y
  local uy = f.z * rOut.x - f.x * rOut.z
  local uz = f.x * rOut.y - f.y * rOut.x
  uOut.x, uOut.y, uOut.z = ux * hand, uy * hand, uz * hand
end

-- p in the camera tangent plane (x_c/z_c, y_c/z_c) with depth along f clamped away from zero.
-- The third value is the raw depth along f so callers can reject points behind the camera.
local function tangent(cam, f, r, u, p)
  local d = sub(p, cam)
  local depth = dot(d, f)
  local z = depth
  if z < 0.1 then z = 0.1 end
  return dot(d, r) / z, dot(d, u) / z, depth
end

-- Influence of a car at distance d from the hero: 1 inside inner, smoothstep down to 0 at outer.
---@param d number
---@param inner number
---@param outer number
---@return number
function M.weight(d, inner, outer)
  local t = clamp((outer - d) / max(outer - inner, 1e-3), 0, 1)
  return t * t * (3 - 2 * t)
end

-- Frame-rate independent move of cur toward target with time constant tau.
---@param cur number
---@param target number
---@param dt number
---@param tau number
---@return number
function M.smooth(cur, target, dt, tau)
  return cur + (target - cur) * (1 - exp(-max(dt, 0) / max(tau, 1e-3)))
end

-- Legacy seconds-based target helper retained for equivalence tests. Production asks it for the
-- raw centroid (lookahead 0) and applies degree-based lead with lookaheadTangent in GROUP.aim.
-- cars = list of {p, v, w} (p, v xyz tables), cars[1] is the hero.
---@param cars {p: OrbitCamXyz, v: OrbitCamXyz, w: number}[]
---@param lookahead number
---@return OrbitCamXyz
function M.target(cars, lookahead)
  local sw, x, y, z = 0, 0, 0, 0
  for _, c in ipairs(cars) do
    sw = sw + c.w
    x = x + c.w * (c.p.x + c.v.x * lookahead)
    y = y + c.w * (c.p.y + c.v.y * lookahead)
    z = z + c.w * (c.p.z + c.v.z * lookahead)
  end
  if sw <= 1e-9 then -- all weights zero: the hero's own position
    local h = cars[1]
    return h and { x = h.p.x, y = h.p.y, z = h.p.z } or { x = 0, y = 0, z = 0 }
  end
  return { x = x / sw, y = y / sw, z = z / sw }
end

-- Screen-angle look-ahead along the group's projected travel. Inputs are velocity components in
-- the camera tangent basis; speed sets direction only. Returns tangent X/Y, NDC X/Y and tan(angle).
---@param vx number
---@param vy number
---@param fovDeg number
---@param aspect number
---@param degrees number
---@return number tangentX
---@return number tangentY
---@return number ndcX
---@return number ndcY
---@return number scale
function M.lookaheadTangent(vx, vy, fovDeg, aspect, degrees)
  local magnitude = sqrt(vx * vx + vy * vy)
  local tv = tan(math.rad(fovDeg) * 0.5)
  local th = tv * aspect
  if magnitude < 1e-9 or degrees <= 0.0 or tv <= 0.0 or th <= 0.0 then
    return 0.0, 0.0, 0.0, 0.0, 0.0
  end
  local scale = tan(math.rad(degrees))
  local x, y = scale * vx / magnitude, scale * vy / magnitude
  return x, y, x / th, y / tv, scale
end

-- Same numbers as M.target, without the table: the group recomputes it every frame.
---@param cars {p: OrbitCamXyz, v: OrbitCamXyz, w: number}[]
---@param lookahead number
---@return number x
---@return number y
---@return number z
function M.targetSum(cars, lookahead)
  local sw, x, y, z = 0, 0, 0, 0
  for index = 1, #cars do
    local c = cars[index]
    sw = sw + c.w
    x = x + c.w * (c.p.x + c.v.x * lookahead)
    y = y + c.w * (c.p.y + c.v.y * lookahead)
    z = z + c.w * (c.p.z + c.v.z * lookahead)
  end
  if sw <= 1e-9 then -- all weights zero: the hero's own position
    local h = cars[1]
    if h then return h.p.x, h.p.y, h.p.z end
    return 0, 0, 0
  end
  return x / sw, y / sw, z / sw
end

M.COUNT_W = 0.05 -- cars below this weight do not count toward the zoom extent
M.NDC_LIMIT = 4 -- a corner at the near plane can project to infinity; keep the box finite

-- NDC of a world point for a camera (f unit forward, fovDeg vertical). z is the depth along f.
---@param cam OrbitCamXyz
---@param f OrbitCamXyz
---@param up OrbitCamXyz
---@param hand number
---@param fovDeg number
---@param aspect number
---@param p OrbitCamXyz
---@return number nx
---@return number ny
---@return number z
function M.ndc(cam, f, up, hand, fovDeg, aspect, p)
  local r, u = M.basis(f, up, hand)
  local tv = tan(math.rad(fovDeg) / 2)
  local tx, ty, z = tangent(cam, f, r, u, p)
  return clamp(tx / (tv * aspect), -M.NDC_LIMIT, M.NDC_LIMIT),
    clamp(ty / tv, -M.NDC_LIMIT, M.NDC_LIMIT), z
end

-- M.ndc with the basis and the half-FOV tangent already resolved: the per-car loops call this, and
-- every table the version above builds there would be garbage.
---@param cam OrbitCamXyz
---@param f OrbitCamXyz
---@param r OrbitCamXyz
---@param u OrbitCamXyz
---@param tanHalfFov number
---@param aspect number
---@param p OrbitCamXyz
---@return number nx
---@return number ny
---@return number z
function M.ndcBasis(cam, f, r, u, tanHalfFov, aspect, p)
  local dx, dy, dz = p.x - cam.x, p.y - cam.y, p.z - cam.z
  local depth = dx * f.x + dy * f.y + dz * f.z
  local z = depth
  if z < 0.1 then z = 0.1 end
  local tx = (dx * r.x + dy * r.y + dz * r.z) / z
  local ty = (dx * u.x + dy * u.y + dz * u.z) / z
  return clamp(tx / (tanHalfFov * aspect), -M.NDC_LIMIT, M.NDC_LIMIT),
    clamp(ty / tanHalfFov, -M.NDC_LIMIT, M.NDC_LIMIT), depth
end

-- Union of the NDC bounds of the points; points at depth < 0.1 are ignored.
---@param points OrbitCamXyz[]
---@return number minX
---@return number minY
---@return number maxX
---@return number maxY
---@return boolean any
function M.unionNdc(cam, f, up, hand, fovDeg, aspect, points)
  local r, u = M.basis(f, up, hand)
  local tv = tan(math.rad(fovDeg) / 2)
  local th = tv * aspect
  local minX, minY, maxX, maxY = 1e9, 1e9, -1e9, -1e9
  local any = false
  for _, p in ipairs(points) do
    local tx, ty, z = tangent(cam, f, r, u, p)
    if z >= 0.1 then
      local nx = clamp(tx / th, -M.NDC_LIMIT, M.NDC_LIMIT)
      local ny = clamp(ty / tv, -M.NDC_LIMIT, M.NDC_LIMIT)
      minX, minY = min(minX, nx), min(minY, ny)
      maxX, maxY = max(maxX, nx), max(maxY, ny)
      any = true
    end
  end
  return minX, minY, maxX, maxY, any
end

-- M.unionNdc with the basis and the half-FOV tangent already resolved, for the per-car loop.
---@param points OrbitCamXyz[]
---@return number minX
---@return number minY
---@return number maxX
---@return number maxY
---@return boolean any
function M.unionNdcBasis(cam, f, r, u, tanHalfFov, aspect, points)
  local th = tanHalfFov * aspect
  local minX, minY, maxX, maxY = 1e9, 1e9, -1e9, -1e9
  local any = false
  for index = 1, #points do
    local p = points[index]
    local dx, dy, dz = p.x - cam.x, p.y - cam.y, p.z - cam.z
    local depth = dx * f.x + dy * f.y + dz * f.z
    if depth >= 0.1 then
      local z = depth
      local nx = clamp(((dx * r.x + dy * r.y + dz * r.z) / z) / th, -M.NDC_LIMIT, M.NDC_LIMIT)
      local ny = clamp(((dx * u.x + dy * u.y + dz * u.z) / z) / tanHalfFov, -M.NDC_LIMIT, M.NDC_LIMIT)
      minX, minY = min(minX, nx), min(minY, ny)
      maxX, maxY = max(maxX, nx), max(maxY, ny)
      any = true
    end
  end
  return minX, minY, maxX, maxY, any
end

-- Frame space a projected union needs: its furthest edge, not its half-size. An off-centre box
-- with a small radius can still have a car outside the screen.
---@param minX number
---@param minY number
---@param maxX number
---@param maxY number
---@return number
function M.frameShare(minX, minY, maxX, maxY)
  return max(abs(minX), abs(maxX), abs(minY), abs(maxY))
end

-- Unused in production (the group aim uses pullZone); kept for its framing_check tests.
-- 0 in the dead zone, then a damped pull to the zone edge, stiffer from the soft edge toward hard.
---@param n number
---@param dead number
---@param soft number
---@param hard number
---@param k number
---@return number
function M.pull(n, dead, soft, hard, k)
  local e = n - clamp(n, -dead, dead)
  local over = clamp((abs(n) - soft) / max(hard - soft, 1e-3), 0, 1)
  return e * (k + (1 - k) * over)
end

-- Tangent-plane aim shift (sx, sy in tangent units), normalized.
---@param f OrbitCamXyz
---@param r OrbitCamXyz
---@param u OrbitCamXyz
---@param sx number
---@param sy number
---@return OrbitCamXyz
function M.shift(f, r, u, sx, sy)
  return norm({
    x = f.x + r.x * sx + u.x * sy,
    y = f.y + r.y * sx + u.y * sy,
    z = f.z + r.z * sx + u.z * sy,
  })
end

-- M.shift written into `out`, so a per-frame aim does not allocate the table plus the normalisation.
---@param f OrbitCamXyz
---@param r OrbitCamXyz
---@param u OrbitCamXyz
---@param sx number
---@param sy number
---@param out OrbitCamXyz
---@return OrbitCamXyz
function M.shiftInto(f, r, u, sx, sy, out)
  local x = f.x + r.x * sx + u.x * sy
  local y = f.y + r.y * sx + u.y * sy
  local z = f.z + r.z * sx + u.z * sy
  local length = sqrt(x * x + y * y + z * z)
  if length < 1e-9 then
    out.x, out.y, out.z = 0, 0, 1
  else
    out.x, out.y, out.z = x / length, y / length, z / length
  end
  return out
end

-- Keeps a child zone inside its parent on one axis: the half extent is capped to the parent's and
-- the centre is clamped so the child rectangle cannot poke out. NDC half extents.
---@param offset number @Desired child centre.
---@param half number @Desired child half extent.
---@param parentCentre number
---@param parentHalf number
---@return number centre
---@return number half
function M.nest(offset, half, parentCentre, parentHalf)
  local h = clamp(half, 0.0, parentHalf)
  return clamp(offset, parentCentre - parentHalf + h, parentCentre + parentHalf - h), h
end

-- Like M.pull, but every zone has its own centre: 0 inside the dead box, damped out to the soft
-- edge, undamped from the hard edge. e is the signed excess beyond the dead box.
---@param n number
---@param deadCentre number
---@param deadHalf number
---@param softCentre number
---@param softHalf number
---@param hardCentre number
---@param hardHalf number
---@param k number
---@return number
function M.pullZone(n, deadCentre, deadHalf, softCentre, softHalf, hardCentre, hardHalf, k)
  local e = n - clamp(n, deadCentre - deadHalf, deadCentre + deadHalf)
  if e == 0.0 then return 0.0 end
  local pastSoft, reach
  if e > 0.0 then
    pastSoft = max(0.0, n - (softCentre + softHalf))
    reach = max((hardCentre + hardHalf) - (softCentre + softHalf), 1e-3)
  else
    pastSoft = max(0.0, (softCentre - softHalf) - n)
    reach = max((softCentre - softHalf) - (hardCentre - hardHalf), 1e-3)
  end
  local over = clamp(pastSoft / reach, 0.0, 1.0)
  return e * (k + (1.0 - k) * over)
end

-- Moves (x, y) toward (targetX, targetY) by at most maxLength. The aim offset lives in the
-- camera's tangent plane, so limiting this vector limits the frame's angular speed at any lens.
---@return number x
---@return number y
---@return number moved
function M.stepToward(x, y, targetX, targetY, maxLength)
  local dx, dy = targetX - x, targetY - y
  local length = sqrt(dx * dx + dy * dy)
  if length <= maxLength or length < 1e-9 then
    return targetX, targetY, length
  end
  local scale = maxLength / length
  return x + dx * scale, y + dy * scale, maxLength
end

return M
