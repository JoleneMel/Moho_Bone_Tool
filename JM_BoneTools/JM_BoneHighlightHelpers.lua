-- JM_BoneHighlightHelpers.lua
-- Utility functions used by both BoneHighlight and BoneGroups

local Helpers = {}

-- Mirror a position+angle according to mode
-- mode: 0 = horizontal (mirror across Y axis), 1 = vertical (mirror across X axis), 2 = custom X-axis
function Helpers.CalcMirror(pos, angle, mode, customX)
    if mode == 0 then
        return { x = -pos.x, y = pos.y }, -angle
    elseif mode == 1 then
        return { x = pos.x, y = -pos.y }, math.pi - angle
    elseif mode == 2 then
        return { x = 2*customX - pos.x, y = pos.y }, -angle
    else
        return { x = pos.x, y = pos.y }, angle
    end
end

-- Apply offset to a position
-- offsetMode: 0 = fixed, 1 = incremental
function Helpers.ApplyOffset(pos, dx, dy, cloneIndex, useOffset, offsetMode)
    local newPos = { x = pos.x, y = pos.y }
    if not useOffset then return newPos end
    if offsetMode == 0 then
        newPos.x = newPos.x + dx
        newPos.y = newPos.y + dy
    else
        newPos.x = newPos.x + dx * (cloneIndex + 1)
        newPos.y = newPos.y + dy * (cloneIndex + 1)
    end
    return newPos
end

-- Clamp angle to -pi..pi
function Helpers.ClampAngle(a)
    local pi = math.pi
    while a > pi do a = a - 2*pi end
    while a < -pi do a = a + 2*pi end
    return a
end

-- Deep copy a Lua table
function Helpers.DeepCopy(obj)
    if type(obj) ~= "table" then return obj end
    local res = {}
    for k, v in pairs(obj) do
        res[k] = Helpers.DeepCopy(v)
    end
    return res
end

-- Generate clone name
function Helpers.GenerateCloneName(baseName, mirror, cloneIndex)
    if mirror then
        return baseName .. "_mirror" .. tostring(cloneIndex)
    else
        return baseName .. "_clone" .. tostring(cloneIndex)
    end
end

return Helpers
