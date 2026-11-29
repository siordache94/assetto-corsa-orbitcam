-- Small helpers shared by the app modules: CSP feature gates and bridge constants.
local M = {}

-- Wrap for the 32-bit sequence counters in the shared bridges.
M.UINT32_WRAP = 4294967296

local major, minor = (ac.getPatchVersion() or ''):match('^(%d+)%.(%d+)')
local versionMajor = tonumber(major) or 0
local versionMinor = tonumber(minor) or 0

---@param requiredMajor integer
---@param requiredMinor integer
---@return boolean
function M.atLeast(requiredMajor, requiredMinor)
  if versionMajor ~= requiredMajor then return versionMajor > requiredMajor end
  return versionMinor >= requiredMinor
end

return M
