-- JM_BoneGroups.lua
-- Persistent storage and operations for named bone groups / folders
-- Stores metadata and supports editable notes for folders and groups.

local BoneGroups = {}
BoneGroups.__index = BoneGroups

local json_file_name = "JM_BoneGroups_data.lua" -- this file is a Lua return table file
local function script_dir()
    local info = debug.getinfo(1, "S")
    local source = info and info.source or ""
    local path = source:match("@?(.*[/\\])") or "./"
    return path
end

local DATA_FILE = script_dir() .. json_file_name

-- internal data
BoneGroups.data = BoneGroups.data or { folders = {} }

local function now_string()
    return os.date("%Y-%m-%d %H:%M:%S")
end

local function current_user()
    return os.getenv("USERNAME") or os.getenv("USER") or "Unknown"
end

local function findFolder(data, folderName)
    for fi, f in ipairs(data.folders) do
        if f.name == folderName then return f, fi end
    end
    return nil, nil
end

local function findGroup(folder, groupName)
    if not folder or not folder.groups then return nil, nil end
    for gi, g in ipairs(folder.groups) do
        if g.name == groupName then return g, gi end
    end
    return nil, nil
end

function BoneGroups:serialize(o)
    local t = type(o)
    if t == "number" then return tostring(o) end
    if t == "boolean" then return tostring(o) end
    if t == "string" then return string.format("%q", o) end
    if t == "table" then
        local isArray = true
        local max = 0
        for k,v in pairs(o) do
            if type(k) ~= "number" then isArray = false; break end
            if k > max then max = k end
        end
        local parts = {}
        if isArray then
            for i=1,max do table.insert(parts, self:serialize(o[i])) end
            return "{" .. table.concat(parts, ",") .. "}"
        else
            for k,v in pairs(o) do table.insert(parts, "["..self:serialize(k).."]="..self:serialize(v)) end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    end
    return "nil"
end

function BoneGroups:SaveToDisk()
    local f, err = io.open(DATA_FILE, "w")
    if not f then return false, tostring(err) end
    f:write("return ".. self:serialize(self.data) .. "\n")
    f:close()
    return true
end

function BoneGroups:LoadFromDisk()
    local f = io.open(DATA_FILE, "r")
    if not f then return false end
    f:close()
    local ok, tbl = pcall(dofile, DATA_FILE)
    if ok and type(tbl) == "table" then
        self.data = tbl
        return true
    end
    return false
end

function BoneGroups:EnsureDefaultFolder()
    if not self.data or not self.data.folders then self.data = { folders = {} } end
    local f = findFolder(self.data, "Default")
    if not f then
        table.insert(self.data.folders, { name = "Default", notes = "Default folder for unsorted bone groups.", createdAt = now_string(), createdBy = current_user(), lastEditedAt = now_string(), lastEditedBy = current_user(), groups = {} })
    end
end

function BoneGroups:AddFolder(folderName, notes)
    if not folderName or folderName == "" then return false, "Invalid folder name" end
    self:EnsureDefaultFolder()
    local f = findFolder(self.data, folderName)
    if f then return false, "Folder exists" end
    table.insert(self.data.folders, { name = folderName, notes = notes or "", createdAt = now_string(), createdBy = current_user(), lastEditedAt = now_string(), lastEditedBy = current_user(), groups = {} })
    self:SaveToDisk()
    return true
end

function BoneGroups:DeleteFolder(folderName)
    for i,f in ipairs(self.data.folders) do
        if f.name == folderName and f.name ~= "Default" then
            table.remove(self.data.folders, i)
            self:SaveToDisk()
            return true
        end
    end
    return false
end

function BoneGroups:GetFolders()
    local out = {}
    for _, f in ipairs(self.data.folders) do table.insert(out, f.name) end
    return out
end

function BoneGroups:GetFolderObj(folderName)
    local f = findFolder(self.data, folderName)
    return f
end

function BoneGroups:GetGroups(folderName)
    local f = findFolder(self.data, folderName or "Default")
    if not f then return {} end
    local out = {}
    for _, g in ipairs(f.groups) do table.insert(out, g.name) end
    return out
