-- Unit tests for LocalTimeClock. Requires Lua 5.1 or LuaJIT, like the game.
-- Run from the addon folder: lua tests/run.lua

local ADDON = "LocalTimeClock"

---------------------------------------------------------------------------
-- Fake WoW API: only what the addon uses
---------------------------------------------------------------------------

local function newFontString()
    local fontString = { font = { "Fonts\\FRIZQT__.TTF", 16, "" } }
    function fontString:SetPoint() end
    function fontString:GetFont() return unpack(self.font) end
    function fontString:SetFont(...) self.font = { ... } end
    function fontString:SetFormattedText(...) self.text = string.format(...) end
    return fontString
end

local function newFrame()
    local frame = { shown = true, scripts = {}, events = {}, points = {} }
    for _, name in ipairs({
        "SetWidth", "SetHeight", "SetBackdrop", "SetBackdropColor",
        "EnableMouse", "SetClampedToScreen",
    }) do
        frame[name] = function() end
    end
    function frame:SetMovable(movable) self.movable = movable end
    function frame:RegisterForDrag(button) self.dragButton = button end
    function frame:CreateFontString()
        self.fontString = newFontString()
        return self.fontString
    end
    function frame:SetScript(name, handler) self.scripts[name] = handler end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:SetShown(shown) self.shown = shown and true or false end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function frame:GetPoint() return unpack(self.points[1], 1, 5) end
    function frame:StartMoving() self.moving = true end
    function frame:StopMovingOrSizing() self.moving = false end
    return frame
end

local function fireEvent(frame, event, ...)
    if frame.events[event] then
        frame.scripts.OnEvent(frame, event, ...)
    end
end

-- Runs the addon file, as the game does before saved variables exist.
local function loadFiles()
    local env = { messages = {} }
    LocalTimeClockDB = nil
    SLASH_LOCALTIMECLOCK1 = nil
    SlashCmdList = {}
    UIParent = {}
    DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, message) env.messages[#env.messages + 1] = message end,
    }
    CreateFrame = function()
        env.frame = newFrame()
        return env.frame
    end
    GetFramerate = function() return 59.94 end
    GetNetStats = function() return 0, 0, 11, 35 end -- in, out, home, world
    date = function(format)
        return os.date(format, os.time({ year = 2026, month = 1, day = 2, hour = 15, min = 4, sec = 5 }))
    end

    assert(loadfile(ADDON .. ".lua"))(ADDON, {})
    return env
end

-- Full login or reload: run the file, load saved variables, fire the event.
local function login(savedVariables)
    local env = loadFiles()
    LocalTimeClockDB = savedVariables
    fireEvent(env.frame, "ADDON_LOADED", ADDON)
    return env
end

local function slash(command)
    SlashCmdList.LOCALTIMECLOCK(command)
end

---------------------------------------------------------------------------
-- Assertions
---------------------------------------------------------------------------

local function equal(actual, expected, what)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s",
            what, tostring(expected), tostring(actual)), 2)
    end
end

