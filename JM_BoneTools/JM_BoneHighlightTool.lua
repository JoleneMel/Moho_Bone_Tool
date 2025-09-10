-- **************************************************
-- JM Bone Highlight Tool (Tool 1 of package)
-- **************************************************

ScriptName = "JM_BoneHighlightTool"

JM_BoneHighlightTool = {}

function JM_BoneHighlightTool:Name() return "JM Bone Highlight" end
function JM_BoneHighlightTool:Version() return "0.9" end
function JM_BoneHighlightTool:Description() return "Highlight bones, set strength, clone/mirror, save groups." end
function JM_BoneHighlightTool:Creator() return "You + ChatGPT" end
function JM_BoneHighlightTool:UILabel() return "Bone Highlight" end

local Helpers = dofile("JM_BoneHighlightHelpers.lua")
local BoneGroups = dofile("JM_BoneGroups.lua")

-- state
JM_BoneHighlightTool.highlightedBones = {}
JM_BoneHighlightTool.syncWithMoho = false
JM_BoneHighlightTool.clearOnEscEnabled = true
JM_BoneHighlightTool.dragging = false
JM_BoneHighlightTool.startX = 0
JM_BoneHighlightTool.startY = 0

function JM_BoneHighlightTool:IsEnabled(moho)
    return moho and moho.layer and moho.layer:IsBoneType()
end

function JM_BoneHighlightTool:Draw(moho, view)
    local skel = moho:Skeleton()
    if not skel then return end
    -- color depends on sync
    if self.syncWithMoho then view:SetColor(0.6,0,1) else view:SetColor(1,0,0) end
    view:SetLineWidth(2)
    for i=0, skel:CountBones()-1 do
        if self.highlightedBones[i] then
            local b = skel:Bone(i)
            local s = view:WorldToScreen(b.fPos)
            local t = view:WorldToScreen(b:Tip and b:Tip() or LM.Vector2:new_local(b.fPos.x + b.fLength*math.cos(b.fAngle), b.fPos.y + b.fLength*math.sin(b.fAngle)))
            view:DrawLine(s,t)
            view:DrawCircle(s,3)
            view:DrawCircle(t,3)
        end
    end
    if self.dragging and self.startX and self.endX then
        view:SetColor(0,1,0)
        view:DrawRect(self.startX, self.startY, self.endX, self.endY)
    end
end

function JM_BoneHighlightTool:OnMouseDown(moho, mouseEvent)
    self.dragging = false
    self.startX = mouseEvent.pt.x; self.startY = mouseEvent.pt.y
    self.endX = self.startX; self.endY = self.startY
    if not mouseEvent.shiftDown then self.highlightedBones = {} end
end

function JM_BoneHighlightTool:OnMouseDrag(moho, mouseEvent)
    self.dragging = true; self.endX = mouseEvent.pt.x; self.endY = mouseEvent.pt.y
    moho.view:DrawMe()
end

function JM_BoneHighlightTool:OnMouseUp(moho, mouseEvent)
    local skel = moho:Skeleton()
    if not skel then return end
    if self.dragging then
        local minX = math.min(self.startX, self.endX)
        local maxX = math.max(self.startX, self.endX)
        local minY = math.min(self.startY, self.endY)
        local maxY = math.max(self.startY, self.endY)
        for i=0, skel:CountBones()-1 do
            local b = skel:Bone(i)
            local p = moho.view:WorldToScreen(b.fPos)
            if p.x >= minX and p.x <= maxX and p.y >= minY and p.y <= maxY then self.highlightedBones[i]=true end
        end
    else
        local clickPt = mouseEvent.pt
        local closest, best = nil, 1e9
        for i=0, skel:CountBones()-1 do
            local b = skel:Bone(i)
            local p = moho.view:WorldToScreen(b.fPos)
            local tip = moho.view:WorldToScreen(b:Tip and b:Tip() or LM.Vector2:new_local(b.fPos.x + b.fLength*math.cos(b.fAngle), b.fPos.y + b.fLength*math.sin(b.fAngle)))
            local dx = clickPt.x - p.x; local dy = clickPt.y - p.y; local d1 = dx*dx+dy*dy
            dx = clickPt.x - tip.x; dy = clickPt.y - tip.y; local d2 = dx*dx+dy*dy
            local d = math.min(d1,d2)
            if d < best then best=d; closest=i end
        end
        if closest and best < 400 then self.highlightedBones[closest]=true end
    end
    self.dragging = false
    if self.syncWithMoho then
        for i=0, moho:Skeleton():CountBones()-1 do moho:Skeleton():Bone(i).fSelected = self.highlightedBones[i] or false end
    end
    moho.view:DrawMe()
end