end

function BoneGroups:GetGroup(folderName, groupName)
    local f = findFolder(self.data, folderName or "Default")
    if not f then return nil end
    for _, g in ipairs(f.groups) do if g.name == groupName then return g end end
    return nil
end

-- Collect extended bone info from skeleton for indices array
function BoneGroups:CollectBonesFromSkeleton(moho, boneIndices)
    local skel = moho:Skeleton()
    if not skel then return nil, "No skeleton" end
    local bonesArray = {}
    for ai = 1, #boneIndices do
        local i = boneIndices[ai]
        local b = skel:Bone(i)
        if b then
            local parentIndex = nil
            if b.fParent and b.fParent ~= -1 then
                for aj = 1, #boneIndices do if boneIndices[aj] == b.fParent then parentIndex = aj; break end end
            end
            local info = {
                name = b:Name(),
                pos = { x = b.fPos.x, y = b.fPos.y },
                angle = b.fAngle,
                length = b.fLength,
                strength = b.fStrength,
                tags = (b.Tags and b:Tags()) or nil,
                parentIndex = parentIndex,
                createdAt = now_string()
            }
            -- try to read some optional properties safely
            pcall(function()
                info.ikLock = (b.fIKLock and (b.fIKLock.SetValue and b.fIKLock:Value and b.fIKLock:Value(0) or b.fIKLock)) or nil
            end)
            table.insert(bonesArray, info)
        end
    end
    return bonesArray
end

