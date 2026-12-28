local addonName = ...

local frame = CreateFrame("Frame", "LocalTimeClockFrame", UIParent, "BackdropTemplate")
frame:SetWidth(210)
frame:SetHeight(32)
frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 }
})
frame:SetBackdropColor(0, 0, 0, 0.75)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetClampedToScreen(true)

local clockText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
clockText:SetPoint("CENTER", frame, "CENTER", 0, 0)
local fontPath, fontSize, fontFlags = clockText:GetFont()
clockText:SetFont(fontPath, math.floor(fontSize * 0.7 + 0.5), fontFlags)

local function savePosition()
    local point, _, relativePoint, x, y = frame:GetPoint()
    LocalTimeClockDB.point = point
    LocalTimeClockDB.relativePoint = relativePoint
    LocalTimeClockDB.x = x
    LocalTimeClockDB.y = y
end

frame:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)

frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    savePosition()
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    self.elapsed = (self.elapsed or 0) + elapsed
    if self.elapsed >= 0.25 then
        self.elapsed = 0
        local _, _, _, latencyWorld = GetNetStats()
        clockText:SetFormattedText("%s  |  %d FPS  |  %d ms", date("%H:%M:%S"), GetFramerate(), latencyWorld)
    end
end)

local function showHelp()
    DEFAULT_CHAT_FRAME:AddMessage("LocalTimeClock commands: /ltc show, /ltc hide, /ltc reset")
end

SLASH_LOCALTIMECLOCK1 = "/ltc"
SlashCmdList.LOCALTIMECLOCK = function(command)
    command = string.lower(command or "")

    if command == "hide" then
        frame:Hide()
        LocalTimeClockDB.hidden = true
    elseif command == "show" then
        frame:Show()
        LocalTimeClockDB.hidden = false
    elseif command == "reset" then
        frame:ClearAllPoints()
        frame:SetPoint("TOP", UIParent, "TOP", 0, -40)
        LocalTimeClockDB.hidden = false
        frame:Show()
        savePosition()
    else
        showHelp()
    end
end

local function restoreSettings()
    LocalTimeClockDB = LocalTimeClockDB or {}

    frame:ClearAllPoints()
    frame:SetPoint(
        LocalTimeClockDB.point or "TOP",
        UIParent,
        LocalTimeClockDB.relativePoint or "TOP",
        LocalTimeClockDB.x or 0,
        LocalTimeClockDB.y or -40
    )
    frame:SetShown(not LocalTimeClockDB.hidden)
end

-- Saved variables are only available once ADDON_LOADED fires for this addon.
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, loadedAddon)
    if loadedAddon == addonName then
        self:UnregisterEvent("ADDON_LOADED")
        restoreSettings()
    end
end)