function JM_BoneHighlightTool:OnKeyDown(moho, keyEvent)
    if keyEvent.keyCode == LM.GUI.KEY_ESC and self.clearOnEscEnabled then
        self.highlightedBones = {}
        moho.view:DrawMe()
    end
end

-- UI
function JM_BoneHighlightTool:DoLayout(moho, layout)
    self.syncCheckbox = LM.GUI.CheckBox("Sync With Moho Selection", 0); layout:AddChild(self.syncCheckbox, LM.GUI.ALIGN_LEFT, 0)
    self.escCheckbox = LM.GUI.CheckBox("Enable Clear All w/ ESC", 0); self.escCheckbox:SetValue(self.clearOnEscEnabled); layout:AddChild(self.escCheckbox, LM.GUI.ALIGN_LEFT, 0)
    layout:AddChild(LM.GUI.Divider(true), LM.GUI.ALIGN_FILL)
    self.strengthInput = LM.GUI.TextControl(0, "0.0", 0, LM.GUI.FIELD_FLOAT, "Bone Strength:"); self.strengthInput:SetValue("0.0"); layout:AddChild(self.strengthInput, LM.GUI.ALIGN_LEFT, 0)
    layout:AddChild(LM.GUI.Divider(true), LM.GUI.ALIGN_FILL)
    local row = LM.GUI.HorizontalLayout(); self.cloneButton = LM.GUI.Button("Clone",0); row:AddChild(self.cloneButton); self.mirrorButton = LM.GUI.Button("Clone + Mirror",0); row:AddChild(self.mirrorButton); layout:AddChild(row, LM.GUI.ALIGN_LEFT, 0)
    self.cloneCountInput = LM.GUI.TextControl(0, "1", 0, LM.GUI.FIELD_INT, "Clone Count:"); self.cloneCountInput:SetValue("1"); layout:AddChild(self.cloneCountInput, LM.GUI.ALIGN_LEFT, 0)
    self.axisMenu = LM.GUI.Menu("Mirror Axis"); self.axisMenu:AddItem("Horizontal (Y Axis)",0); self.axisMenu:AddItem("Vertical (X Axis)",1); self.axisMenu:AddItem("Custom X",2)
    self.axisPopup = LM.GUI.PopupMenu(100,false); self.axisPopup:SetMenu(self.axisMenu); layout:AddChild(self.axisPopup, LM.GUI.ALIGN_LEFT, 0)
    self.customXInput = LM.GUI.TextControl(0, "0.0", 0, LM.GUI.FIELD_FLOAT, "Custom X:"); layout:AddChild(self.customXInput, LM.GUI.ALIGN_LEFT, 0)
    layout:AddChild(LM.GUI.Divider(true), LM.GUI.ALIGN_FILL)
    self.offsetToggle = LM.GUI.CheckBox("Enable Offset",0); layout:AddChild(self.offsetToggle, LM.GUI.ALIGN_LEFT, 0)
    self.offsetXInput = LM.GUI.TextControl(0,"0.0",0,LM.GUI.FIELD_FLOAT,"Offset X:"); layout:AddChild(self.offsetXInput, LM.GUI.ALIGN_LEFT, 0)
    self.offsetYInput = LM.GUI.TextControl(0,"0.0",0,LM.GUI.FIELD_FLOAT,"Offset Y:"); layout:AddChild(self.offsetYInput, LM.GUI.ALIGN_LEFT, 0)
    self.offsetModeMenu = LM.GUI.Menu("Offset Mode"); self.offsetModeMenu:AddItem("Fixed",0); self.offsetModeMenu:AddItem("Incremental",1)
    self.offsetPopup = LM.GUI.PopupMenu(101,false); self.offsetPopup:SetMenu(self.offsetModeMenu); layout:AddChild(self.offsetPopup, LM.GUI.ALIGN_LEFT, 0)
    layout:AddChild(LM.GUI.Divider(true), LM.GUI.ALIGN_FILL)
    -- Group save UI (folder & group name + notes)
    self.groupFolderInput = LM.GUI.TextControl(0, "Default", 0, LM.GUI.FIELD_STRING, "Folder:"); self.groupFolderInput:SetValue("Default"); layout:AddChild(self.groupFolderInput, LM.GUI.ALIGN_LEFT, 0)
    self.groupNotesInput = LM.GUI.TextControl(0, "", 0, LM.GUI.FIELD_STRING, "Folder Notes (optional):"); layout:AddChild(self.groupNotesInput, LM.GUI.ALIGN_LEFT, 0)
    self.groupNameInput = LM.GUI.TextControl(0, "my_group", 0, LM.GUI.FIELD_STRING, "Group Name:"); layout:AddChild(self.groupNameInput, LM.GUI.ALIGN_LEFT, 0)
    self.saveGroupBtn = LM.GUI.Button("Save Highlight -> Group",0); layout:AddChild(self.saveGroupBtn, LM.GUI.ALIGN_LEFT, 0)
    layout:AddChild(LM.GUI.Divider(true), LM.GUI.ALIGN_FILL)
    -- Folder/Group dropdowns + apply + metadata panel controls (small)
    self.folderMenu = LM.GUI.PopupMenu(110,false); layout:AddChild(self.folderMenu, LM.GUI.ALIGN_LEFT, 0)
    self.groupMenu = LM.GUI.PopupMenu(111,false); layout:AddChild(self.groupMenu, LM.GUI.ALIGN_LEFT, 0)
    self.applyGroupBtn = LM.GUI.Button("Apply Group",0); layout:AddChild(self.applyGroupBtn, LM.GUI.ALIGN_LEFT, 0)
    self.replaceHighlightsCheckbox = LM.GUI.CheckBox("Replace Current Highlights With Group",0); self.replaceHighlightsCheckbox:SetValue(true); layout:AddChild(self.replaceHighlightsCheckbox, LM.GUI.ALIGN_LEFT, 0)
    -- metadata info will be drawn via UpdateWidgets into labels (no heavy widgets here)
