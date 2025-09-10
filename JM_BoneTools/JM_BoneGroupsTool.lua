-- **************************************************
-- JM Bone Groups Tool (Tool 2 of package)
-- **************************************************

ScriptName = "JM_BoneGroupsTool"

JM_BoneGroupsTool = {}

function JM_BoneGroupsTool:Name() return "JM Bone Library" end
function JM_BoneGroupsTool:Version() return "0.9" end
function JM_BoneGroupsTool:Description() return "Browse and apply saved bone groups, edit metadata." end
function JM_BoneGroupsTool:Creator() return "You + ChatGPT" end
function JM_BoneGroupsTool:UILabel() return "Bone Library" end

local BoneGroups = dofile("JM_BoneGroups.lua")
local Helpers = dofile("JM_BoneHighlightHelpers.lua")

function JM_BoneGroupsTool:IsEnabled(moho) return true end

function JM_BoneGroupsTool:DoLayout(moho, layout)
    -- Folder controls
    self.newFolderInput = LM.GUI.TextControl(0, "", 0, LM.GUI.FIELD_STRING, "New Folder Name:")
    layout:AddChild(self.newFolderInput, LM.GUI.ALIGN_LEFT, 0)
    self.newFolderNotes = LM.GUI.TextControl(0, "", 0, LM.GUI.FIELD_STRING, "Folder Notes (optional):")
    layout:AddChild(self.newFolderNotes, LM.GUI.ALIGN_LEFT, 0)
    self.createFolderBtn = LM.GUI.Button("Create Folder", 0)
    layout:AddChild(self.createFolderBtn, LM.GUI.ALIGN_LEFT, 0)
    layout:AddChild(LM.GUI.Divider(true), LM.GUI.ALIGN_FILL)
    -- Folder & Group dropdowns
    self.folderMenu = LM.GUI.PopupMenu(120, false); layout:AddChild(self.folderMenu, LM.GUI.ALIGN_LEFT, 0)
    self.groupMenu = LM.GUI.PopupMenu(121, false); layout:AddChild(self.groupMenu, LM.GUI.ALIGN_LEFT, 0)
    self.loadGroupBtn = LM.GUI.Button("Load Group Into Layer", 0); layout:AddChild(self.loadGroupBtn, LM.GUI.ALIGN_LEFT, 0)
    self.deleteGroupBtn = LM.GUI.Button("Delete Group", 0); layout:AddChild(self.deleteGroupBtn, LM.GUI.ALIGN_LEFT, 0)
    layout:AddChild(LM.GUI.Divider(true), LM.GUI.ALIGN_FILL)
    -- Metadata viewer (simple labels)
    self.metaText = LM.GUI.StaticText("", 0)
    layout:AddChild(self.metaText, LM.GUI.ALIGN_LEFT, 0)
    self.editFolderNotesBtn = LM.GUI.Button("Edit Folder Notes", 0); layout:AddChild(self.editFolderNotesBtn, LM.GUI.ALIGN_LEFT, 0)
    self.editGroupNotesBtn = LM.GUI.Button("Edit Group Notes", 0); layout:AddChild(self.editGroupNotesBtn, LM.GUI.ALIGN_LEFT, 0)
end

function JM_BoneGroupsTool:UpdateWidgets(moho)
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
    self:RefreshMeta(moho)
end