-- Save group (with metadata)
function BoneGroups:SaveGroup(folderName, groupName, bonesArray, notes, mohoVersion)
    if not groupName or groupName == "" then return false, "Invalid group name" end
    self:EnsureDefaultFolder()
    local folder = findFolder(self.data, folderName or "Default")
    if not folder then
        folder = { name = folderName or "Default", notes = notes or "", createdAt = now_string(), createdBy = current_user(), lastEditedAt = now_string(), lastEditedBy = current_user(), groups = {} }
        table.insert(self.data.folders, folder)
    end
    local existing, idx = findGroup(folder, groupName)
    local gmeta = { name = groupName, bones = bonesArray, notes = notes or "", boneCount = #bonesArray, mohoVersion = mohoVersion or "unknown", createdAt = now_string(), createdBy = current_user(), lastEditedAt = now_string(), lastEditedBy = current_user() }
    if existing then folder.groups[idx] = gmeta else table.insert(folder.groups, gmeta) end
    self:SaveToDisk()
    return true
end

function BoneGroups:DeleteGroup(folderName, groupName)
    local folder = findFolder(self.data, folderName or "Default")
    if not folder then return false end
    for gi, g in ipairs(folder.groups) do
        if g.name == groupName then table.remove(folder.groups, gi); self:SaveToDisk(); return true end
    end
    return false
end

-- Update folder notes (editable)
function BoneGroups:UpdateFolderNotes(folderName, notes)
    local folder = findFolder(self.data, folderName)
    if not folder then return false end
    folder.notes = notes or ""
    folder.lastEditedAt = now_string()
    folder.lastEditedBy = current_user()
    self:SaveToDisk()
    return true
end

-- Update group notes (editable)
function BoneGroups:UpdateGroupNotes(folderName, groupName, notes)
    local folder = findFolder(self.data, folderName or "Default")
    if not folder then return false end
    for _, g in ipairs(folder.groups) do
        if g.name == groupName then
            g.notes = notes or ""
            g.lastEditedAt = now_string()
            g.lastEditedBy = current_user()
            self:SaveToDisk()
            return true
        end
    end
    return false
end

-- Create bones in skeleton from group object using helpers for mirror/offset
function BoneGroups:CreateBonesFromGroup(moho, groupObj, options)
    if not groupObj then return nil, "No group" end
    options = options or {}
    local skel = moho:Skeleton()
    if not skel then return nil, "No skeleton" end
    local helpersPath = script_dir() .. "JM_BoneHighlightHelpers.lua"
    local helpers = nil
    if io.open(helpersPath, "r") then helpers = dofile(helpersPath) else
        helpers = { CalcMirror = function(p,a,m,c) if m==0 then return {x=-p.x,y=p.y}, -a elseif m==1 then return {x=p.x,y=-p.y}, math.pi-a else return {x=2*c-p.x,y=p.y}, -a end end, ApplyOffset = function(p,dx,dy,i,u,mode) local np={x=p.x,y=p.y} if not u then return np end if mode==0 then np.x=np.x+dx; np.y=np.y+dy else np.x=np.x+dx*(i+1); np.y=np.y+dy*(i+1) end return np end }
    end

    local mode = options.mirrorMode or 0
    local customX = options.customX or 0
    local useOffset = options.useOffset or false
    local dx = options.offsetX or 0
    local dy = options.offsetY or 0
    local offsetMode = options.offsetMode or 0
    local cloneCount = options.cloneCount or 1

    local createdIDs = {}
    for c = 1, cloneCount do
        local cloneIndex = c - 1
        local idMap = {}
        for gi,binfo in ipairs(groupObj.bones) do
            local pos = { x = binfo.pos.x, y = binfo.pos.y }
            local angle = binfo.angle or 0
            if options.mirror then pos, angle = helpers.CalcMirror(pos, angle, mode, customX) end
            pos = helpers.ApplyOffset(pos, dx, dy, cloneIndex, useOffset, offsetMode)
            local newBone = skel:AddBone(0)
            local newID = skel:BoneID(newBone)
            idMap[gi] = newID
            table.insert(createdIDs, newID)
            if newBone.SetName then pcall(function() newBone:SetName(binfo.name) end) elseif newBone.fName then newBone.fName = binfo.name end
            if newBone.fPos then newBone.fPos.x = pos.x; newBone.fPos.y = pos.y end
            if newBone.fAnimPos and newBone.fAnimPos.SetValue then pcall(function() newBone.fAnimPos:SetValue(0, newBone.fPos) end) end
            if newBone.fLength~=nil and binfo.length~=nil then newBone.fLength = binfo.length end
            if newBone.fAngle~=nil then newBone.fAngle = angle; if newBone.fAnimAngle and newBone.fAnimAngle.SetValue then pcall(function() newBone.fAnimAngle:SetValue(0, angle) end) end end
            if newBone.fStrength~=nil and binfo.strength~=nil then newBone.fStrength = binfo.strength end
            if binfo.tags and newBone.SetTags then pcall(function() newBone:SetTags(binfo.tags) end) end
            if skel.UpdateBoneMatrix then pcall(function() skel:UpdateBoneMatrix(newID) end) end
        end
        -- parenting pass
        for gi,binfo in ipairs(groupObj.bones) do
            local newID = idMap[gi]
            if newID and binfo.parentIndex then
                local parentNewID = idMap[binfo.parentIndex]
                if parentNewID then
                    local nb = skel:Bone(newID)
                    if nb then
                        nb.fParent = parentNewID
                        if nb.fAnimParent and nb.fAnimParent.SetValue then pcall(function() nb.fAnimParent:SetValue(0, parentNewID) end) end
                        pcall(function() skel:UpdateBoneMatrix(newID) end)
                    end
                end
            end
        end
    end

    if moho and moho.document and moho.document.SetDirty then pcall(function() moho.document:SetDirty() end) end
    if moho and moho.UpdateUI then pcall(function() moho:UpdateUI() end) end
    if moho and moho.view and moho.view.DrawMe then pcall(function() moho.view:DrawMe() end) end
    return createdIDs
end

-- Apply group by folder/name with options
function BoneGroups:ApplyGroupToLayer(moho, folderName, groupName, options)
    local g = self:GetGroup(folderName or "Default", groupName)
    if not g then return nil, "Group not found" end
    return self:CreateBonesFromGroup(moho, g, options)
end

-- Try load on require
BoneGroups:LoadFromDisk()
BoneGroups:EnsureDefaultFolder()

return BoneGroups