end

function JM_BoneHighlightTool:UpdateWidgets(moho)
    self.syncCheckbox:SetValue(self.syncWithMoho)
    self.escCheckbox:SetValue(self.clearOnEscEnabled)
    -- populate folders and groups
    if self.folderMenu then
        self.folderMenu:Clear()
        local folders = BoneGroups:GetFolders()
        for i,f in ipairs(folders) do self.folderMenu:AddItem(f, i-1) end
        self.folderMenu:SetSel(0)
    end
    if self.groupMenu then
        self.groupMenu:Clear()
        local folders = BoneGroups:GetFolders()
        local folderName = folders[(self.folderMenu and self.folderMenu:Sel()) + 1] or "Default"
        local groups = BoneGroups:GetGroups(folderName)
        for i,g in ipairs(groups) do self.groupMenu:AddItem(g, i-1) end
        self.groupMenu:SetSel(0)
    end
end

function JM_BoneHighlightTool:HandleMessage(moho, view, msg)
    local skel = moho:Skeleton()
    if msg == self.syncCheckbox then
        self.syncWithMoho = self.syncCheckbox:Value()
        if self.syncWithMoho then self.syncCheckbox:SetTextColor(0.5,0.15,0.6) else self.syncCheckbox:SetTextColor(1,0,0) end
    elseif msg == self.escCheckbox then self.clearOnEscEnabled = self.escCheckbox:Value()
    elseif msg == self.strengthInput then
        local val = tonumber(self.strengthInput:GetValue()) or 0.0
        if skel then for i=0, skel:CountBones()-1 do if self.highlightedBones[i] then skel:Bone(i).fStrength = val end end end
        moho:UpdateUI(); moho.view:DrawMe()
    elseif msg == self.cloneButton then self:CloneBones(moho, false)
    elseif msg == self.mirrorButton then self:CloneBones(moho, true)
    elseif msg == self.saveGroupBtn then
        if not skel then moho:MessageBox("No bone layer active") return end
        local highlightedList = {}
        for i=0, skel:CountBones()-1 do if self.highlightedBones[i] then table.insert(highlightedList, i) end end
        if #highlightedList == 0 then moho:MessageBox("No bones highlighted to save") return end
        local folderName = (self.groupFolderInput and self.groupFolderInput:GetValue()) or "Default"
        local folderNotes = (self.groupNotesInput and self.groupNotesInput:GetValue()) or ""
        -- ensure folder exists and update notes if provided
        BoneGroups:EnsureDefaultFolder()
        local ok, err = BoneGroups:AddFolder(folderName, folderNotes)
        if not ok then
            -- folder existed, optionally update notes if provided
            if folderNotes and folderNotes ~= "" then BoneGroups:UpdateFolderNotes(folderName, folderNotes) end
        end
        local bonesArray, err2 = BoneGroups:CollectBonesFromSkeleton(moho, highlightedList)
        if not bonesArray then moho:MessageBox("Error collecting bones: "..tostring(err2)); return end
        local groupName = (self.groupNameInput and self.groupNameInput:GetValue()) or "group"
        local notes = "" -- group notes could be asked later; using empty for now
        local mohoVer = (moho and moho:AppVersion and moho:AppVersion()) or "unknown"
        local ok2, err3 = BoneGroups:SaveGroup(folderName, groupName, bonesArray, notes, mohoVer)
        if not ok2 then moho:MessageBox("Error saving group: "..tostring(err3)) else moho:MessageBox("Saved group '"..groupName.."' in folder '"..folderName.."'") end
        self:UpdateWidgets(moho)
    elseif msg == self.applyGroupBtn then
        if not skel then moho:MessageBox("No bone layer active"); return end
        local folders = BoneGroups:GetFolders(); local folderName = folders[(self.folderMenu and self.folderMenu:Sel())+1] or "Default"
        local groups = BoneGroups:GetGroups(folderName); local groupName = groups[(self.groupMenu and self.groupMenu:Sel())+1]
        if not groupName then moho:MessageBox("No group selected"); return end
        local options = {
            mirror = false,
            mirrorMode = self.axisPopup and self.axisPopup:Sel() or 0,
            customX = self.customXInput and self.customXInput:FloatValue() or 0,
            useOffset = self.offsetToggle and self.offsetToggle:Value() or false,
            offsetX = self.offsetXInput and self.offsetXInput:FloatValue() or 0,
            offsetY = self.offsetYInput and self.offsetYInput:FloatValue() or 0,
            offsetMode = self.offsetPopup and self.offsetPopup:Sel() or 0,
            cloneCount = self.cloneCountInput and self.cloneCountInput:IntValue() or 1
        }
        -- honor mirror button state: we will check if user pressed mirror previously; default false
        -- For simplicity, 'Apply Group' will respect current mirror toggle if mirrorButton label was last used.
        -- We'll ask the user via a simple confirmation checkbox: if replace highlights checked, set highlights.
        local created = BoneGroups:ApplyGroupToLayer(moho, folderName, groupName, options)
        if created then
            if self.replaceHighlightsCheckbox and self.replaceHighlightsCheckbox:Value() then
                local newH = {}
                for _, id in ipairs(created) do newH[id] = true end
                -- Note: mapping between bone IDs and skeleton indices may vary; we approximate by matching created IDs as indices if possible
                -- For safety, clear previous highlights and mark newly created bone IDs (works in many Moho versions)
                self.highlightedBones = {}
                for _, id in ipairs(created) do
                    -- try to find index of bone by id
                    for i=0, skel:CountBones()-1 do
                        if skel:BoneID(skel:Bone(i)) == id then self.highlightedBones[i] = true; break end
                    end
                end
            end
            moho:MessageBox("Applied group '"..groupName.."' from folder '"..folderName.."'")
        else
            moho:MessageBox("Failed to apply group")
        end
        moho:UpdateUI(); moho.view:DrawMe()
    end