function JM_BoneGroupsTool:RefreshMeta(moho)
    local folders = BoneGroups:GetFolders()
    local folderName = folders[(self.folderMenu and self.folderMenu:Sel()) + 1] or "Default"
    local groups = BoneGroups:GetGroups(folderName)
    local groupName = groups[(self.groupMenu and self.groupMenu:Sel()) + 1]
    local folderObj = BoneGroups:GetFolderObj(folderName)
    local groupObj = groupName and BoneGroups:GetGroup(folderName, groupName) or nil
    local lines = {}
    table.insert(lines, "Folder: "..(folderName or "Default"))
    if folderObj then
        table.insert(lines, "Folder Created: "..(folderObj.createdAt or "n/a").." by "..(folderObj.createdBy or "n/a"))
        table.insert(lines, "Folder Last Edited: "..(folderObj.lastEditedAt or "n/a").." by "..(folderObj.lastEditedBy or "n/a"))
        table.insert(lines, "Folder Notes: "..(folderObj.notes or ""))
    end
    if groupObj then
        table.insert(lines, "---- Group ----")
        table.insert(lines, "Group: "..(groupObj.name or "n/a"))
        table.insert(lines, "Bones: "..tostring(groupObj.boneCount or (#(groupObj.bones) or 0)))
        table.insert(lines, "Created: "..(groupObj.createdAt or "n/a").." by "..(groupObj.createdBy or "n/a"))
        table.insert(lines, "Last Edited: "..(groupObj.lastEditedAt or "n/a").." by "..(groupObj.lastEditedBy or "n/a"))
        table.insert(lines, "Notes: "..(groupObj.notes or ""))
    end
    self.metaText:SetText(table.concat(lines, "\n"))
end

function JM_BoneGroupsTool:HandleMessage(moho, view, msg)
    if msg == self.createFolderBtn then
        local name = self.newFolderInput and self.newFolderInput:GetValue() or ""
        local notes = self.newFolderNotes and self.newFolderNotes:GetValue() or ""
        if name == "" then moho:MessageBox("Folder name required") return end
        local ok, err = BoneGroups:AddFolder(name, notes)
        if not ok then moho:MessageBox("Could not create folder: "..tostring(err)) else moho:MessageBox("Folder created: "..name) end
        self:UpdateWidgets(moho)
    elseif msg == self.loadGroupBtn then
        local folders = BoneGroups:GetFolders(); local folderName = folders[(self.folderMenu and self.folderMenu:Sel())+1] or "Default"
        local groups = BoneGroups:GetGroups(folderName); local groupName = groups[(self.groupMenu and self.groupMenu:Sel())+1]
        if not groupName then moho:MessageBox("No group selected"); return end
        local options = { mirror = false, mirrorMode = 0, customX = 0, useOffset = false, offsetX = 0, offsetY = 0, offsetMode = 0, cloneCount = 1 }
        BoneGroups:ApplyGroupToLayer(moho, folderName, groupName, options)
        moho:MessageBox("Loaded group '"..groupName.."' into current layer")
        self:RefreshMeta(moho)
    elseif msg == self.deleteGroupBtn then
        local folders = BoneGroups:GetFolders(); local folderName = folders[(self.folderMenu and self.folderMenu:Sel())+1] or "Default"
        local groups = BoneGroups:GetGroups(folderName); local groupName = groups[(self.groupMenu and self.groupMenu:Sel())+1]
        if not groupName then moho:MessageBox("No group selected"); return end
        local ok = BoneGroups:DeleteGroup(folderName, groupName)
        if ok then moho:MessageBox("Deleted group: "..groupName) else moho:MessageBox("Failed to delete group") end
        self:UpdateWidgets(moho)
    elseif msg == self.editFolderNotesBtn then
        local folders = BoneGroups:GetFolders(); local folderName = folders[(self.folderMenu and self.folderMenu:Sel())+1] or "Default"
        local folderObj = BoneGroups:GetFolderObj(folderName)
        local current = folderObj and folderObj.notes or ""
        local d = LM.GUI.SimpleDialog("Edit Folder Notes", {}) 
        local layout = d:GetLayout()
        d.notesBox = LM.GUI.TextControl(0, current, 0, LM.GUI.FIELD_STRING, "")
        layout:AddChild(d.notesBox, LM.GUI.ALIGN_FILL)
        if d:DoModal() ~= LM.GUI.MSG_CANCEL then
            local newNotes = d.notesBox:GetValue()
            BoneGroups:UpdateFolderNotes(folderName, newNotes)
            self:RefreshMeta(moho)
            moho:MessageBox("Folder notes updated")
        end
    elseif msg == self.editGroupNotesBtn then
        local folders = BoneGroups:GetFolders(); local folderName = folders[(self.folderMenu and self.folderMenu:Sel())+1] or "Default"
        local groups = BoneGroups:GetGroups(folderName); local groupName = groups[(self.groupMenu and self.groupMenu:Sel())+1]
        if not groupName then moho:MessageBox("No group selected"); return end
        local g = BoneGroups:GetGroup(folderName, groupName)
        local current = g and g.notes or ""
        local d = LM.GUI.SimpleDialog("Edit Group Notes", {}) 
        local layout = d:GetLayout()
        d.notesBox = LM.GUI.TextControl(0, current, 0, LM.GUI.FIELD_STRING, "")
        layout:AddChild(d.notesBox, LM.GUI.ALIGN_FILL)
        if d:DoModal() ~= LM.GUI.MSG_CANCEL then
            local newNotes = d.notesBox:GetValue()
            BoneGroups:UpdateGroupNotes(folderName, groupName, newNotes)
            self:RefreshMeta(moho)
            moho:MessageBox("Group notes updated")
        end
    end
    self:RefreshMeta(moho)
end