local function anchoredAt(frame, point, relativePoint, x, y)
    equal(#frame.points, 1, "number of anchors")
    local anchor = frame.points[1]
    equal(anchor[1], point, "point")
    equal(anchor[2], UIParent, "relative frame")
    equal(anchor[3], relativePoint, "relative point")
    equal(anchor[4], x, "x")
    equal(anchor[5], y, "y")
end

---------------------------------------------------------------------------
-- Tests
---------------------------------------------------------------------------

local tests = {}
local function test(name, run) tests[#tests + 1] = { name = name, run = run } end

test("first login shows the clock at the top center", function()
    local env = login(nil)
    equal(env.frame.shown, true, "shown")
    anchoredAt(env.frame, "TOP", "TOP", 0, -40)
    equal(type(LocalTimeClockDB), "table", "saved variables type")
end)

test("saved position is restored", function()
    local env = login({ point = "LEFT", relativePoint = "BOTTOMLEFT", x = 12, y = 34 })
    anchoredAt(env.frame, "LEFT", "BOTTOMLEFT", 12, 34)
end)

test("another addon loading does not trigger the restore", function()
    local env = loadFiles()
    LocalTimeClockDB = { hidden = true }
    fireEvent(env.frame, "ADDON_LOADED", "SomeOtherAddon")
    equal(env.frame.shown, true, "shown after other addon")
    fireEvent(env.frame, "ADDON_LOADED", ADDON)
    equal(env.frame.shown, false, "shown after own load")
    equal(env.frame.events.ADDON_LOADED, nil, "still listening")
end)

test("/ltc hide survives a reload", function()
    local env = login(nil)
    slash("hide")
    equal(env.frame.shown, false, "shown after hide")
    equal(login(LocalTimeClockDB).frame.shown, false, "shown after reload")
end)

test("/ltc show survives a reload", function()
    local env = login({ hidden = true })
    slash("show")
    equal(env.frame.shown, true, "shown after show")
    equal(login(LocalTimeClockDB).frame.shown, true, "shown after reload")
end)

test("/ltc reset shows the clock and saves the default position", function()
    local env = login({ point = "LEFT", relativePoint = "LEFT", x = 1, y = 2, hidden = true })
    slash("reset")
    equal(env.frame.shown, true, "shown")
    anchoredAt(env.frame, "TOP", "TOP", 0, -40)
    env = login(LocalTimeClockDB)
    equal(env.frame.shown, true, "shown after reload")
    anchoredAt(env.frame, "TOP", "TOP", 0, -40)
end)

test("commands ignore case", function()
    local env = login(nil)
    slash("HIDE")
    equal(env.frame.shown, false, "shown")
end)

test("empty, missing and unknown commands print help", function()
    local env = login(nil)
    equal(SLASH_LOCALTIMECLOCK1, "/ltc", "slash command")
    slash("")
    slash(nil)
    slash("nonsense")
    equal(#env.messages, 3, "number of messages")
    for _, message in ipairs(env.messages) do
        assert(message:find("/ltc show", 1, true), "help should list /ltc show")
    end
    equal(env.frame.shown, true, "shown")
end)

test("dragging moves the clock and survives a reload", function()
    local env = login(nil)
    local frame = env.frame
    equal(frame.movable, true, "movable")
    equal(frame.dragButton, "LeftButton", "drag button")
    frame.scripts.OnDragStart(frame)
    equal(frame.moving, true, "moving during drag")
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", -50, 75)
    frame.scripts.OnDragStop(frame)
    equal(frame.moving, false, "moving after drag")
    anchoredAt(login(LocalTimeClockDB).frame, "CENTER", "CENTER", -50, 75)
end)

test("text shows 24-hour time, FPS and world latency", function()
    local frame = login(nil).frame
    frame.scripts.OnUpdate(frame, 0.25)
    equal(frame.fontString.text, "15:04:05  |  59 FPS  |  35 ms", "text")
end)

test("text updates at most every 0.25 seconds", function()
    local frame = login(nil).frame
    frame.scripts.OnUpdate(frame, 0.125)
    equal(frame.fontString.text, nil, "text after 0.125 s")
    frame.scripts.OnUpdate(frame, 0.125)
    assert(frame.fontString.text, "text should be set after 0.25 s")
    frame.fontString.text = nil
    frame.scripts.OnUpdate(frame, 0.125)
    equal(frame.fontString.text, nil, "text 0.125 s after an update")
end)

test(".toc declares the saved variables and lists files that exist", function()
    local savedVariables, files = nil, {}
    for line in io.lines(ADDON .. ".toc") do
        line = line:gsub("%s+$", "")
        savedVariables = line:match("^## SavedVariables:%s*(.+)") or savedVariables
        if line ~= "" and line:sub(1, 1) ~= "#" then
            files[#files + 1] = line
            local file = assert(io.open((line:gsub("\\", "/"))))
            file:close()
        end
    end
    equal(savedVariables, "LocalTimeClockDB", "SavedVariables")
    equal(files[1], "LocalTimeClock.lua", "first file")
end)

---------------------------------------------------------------------------
-- Runner
---------------------------------------------------------------------------

local failed = 0
for _, t in ipairs(tests) do
    local ok, message = pcall(t.run)
    print((ok and "ok    " or "FAIL  ") .. t.name)
    if not ok then
        failed = failed + 1
        print("      " .. tostring(message))
    end
end
print(string.format("%d passed, %d failed", #tests - failed, failed))
os.exit(failed == 0 and 0 or 1)