end

function JM_BoneHighlightTool:CloneBones(moho, mirror)
    local skel = moho:Skeleton()
    if not skel then return end
    local newHighlights = {}
    local mode = self.axisPopup and self.axisPopup:Sel() or 0
    local customX = self.customXInput and self.customXInput:FloatValue() or 0
    local useOffset = self.offsetToggle and self.offsetToggle:Value() or false
    local dx = self.offsetXInput and self.offsetXInput:FloatValue() or 0
    local dy = self.offsetYInput and self.offsetYInput:FloatValue() or 0
    local offsetMode = self.offsetPopup and self.offsetPopup:Sel() or 0
    local cloneCount = self.cloneCountInput and self.cloneCountInput:IntValue() or 1
    if cloneCount < 1 then cloneCount = 1 end
    local strength = tonumber(self.strengthInput:GetValue()) or 0.0
    for c=1, cloneCount do
        local cloneIndex = c-1
        for i=0, skel:CountBones()-1 do
            if self.highlightedBones[i] then
                local bone = skel:Bone(i)
                local newPos = {x = bone.fPos.x, y = bone.fPos.y}
                local newAngle = bone.fAngle
                if mirror then newPos, newAngle = Helpers.CalcMirror(newPos, newAngle, mode, customX) end
                newPos = Helpers.ApplyOffset(newPos, dx, dy, cloneIndex, useOffset, offsetMode)
                local newBone = skel:AddBone(bone)
                newBone.fPos.x = newPos.x; newBone.fPos.y = newPos.y
                newBone.fAngle = newAngle
                newBone.fStrength = strength
                local newName = Helpers.GenerateCloneName(bone:Name and bone:Name() or bone.fName or "bone", mirror, c)
                if newBone.SetName then pcall(function() newBone:SetName(newName) end) elseif newBone.fName then newBone.fName = newName end
                newHighlights[newBone.fID] = true
            end
        end
    end
    -- convert newHighlights (by boneID) into index-based highlightedBones
    local updated = {}
    for id,_ in pairs(newHighlights) do
        for i=0, skel:CountBones()-1 do
            if skel:BoneID(skel:Bone(i)) == id then updated[i] = true; break end
        end
    end
    self.highlightedBones = updated
    if self.syncWithMoho then for i=0, skel:CountBones()-1 do skel:Bone(i).fSelected = self.highlightedBones[i] or false end end
    moho:UpdateUI(); moho.view:DrawMe()
end
