--!nocheck
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local GEnv = (type(getgenv) == "function" and getgenv()) or _G
if type(GEnv.__GPTWIN_UNLOAD) == "function" then pcall(GEnv.__GPTWIN_UNLOAD) end

local CFG_FILE = "gptwin_cfg_v2.json"
local DEFAULTS = {
    bhop = true, auto = true, noShift = true, maxSpd = 50, accel = 1.5,
    aim = false, aimFov = 140, aimSmooth = 6, aimPart = "Head", aimVis = true, aimTeam = true,
    aimPredict = 0.08, aimDist = 400, aimSticky = true, aimFovShow = true,
    rs = true, rsLearn = true, rsMin = 0, rsOnly = true, rsSigma = 18, rsMissPen = 0.35, rsHitBoost = 1.6, rsMoveZero = true, rsDefHold = true, rsTick = 2,
    peek = false, peekDist = 7, peekHold = 0.35, peekRange = 300, peekOnce = false, peekReturn = true, ct = false, ctText = "gpt win", ctAnim = "Static", ctSpeed = 8, axPitchFlip = false, axPitchA = "Down", axPitchB = "Up", axPitchSpeed = 3, axManual = false, axManualSpeed = 20, axManualRand = true, axAB = true, axOverlap = true, axBJit = true, axBRand = true, axFree = false, axLagPulse = false, axLagLo = 1, axLagHi = 14, axLagSpeed = 12, axAir = false, axAirPitch = "Up", axAirYaw = 90, xSilent = false, xUnchoke = true, xFlick = true, xFlickAmt = 100, xFlickFrames = 5, xBrute = false, xBruteSpeed = 2, xPitch = "Off", xHeadDmg = 0, xBodyDmg = 0, xLegDmg = 0, prec = true, precHc = 70, precAir = true, xBaim = false, xSafe = false, xMulti = 0, xAwall = false, xMode = "Adaptive", xMiss = 1, xBaimMiss = 2, xAuto = true, autoBox = true, autoBoxMiss = 2, aa = false, aaPreset = "Manual", aaPresetSpeed = 6, aaMinLimit = 20, lethal = true, rsPersist = true, aaYaw = 180, aaAt = true, aaMod = "Center", aaModOff = 30, aaPitch = "Down", aaL = 84, aaR = 84, aaInv = "Jitter", aaSpeed = 4, aaFl = false, aaFlLim = 6, aaFlVar = 0, aaFlick = false, aaFlickEvery = 14, aaFlickAmt = 90,
    rage = false, rageHc = 60, rageMd = 20, rageAirOn = true, rageHcAir = 35, rageBaimMiss = 2, rageSafe = false, rageHead = true, rageBody = true, rageLegs = false,
    esp = false, espBox = true, espName = true, espHp = true, espDist = true, espTeam = true, espMax = 800,
}
local S = {}
for k, v in pairs(DEFAULTS) do S[k] = v end

if type(isfile) == "function" and type(readfile) == "function" then
    pcall(function()
        if isfile(CFG_FILE) then
            local data = HttpService:JSONDecode(readfile(CFG_FILE))
            for k, v in pairs(data) do
                if DEFAULTS[k] ~= nil and type(DEFAULTS[k]) == type(v) then S[k] = v end
            end
        end
    end)
end

local saveQueued = false
local function save()
    if saveQueued or type(writefile) ~= "function" then return end
    saveQueued = true
    task.delay(1, function()
        saveQueued = false
        pcall(writefile, CFG_FILE, HttpService:JSONEncode(S))
    end)
end

local conns, undo = {}, {}
local ST = { bhop = "loading..." }
local RZ = { hits = 0, miss = 0, last = "-" }

local function bind(signal, fn)
    local c = signal:Connect(fn)
    conns[#conns + 1] = c
    return c
end

local function hookField(tbl, name, factory)
    local orig = tbl[name]
    if type(orig) ~= "function" then return false end
    local wrapper = factory(orig)
    local ok = pcall(function() tbl[name] = wrapper end)
    if not ok and type(setreadonly) == "function" then
        pcall(setreadonly, tbl, false)
        ok = pcall(function() tbl[name] = wrapper end)
    end
    if not ok then return false end
    undo[#undo + 1] = function() pcall(function() tbl[name] = orig end) end
    return true
end

local function findMod(...)
    local node = RS
    for _, part in ipairs({ ... }) do
        node = node and node:WaitForChild(part, 5)
    end
    return node
end

task.spawn(function()
    local ok, err = pcall(function()
        if type(require) ~= "function" then ST.bhop = "require() unavailable" return end
        local ev = findMod("SharedEngine", "ev")
        local cI = ev and ev:WaitForChild("ef", 5)
        local dd = ev and ev:WaitForChild("dd", 5)
        local mI = dd and dd:WaitForChild("u", 5)
        if not (cI and mI) then ST.bhop = "MoveEngine path not found" return end
        local consts, ME = require(cI), require(mI)
        if type(ME) ~= "table" then ST.bhop = "MoveEngine is not a table" return end
        local BASE = (type(consts) == "table" and consts.MAX_BHOP_SPEED) or 29

        local a = hookField(ME, "SetMovementOptions", function(orig)
            return function(autoBhop, wide, fastStop, fastStopAir, fastLadder)
                if S.bhop then return orig(true, wide, S.prec or fastStop, S.prec or fastStopAir, fastLadder) end
                return orig(autoBhop, wide, S.prec or fastStop, S.prec or fastStopAir, fastLadder)
            end
        end)
        local b = hookField(ME, "Step", function(orig)
            return function(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21)
                if S.bhop and ME.IsInitialized() then
                    if S.auto and a2 == true and a5 ~= true then a5 = true end
                    if S.noShift and a5 == true and not ME.IsOnGround() then a7 = false end
                    if a5 == true then
                        local base = (type(a9) == "number" and a9 > 0) and a9 or 1
                        a9 = base * S.accel
                        local target = S.maxSpd / BASE
                        local cur = (type(a10) == "number" and a10 > 0) and a10 or 1
                        if cur < target then a10 = target end
                    end
                end
                return orig(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21)
            end
        end)
        ST.bhop = (a and b) and "hooked OK" or "hook failed (Step/Options missing)"
    end)
    if not ok then ST.bhop = "error: " .. tostring(err):sub(1, 60) end
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function isEnemy(plr)
    if plr == LP then return false end
    if LP.Team ~= nil and plr.Team == LP.Team then return false end
    return true
end

local function charParts(plr)
    local c = plr.Character
    if not c then return nil end
    local hum = c:FindFirstChildOfClass("Humanoid")
    local hrp = c:FindFirstChild("HumanoidRootPart")
    if not (hum and hrp) or hum.Health <= 0 then return nil end
    return c, hum, hrp
end

local PART_CHOICES = { "Head", "Torso", "Closest" }

local function pickPart(c, hrp, cam, center)
    local choice = S.aimPart
    if choice == "Head" then return c:FindFirstChild("Head") or hrp end
    if choice == "Torso" then return c:FindFirstChild("UpperTorso") or c:FindFirstChild("Torso") or hrp end
    local best, bd = nil, math.huge
    for _, name in ipairs({ "Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso" }) do
        local p = c:FindFirstChild(name)
        if p then
            local v, on = cam:WorldToViewportPoint(p.Position)
            if on then
                local d = (Vector2.new(v.X, v.Y) - center).Magnitude
                if d < bd then best, bd = p, d end
            end
        end
    end
    return best or hrp
end

local function visible(cam, part, c)
    local my = LP.Character
    rayParams.FilterDescendantsInstances = my and { my } or {}
    local origin = cam.CFrame.Position
    local res = Workspace:Raycast(origin, part.Position - origin, rayParams)
    return res == nil or (res.Instance and res.Instance:IsDescendantOf(c))
end

local aimTarget = nil
local function findTarget(cam)
    local size = cam.ViewportSize
    local center = Vector2.new(size.X / 2, size.Y / 2)
    local myChar = LP.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if aimTarget and S.aimSticky then
        local c, hum, hrp = charParts(aimTarget)
        if c then
            local part = pickPart(c, hrp, cam, center)
            local v, on = cam:WorldToViewportPoint(part.Position)
            if on and (Vector2.new(v.X, v.Y) - center).Magnitude <= S.aimFov * 1.15 and (not S.aimVis or visible(cam, part, c)) then
                return aimTarget, part
            end
        end
        aimTarget = nil
    end
    local bestPlr, bestPart, bestD = nil, nil, S.aimFov
    for _, plr in ipairs(Players:GetPlayers()) do
        if isEnemy(plr) or (not S.aimTeam and plr ~= LP) then
            local c, hum, hrp = charParts(plr)
            if c then
                if not myHrp or (hrp.Position - myHrp.Position).Magnitude <= S.aimDist then
                    local part = pickPart(c, hrp, cam, center)
                    local v, on = cam:WorldToViewportPoint(part.Position)
                    if on then
                        local d = (Vector2.new(v.X, v.Y) - center).Magnitude
                        if d < bestD and (not S.aimVis or visible(cam, part, c)) then
                            bestPlr, bestPart, bestD = plr, part, d
                        end
                    end
                end
            end
        end
    end
    aimTarget = bestPlr
    return bestPlr, bestPart
end

bind(RunService.RenderStepped, function(dt)
    if not S.aim then aimTarget = nil return end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local plr, part = findTarget(cam)
    if not (plr and part) then return end
    local vel = part.AssemblyLinearVelocity or Vector3.zero
    local aimPos = part.Position + vel * S.aimPredict
    local goal = CFrame.lookAt(cam.CFrame.Position, aimPos)
    local alpha = math.clamp((dt * 60) / math.max(S.aimSmooth, 1), 0, 1)
    cam.CFrame = cam.CFrame:Lerp(goal, alpha)
end)

local espObjects = {}

local function clearEsp(plr)
    local o = espObjects[plr]
    if not o then return end
    for _, inst in pairs(o) do
        if typeof(inst) == "Instance" then pcall(function() inst:Destroy() end) end
    end
    espObjects[plr] = nil
end

local guiParent
do
    local ok, h = pcall(function() return type(gethui) == "function" and gethui() or nil end)
    if ok and h then guiParent = h end
    if not guiParent then
        local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
        if ok2 and cg then guiParent = cg end
    end
    guiParent = guiParent or LP:WaitForChild("PlayerGui")
end

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local gui = mk("ScreenGui", {
    Name = "gptwin" .. math.random(1000, 9999), ResetOnSpawn = false, DisplayOrder = 999, IgnoreGuiInset = true,
}, guiParent)

local function ensureEsp(plr, c)
    local o = espObjects[plr]
    if o and o.char ~= c then clearEsp(plr) o = nil end
    if o then return o end
    o = { char = c }
    o.hl = mk("Highlight", {
        Adornee = c, FillTransparency = 0.75, OutlineTransparency = 0,
        FillColor = Color3.fromRGB(255, 105, 180), OutlineColor = Color3.fromRGB(255, 255, 255),
        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
    }, gui)
    local head = c:FindFirstChild("Head")
    if head then
        o.bb = mk("BillboardGui", {
            Adornee = head, Size = UDim2.fromOffset(120, 34), StudsOffset = Vector3.new(0, 2.4, 0), AlwaysOnTop = true,
        }, gui)
        o.txt = mk("TextLabel", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11,
            TextColor3 = Color3.fromRGB(255, 255, 255), TextStrokeTransparency = 0.4, Text = "",
        }, o.bb)
    end
    espObjects[plr] = o
    return o
end

local espAcc = 0
bind(RunService.Heartbeat, function(dt)
    espAcc = espAcc + dt
    if espAcc < 0.15 then return end
    espAcc = 0
    if not S.esp then
        for plr in pairs(espObjects) do clearEsp(plr) end
        return
    end
    local myChar = LP.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP then
            local c, hum, hrp = charParts(plr)
            local enemy = isEnemy(plr)
            local dist = (myHrp and hrp) and (hrp.Position - myHrp.Position).Magnitude or 0
            if c and (enemy or not S.espTeam) and dist <= S.espMax then
                local o = ensureEsp(plr, c)
                o.hl.Enabled = S.espBox
                o.hl.FillColor = enemy and Color3.fromRGB(255, 105, 180) or Color3.fromRGB(90, 200, 255)
                if o.txt then
                    local parts = {}
                    if S.espName then parts[#parts + 1] = plr.DisplayName end
                    if S.espHp then parts[#parts + 1] = math.floor(hum.Health) .. "hp" end
                    if S.espDist then parts[#parts + 1] = math.floor(dist) .. "st" end
                    o.txt.Text = table.concat(parts, "  ")
                    o.bb.Enabled = #parts > 0
                end
            else
                clearEsp(plr)
            end
        end
    end
end)

bind(Players.PlayerRemoving, clearEsp)

local function dumpModules()
    local SE = RS:FindFirstChild("SharedEngine")
    if not SE then return "SharedEngine not found" end
    local out = {}
    for _, n in ipairs({ "m", "r", "p", "ap", "aa" }) do
        local inst = SE:FindFirstChild(n)
        if inst and inst:IsA("ModuleScript") then
            local ok, mod = pcall(require, inst)
            out[#out + 1] = "[" .. n .. "] " .. (ok and type(mod) or "require failed")
            if ok and type(mod) == "table" then
                local okK, keys = pcall(function()
                    local list = {}
                    for k in pairs(mod) do list[#list + 1] = k end
                    table.sort(list, function(x, y) return tostring(x) < tostring(y) end)
                    return list
                end)
                if okK then
                    for _, k in ipairs(keys) do
                        local okV, v = pcall(function() return mod[k] end)
                        out[#out + 1] = " " .. tostring(k) .. ":" .. (okV and type(v) or "locked")
                    end
                else
                    out[#out + 1] = " (module is locked)"
                end
            end
        else
            out[#out + 1] = "[" .. n .. "] missing"
        end
    end
    return table.concat(out, "\n")
end

local C = {
    bg = Color3.fromRGB(16, 16, 22), panel = Color3.fromRGB(26, 26, 36), item = Color3.fromRGB(34, 34, 48),
    acc = Color3.fromRGB(255, 105, 180), txt = Color3.fromRGB(236, 236, 246), dim = Color3.fromRGB(140, 140, 165),
    off = Color3.fromRGB(70, 70, 92),
}
local function round(o, r) mk("UICorner", { CornerRadius = UDim.new(0, r) }, o) end

local panel = mk("Frame", { Size = UDim2.fromOffset(320, 300), Position = UDim2.fromOffset(62, 40), BackgroundColor3 = C.bg, Visible = false }, gui)
round(panel, 14)
mk("UIStroke", { Color = C.acc, Thickness = 1.4, Transparency = 0.25 }, panel)
mk("UIGradient", {
    Rotation = 90,
    Color = ColorSequence.new(Color3.fromRGB(26, 20, 38), Color3.fromRGB(12, 12, 18)),
}, panel)

local bubble = mk("TextButton", {
    Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(8, 40), BackgroundColor3 = Color3.fromRGB(34, 20, 44),
    Text = "gw", TextColor3 = Color3.fromRGB(255, 255, 255), Font = Enum.Font.GothamBlack, TextSize = 17, AutoButtonColor = false,
}, gui)
round(bubble, 23)
mk("UIGradient", {
    Rotation = 45,
    Color = ColorSequence.new(Color3.fromRGB(255, 105, 180), Color3.fromRGB(150, 80, 255)),
}, bubble)
local bubbleStroke = mk("UIStroke", { Color = Color3.fromRGB(255, 255, 255), Thickness = 2, Transparency = 0.35 }, bubble)

local aimBubble = mk("TextButton", {
    Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(12, 94), BackgroundColor3 = C.bg,
    Text = "A", TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 16, AutoButtonColor = false,
}, gui)
round(aimBubble, 19)
local aimStroke = mk("UIStroke", { Color = C.off, Thickness = 1.5 }, aimBubble)

local fovRing = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Visible = false,
}, gui)
round(fovRing, 1000)
mk("UIStroke", { Color = C.acc, Thickness = 1, Transparency = 0.5 }, fovRing)

local function makeDraggable(handle, target, onTap)
    local dragging, startPos, startIn, moved = false, nil, nil, false
    handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging, moved = true, false
            startIn, startPos = i.Position, target.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if onTap and not moved then onTap() end
                end
            end)
        end
    end)
    bind(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = i.Position - startIn
            if d.Magnitude > 6 then moved = true end
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

local refreshers = {}
local peekBubble, PK, setPeek
local function refreshAll()
    if peekBubble then peekBubble.Visible = S.peek if not S.peek and PK.on then setPeek(false) end end
    for _, fn in ipairs(refreshers) do fn() end
    aimBubble.TextColor3 = S.aim and C.acc or C.dim
    aimStroke.Color = S.aim and C.acc or C.off
    fovRing.Visible = S.aim and S.aimFovShow
    fovRing.Size = UDim2.fromOffset(S.aimFov * 2, S.aimFov * 2)
end

makeDraggable(bubble, bubble, function()
    panel.Visible = not panel.Visible
    local TS = game:GetService("TweenService")
    bubble.Size = UDim2.fromOffset(40, 40)
    TS:Create(bubble, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(46, 46) }):Play()
    TS:Create(bubbleStroke, TweenInfo.new(0.25), { Transparency = panel.Visible and 0 or 0.35 }):Play()
end)
makeDraggable(aimBubble, aimBubble, function() S.aim = not S.aim refreshAll() save() end)

peekBubble = mk("TextButton", {
    Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(12, 140), BackgroundColor3 = C.bg, Visible = false,
    Text = "PEEK", TextColor3 = C.dim, Font = Enum.Font.GothamBlack, TextSize = 11, AutoButtonColor = false,
}, gui)
round(peekBubble, 22)
local peekStroke = mk("UIStroke", { Color = C.off, Thickness = 2 }, peekBubble)
PK = { on = false, phase = "idle", side = 1, t = 0, origin = nil, tried = 0 }
setPeek = function(v)
    PK.on = v
    PK.phase = "idle"
    PK.origin = nil
    peekBubble.TextColor3 = v and C.acc or C.dim
    peekStroke.Color = v and C.acc or C.off
    if not v then
        local ch = LP.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if hum then hum:Move(Vector3.zero, false) end
    end
end
makeDraggable(peekBubble, peekBubble, function() setPeek(not PK.on) end)
undo[#undo + 1] = function() setPeek(false) end

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C.panel }, panel)
round(header, 10)
mk("TextLabel", {
    Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(12, 0), BackgroundTransparency = 1, Text = "gpt win  |  injector v15",
    TextColor3 = C.acc, Font = Enum.Font.GothamBlack, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
}, header)
local btnMin = mk("TextButton", { Size = UDim2.fromOffset(24, 20), Position = UDim2.new(1, -54, 0, 3), BackgroundColor3 = C.item, Text = "-", TextColor3 = C.txt, Font = Enum.Font.GothamBold, TextSize = 14 }, header)
local btnX = mk("TextButton", { Size = UDim2.fromOffset(24, 20), Position = UDim2.new(1, -28, 0, 3), BackgroundColor3 = C.item, Text = "x", TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 13 }, header)
round(btnMin, 5) round(btnX, 5)
makeDraggable(header, panel)
btnMin.MouseButton1Click:Connect(function() panel.Visible = false end)

local tabBar = mk("ScrollingFrame", { Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 34), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X }, panel)
mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, tabBar)
local pages, tabBtns, tabCount = {}, {}, 8

local function showPage(name)
    for n, p in pairs(pages) do p.Visible = (n == name) end
    for n, b in pairs(tabBtns) do
        b.BackgroundColor3 = (n == name) and C.acc or C.item
        b.TextColor3 = (n == name) and C.bg or C.txt
    end
end

local function newPage(name)
    local b = mk("TextButton", {
        Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.item, Text = name, TextColor3 = C.txt,
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false,
    }, tabBar)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, b)
    round(b, 8)
    local p = mk("ScrollingFrame", {
        Size = UDim2.new(1, -12, 1, -68), Position = UDim2.fromOffset(6, 64), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.acc, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
    }, panel)
    mk("UIListLayout", { Padding = UDim.new(0, 4) }, p)
    pages[name], tabBtns[name] = p, b
    b.MouseButton1Click:Connect(function() showPage(name) end)
    return p
end

local function row(page, height)
    local r = mk("Frame", { Size = UDim2.new(1, -4, 0, height or 30), BackgroundColor3 = C.item }, page)
    round(r, 8)
    return r
end

local function rowLabel(r, text, width)
    return mk("TextLabel", {
        Size = UDim2.new(1, -width, 1, 0), Position = UDim2.fromOffset(8, 0), BackgroundTransparency = 1, Text = text,
        TextColor3 = C.txt, Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    }, r)
end

local function addToggle(page, label, key)
    local r = row(page)
    rowLabel(r, label, 50)
    local hit = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, r)
    local pill = mk("Frame", { Size = UDim2.fromOffset(32, 16), Position = UDim2.new(1, -40, 0.5, -8), BackgroundColor3 = C.off }, r)
    round(pill, 8)
    local dot = mk("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = C.txt }, pill)
    round(dot, 6)
    local function refresh()
        pill.BackgroundColor3 = S[key] and C.acc or C.off
        dot.Position = S[key] and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2)
    end
    refresh()
    refreshers[#refreshers + 1] = refresh
    hit.MouseButton1Click:Connect(function() S[key] = not S[key] refreshAll() save() end)
end

local function addStepper(page, label, key, lo, hi, step, decimals)
    local r = row(page)
    rowLabel(r, label, 96)
    local minus = mk("TextButton", { Size = UDim2.fromOffset(22, 20), Position = UDim2.new(1, -90, 0.5, -10), BackgroundColor3 = C.off, Text = "-", TextColor3 = C.txt, Font = Enum.Font.GothamBold, TextSize = 14 }, r)
    local val = mk("TextLabel", { Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -66, 0.5, -10), BackgroundTransparency = 1, Text = "", TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 11 }, r)
    local plus = mk("TextButton", { Size = UDim2.fromOffset(22, 20), Position = UDim2.new(1, -28, 0.5, -10), BackgroundColor3 = C.off, Text = "+", TextColor3 = C.txt, Font = Enum.Font.GothamBold, TextSize = 14 }, r)
    round(minus, 5) round(plus, 5)
    local fmt = "%." .. (decimals or 0) .. "f"
    local function refresh() val.Text = string.format(fmt, S[key]) end
    refresh()
    refreshers[#refreshers + 1] = refresh
    local function bump(d)
        S[key] = tonumber(string.format("%.3f", math.clamp(S[key] + d * step, lo, hi)))
        refreshAll() save()
    end
    minus.MouseButton1Click:Connect(function() bump(-1) end)
    plus.MouseButton1Click:Connect(function() bump(1) end)
end

local function addChoice(page, label, key, options)
    local r = row(page)
    rowLabel(r, label, 90)
    local b = mk("TextButton", { Size = UDim2.fromOffset(78, 20), Position = UDim2.new(1, -84, 0.5, -10), BackgroundColor3 = C.off, Text = "", TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 11 }, r)
    round(b, 5)
    local function refresh() b.Text = tostring(S[key]) end
    refresh()
    refreshers[#refreshers + 1] = refresh
    b.MouseButton1Click:Connect(function()
        local idx = table.find(options, S[key]) or 0
        S[key] = options[(idx % #options) + 1]
        refreshAll() save()
    end)
end

local function addLabel(page, text, height)
    return mk("TextLabel", {
        Size = UDim2.new(1, -4, 0, height or 30), BackgroundColor3 = C.panel, Text = text, TextColor3 = C.dim,
        Font = Enum.Font.Gotham, TextSize = 10, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
    }, page)
end

local function addButton(page, label, fn)
    local b = mk("TextButton", { Size = UDim2.new(1, -4, 0, 26), BackgroundColor3 = C.item, Text = label, TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 11 }, page)
    round(b, 6)
    b.MouseButton1Click:Connect(fn)
    return b
end

local pMove = newPage("Move")
addToggle(pMove, "Faster Bhop", "bhop")
addToggle(pMove, "Auto Jump (always hop)", "auto")
addToggle(pMove, "Ignore Shift in Air", "noShift")
addStepper(pMove, "Max Speed", "maxSpd", 29, 80, 1, 0)
addStepper(pMove, "Accel Mult", "accel", 1, 4, 0.05, 2)
local lblBhop = addLabel(pMove, "", 24)

local pPeek = newPage("AI Peek")
addToggle(pPeek, "AI Peek (screen button)", "peek")
addStepper(pPeek, "Peek distance", "peekDist", 2, 20, 1, 0)
addStepper(pPeek, "Hold time (s)", "peekHold", 0.1, 1.5, 0.05, 2)
addStepper(pPeek, "Enemy range", "peekRange", 50, 800, 25, 0)
addToggle(pPeek, "Return to start after shot", "peekReturn")
addToggle(pPeek, "Turn off after one peek", "peekOnce")
addLabel(pPeek, "With AI Peek on, tap the PEEK button on screen. The character peeks sideways until an enemy is visible, holds for the shot, then returns.", 56)

local pAim = newPage("Aim")
addToggle(pAim, "Aim Assist (A bubble)", "aim")
addToggle(pAim, "Show FOV Ring", "aimFovShow")
addStepper(pAim, "FOV Radius", "aimFov", 30, 400, 10, 0)
addStepper(pAim, "Smoothing", "aimSmooth", 1, 20, 1, 0)
addChoice(pAim, "Target Part", "aimPart", PART_CHOICES)
addToggle(pAim, "Visible Only", "aimVis")
addToggle(pAim, "Enemies Only", "aimTeam")
addToggle(pAim, "Sticky Target", "aimSticky")
addStepper(pAim, "Prediction (s)", "aimPredict", 0, 0.3, 0.01, 2)
addStepper(pAim, "Max Distance", "aimDist", 50, 1000, 50, 0)

local pVis = newPage("ESP")
addToggle(pVis, "ESP", "esp")
addToggle(pVis, "Highlight", "espBox")
addToggle(pVis, "Name", "espName")
addToggle(pVis, "Health", "espHp")
addToggle(pVis, "Distance", "espDist")
addToggle(pVis, "Enemies Only", "espTeam")
addStepper(pVis, "Max Distance", "espMax", 100, 2000, 100, 0)

local pGame = newPage("Game")
local GM = { win = nil, cats = {}, order = {}, cur = nil, rows = {}, status = "searching for the game menu..." }
local lblGame = addLabel(pGame, "", 44)
local catBtn
local listFrame = mk("Frame", { Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, pGame)
mk("UIListLayout", { Padding = UDim.new(0, 4) }, listFrame)

GM.setValue = function(win, flag, el, value)
    local function read()
        local t = el.Type
        if t == "Toggle" then return el.State == true or (type(win.Flags) == "table" and win.Flags[flag] == true) end
        if t == "Slider" then return tonumber(el.Value) or (type(win.Flags) == "table" and tonumber(win.Flags[flag])) end
        return el.Selected or (type(win.Flags) == "table" and win.Flags[flag])
    end
    local function same(v)
        if type(value) == "number" then return type(v) == "number" and math.abs(v - value) < 1e-6 end
        return v == value
    end
    local before = read()
    local paths = {
        { "win:Set", function() win:Set(flag, value) end },
        { "win:Set silent", function() win:Set(flag, value, true) end },
        { "el:Set", function() el:Set(value) end },
        { "el:Set silent", function() el:Set(value, true) end },
        { "el.Set(value)", function() el.Set(value) end },
    }
    if el.Type == "Toggle" then
        paths[#paths + 1] = { "win:Toggle", function() if not same(read()) then win:Toggle(flag) end end }
        paths[#paths + 1] = { "el:Toggle", function() if not same(read()) then el:Toggle() end end }
    end
    local used, errs = nil, {}
    for _, p in ipairs(paths) do
        local ok, err = pcall(p[2])
        if not ok then errs[#errs + 1] = p[1] .. ": " .. tostring(err):sub(1, 40) end
        if same(read()) then used = p[1] break end
    end
    if not used then
        pcall(function() el.State = value end)
        pcall(function() el.Value = value end)
        pcall(function() el.Selected = value end)
        if type(win.Flags) == "table" then pcall(function() win.Flags[flag] = value end) end
    end
    GM.status = (used and ("ok via " .. used) or ("FAILED " .. (errs[1] or "no error"))) .. " | " .. tostring(flag) .. ": " .. tostring(before) .. " -> " .. tostring(read())
end

local function elementTab(el)
    local sec = el.Section
    local tab = sec and sec.Tab
    local name = tab and (tab.Name or tab.Title)
    return (type(name) == "string" and name ~= "") and name or "Other"
end

local function elementValue(el, win)
    local t = el.Type
    if t == "Toggle" then return el.State == true or win.Flags[el.Flag or ""] == true end
    if t == "Slider" then return el.Value or win.Flags[el.Flag or ""] or 0 end
    return el.Selected or ""
end

local function clearList()
    for _, ch in ipairs(listFrame:GetChildren()) do
        if not ch:IsA("UIListLayout") then ch:Destroy() end
    end
end

local function gameToggle(flag, el, win)
    local r = row(listFrame)
    rowLabel(r, tostring(el.Name or flag), 50)
    local hit = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, r)
    local pill = mk("Frame", { Size = UDim2.fromOffset(32, 16), Position = UDim2.new(1, -40, 0.5, -8), BackgroundColor3 = C.off }, r)
    round(pill, 8)
    local dot = mk("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = C.txt }, pill)
    round(dot, 6)
    local function paint()
        local on = elementValue(el, win) == true
        pill.BackgroundColor3 = on and C.acc or C.off
        dot.Position = on and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2)
    end
    paint()
    hit.MouseButton1Click:Connect(function()
        GM.setValue(win, flag, el, not (elementValue(el, win) == true))
        paint()
    end)
end

local function gameSlider(flag, el, win)
    local r = row(listFrame)
    rowLabel(r, tostring(el.Name or flag), 96)
    local minus = mk("TextButton", { Size = UDim2.fromOffset(22, 20), Position = UDim2.new(1, -90, 0.5, -10), BackgroundColor3 = C.off, Text = "-", TextColor3 = C.txt, Font = Enum.Font.GothamBold, TextSize = 14 }, r)
    local val = mk("TextLabel", { Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -66, 0.5, -10), BackgroundTransparency = 1, Text = "", TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 11 }, r)
    local plus = mk("TextButton", { Size = UDim2.fromOffset(22, 20), Position = UDim2.new(1, -28, 0.5, -10), BackgroundColor3 = C.off, Text = "+", TextColor3 = C.txt, Font = Enum.Font.GothamBold, TextSize = 14 }, r)
    round(minus, 5) round(plus, 5)
    local lo, hi = tonumber(el.Min) or 0, tonumber(el.Max) or 100
    local step = tonumber(el.Step)
    if not step or step <= 0 then step = math.max((hi - lo) / 50, 0.01) end
    local function paint()
        local v = tonumber(elementValue(el, win)) or 0
        val.Text = (math.abs(v) >= 100 or v % 1 == 0) and string.format("%d", math.floor(v + 0.5)) or string.format("%.2f", v)
    end
    paint()
    local function bump(d)
        local v = math.clamp((tonumber(elementValue(el, win)) or 0) + d * step, lo, hi)
        GM.setValue(win, flag, el, v)
        paint()
    end
    minus.MouseButton1Click:Connect(function() bump(-1) end)
    plus.MouseButton1Click:Connect(function() bump(1) end)
end

local function gameDropdown(flag, el, win)
    local items = el.Items or el.Options
    if type(items) ~= "table" or #items == 0 then return end
    local r = row(listFrame)
    rowLabel(r, tostring(el.Name or flag), 100)
    local b = mk("TextButton", { Size = UDim2.fromOffset(88, 20), Position = UDim2.new(1, -94, 0.5, -10), BackgroundColor3 = C.off, Text = "", TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 10 }, r)
    round(b, 5)
    local function paint() b.Text = tostring(elementValue(el, win)) end
    paint()
    b.MouseButton1Click:Connect(function()
        local cur = tostring(elementValue(el, win))
        local idx = 0
        for i, it in ipairs(items) do if tostring(it) == cur then idx = i break end end
        local nextItem = items[(idx % #items) + 1]
        GM.setValue(win, flag, el, nextItem)
        paint()
    end)
end

local function showCategory(name)
    GM.cur = name
    clearList()
    local win = GM.win
    if not win then return end
    if catBtn then catBtn.Text = name or "-" end
    local entries = {}
    for flag, el in pairs(win.Elements or {}) do
        if type(el) == "table" and elementTab(el) == name then entries[#entries + 1] = { flag = flag, el = el } end
    end
    table.sort(entries, function(a, b) return tostring(a.el.Name or a.flag) < tostring(b.el.Name or b.flag) end)
    for _, e in ipairs(entries) do
        local t = e.el.Type
        if t == "Toggle" then gameToggle(e.flag, e.el, win)
        elseif t == "Slider" then gameSlider(e.flag, e.el, win)
        elseif t == "Dropdown" or t == "Droplet" then gameDropdown(e.flag, e.el, win) end
    end
end

local function buildCategories()
    local win = GM.win
    GM.cats, GM.order = {}, {}
    for _, el in pairs(win.Elements or {}) do
        if type(el) == "table" and (el.Type == "Toggle" or el.Type == "Slider" or el.Type == "Dropdown" or el.Type == "Droplet") then
            local n = elementTab(el)
            if not GM.cats[n] then GM.cats[n] = true GM.order[#GM.order + 1] = n end
        end
    end
    table.sort(GM.order)
    GM.status = "game menu found: " .. #GM.order .. " tabs"
    showCategory(GM.order[1])
end

do
    local r = row(pGame)
    rowLabel(r, "Game tab", 100)
    catBtn = mk("TextButton", { Size = UDim2.fromOffset(88, 20), Position = UDim2.new(1, -94, 0.5, -10), BackgroundColor3 = C.off, Text = "-", TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 10 }, r)
    round(catBtn, 5)
    catBtn.MouseButton1Click:Connect(function()
        if #GM.order == 0 then return end
        local idx = table.find(GM.order, GM.cur) or 0
        showCategory(GM.order[(idx % #GM.order) + 1])
    end)
end
addButton(pGame, "Rescan game menu", function()
    GM.win = nil
    GM.status = "searching for the game menu..."
end)

local function findWindow()
    if type(getgc) ~= "function" then return nil, "getgc unavailable" end
    local ok, list = pcall(getgc, true)
    if not ok then return nil, "getgc failed" end
    for _, t in ipairs(list) do
        if type(t) == "table" then
            local okF, flags = pcall(rawget, t, "Flags")
            if okF and type(flags) == "table" then
                local elements = rawget(t, "Elements")
                if type(elements) == "table" and type(rawget(t, "Set")) == "function" and next(elements) ~= nil then
                    return t
                end
            end
        end
    end
    return nil, "game menu not found"
end

task.spawn(function()
    while gui.Parent do
        if not GM.win then
            local win, why = findWindow()
            if win then
                GM.win = win
                pcall(buildCategories)
            else
                GM.status = why or "searching..."
            end
        end
        task.wait(GM.win and 5 or 3)
    end
end)


local pRes = newPage("Resolver")
addToggle(pRes, "Custom Resolver (replaces built-in)", "rs")
addToggle(pRes, "Turn off built-in resolver", "rsOnly")
addToggle(pRes, "Learn from hit/miss", "rsLearn")
addToggle(pRes, "Save learning to file", "rsPersist")
addToggle(pRes, "Moving = offset 0", "rsMoveZero")
addToggle(pRes, "Hold on defensive flick", "rsDefHold")
addStepper(pRes, "Min confidence %", "rsMin", 0, 90, 5, 0)
addStepper(pRes, "Twist sigma", "rsSigma", 6, 45, 2, 0)
addStepper(pRes, "Miss penalty", "rsMissPen", 0.1, 0.9, 0.05, 2)
addStepper(pRes, "Hit boost", "rsHitBoost", 1, 3, 0.1, 1)
addStepper(pRes, "Tick every N frames", "rsTick", 1, 6, 1, 0)
local lblRes = addLabel(pRes, "", 40)
addButton(pRes, "Reset learning", function() if RZ.reset then RZ.reset() end end)

local pPrec = newPage("Precision")
addToggle(pPrec, "Precision mode", "prec")
addStepper(pPrec, "Min hitchance", "precHc", 0, 100, 5, 0)
addToggle(pPrec, "Block shots in air", "precAir")
addLabel(pPrec, "Precision: instant stop (fast stop on ground and in air), shoots only above min hitchance, waits for landing. Needs Rage overrides on.", 56)

local pCT = newPage("Clantag")
addToggle(pCT, "Clantag", "ct")
addChoice(pCT, "Text", "ctText", { "gpt win", "gptwin", "gpt.win", "GPT WIN", "femboy" })
addChoice(pCT, "Animation", "ctAnim", { "Static", "Type", "Scroll", "Blink" })
addStepper(pCT, "Speed (frames)", "ctSpeed", 2, 60, 2, 0)
local lblCT = addLabel(pCT, "", 40)

local pAX = newPage("AA Exploits")
addToggle(pAX, "Pitch flip (real/fake pitch)", "axPitchFlip")
addChoice(pAX, "Pitch A", "axPitchA", { "Down", "Up", "Zero" })
addChoice(pAX, "Pitch B", "axPitchB", { "Up", "Down", "Zero" })
addStepper(pAX, "Pitch flip speed", "axPitchSpeed", 1, 20, 1, 0)
addToggle(pAX, "Manual sway (L/R/Back)", "axManual")
addStepper(pAX, "Manual speed (frames)", "axManualSpeed", 4, 90, 2, 0)
addToggle(pAX, "Manual random order", "axManualRand")
addToggle(pAX, "Engine anti-bruteforce", "axAB")
addToggle(pAX, "Engine avoid overlap", "axOverlap")
addToggle(pAX, "Engine body jitter", "axBJit")
addToggle(pAX, "Engine random jitter", "axBRand")
addToggle(pAX, "Freestanding", "axFree")
addToggle(pAX, "Fake lag pulse", "axLagPulse")
addStepper(pAX, "Lag low", "axLagLo", 1, 14, 1, 0)
addStepper(pAX, "Lag high", "axLagHi", 1, 14, 1, 0)
addStepper(pAX, "Lag pulse frames", "axLagSpeed", 2, 60, 2, 0)
addToggle(pAX, "Air AA (pitch + yaw in air)", "axAir")
addChoice(pAX, "Air pitch", "axAirPitch", { "Up", "Down", "Zero" })
addStepper(pAX, "Air yaw add", "axAirYaw", -180, 180, 15, 0)

local pE = newPage("Exploits")
addToggle(pE, "Silent aim override", "xSilent")
addToggle(pE, "Unchoke fake lag on shot", "xUnchoke")
addToggle(pE, "Shot flick (AA flips on fire)", "xFlick")
addStepper(pE, "Flick yaw amount", "xFlickAmt", 0, 180, 10, 0)
addStepper(pE, "Flick frames", "xFlickFrames", 1, 12, 1, 0)
addToggle(pE, "Brute scan on locked target", "xBrute")
addStepper(pE, "Brute speed (frames)", "xBruteSpeed", 1, 10, 1, 0)
addChoice(pE, "Force enemy pitch", "xPitch", { "Off", "Zero", "Down", "Up" })
addStepper(pE, "Head min dmg (0=off)", "xHeadDmg", 0, 150, 5, 0)
addStepper(pE, "Body min dmg (0=off)", "xBodyDmg", 0, 150, 5, 0)
addStepper(pE, "Legs min dmg (0=off)", "xLegDmg", 0, 150, 5, 0)

local pX = newPage("Rage+")
addToggle(pX, "Force body aim", "xBaim")
addToggle(pX, "Force safe point", "xSafe")
addStepper(pX, "Multipoint scale (0=off)", "xMulti", 0, 100, 5, 0)
addToggle(pX, "Autowall override", "xAwall")
addStepper(pX, "Resolver miss limit", "xMiss", 1, 8, 1, 0)
addStepper(pX, "Baim after misses", "xBaimMiss", 0, 8, 1, 0)
addToggle(pX, "Apply on change only", "xAuto")
local lblX = addLabel(pX, "", 28)

local pRage = newPage("Rage")
addToggle(pRage, "Rage overrides", "rage")
addStepper(pRage, "Hitchance", "rageHc", 0, 100, 5, 0)
addStepper(pRage, "Min damage", "rageMd", 0, 150, 5, 0)
addToggle(pRage, "Lower hitchance in air", "rageAirOn")
addStepper(pRage, "Air hitchance", "rageHcAir", 0, 100, 5, 0)
addToggle(pRage, "Hitbox: Head", "rageHead")
addToggle(pRage, "Hitbox: Body", "rageBody")
addToggle(pRage, "Hitbox: Legs", "rageLegs")
addToggle(pRage, "Force safe point", "rageSafe")
addToggle(pRage, "Lethal-aware min damage", "lethal")
addToggle(pRage, "Auto body after misses", "autoBox")
addStepper(pRage, "Auto body misses", "autoBoxMiss", 1, 6, 1, 0)
addStepper(pRage, "Baim after misses", "rageBaimMiss", 0, 6, 1, 0)
local lblRage = addLabel(pRage, "", 30)


RZ.status = "bb: loading..."
RZ.reset = function() end
task.spawn(function()
    local ok, err = pcall(function()
        if type(require) ~= "function" then RZ.status = "require() unavailable" return end
        local se = RS:WaitForChild("SharedEngine", 10)
        local bbm = se and se:WaitForChild("bb", 10)
        if not bbm then RZ.status = "bb module not found" return end
        local Bb = require(bbm)
        if type(Bb) ~= "table" or type(Bb.SetPlist) ~= "function" then RZ.status = "bb API missing" return end
        local OFFS = { -86, -72, -58, -43, -29, -14, 0, 14, 29, 43, 58, 72, 86 }
        local N = #OFFS
        local ZERO = 7
        local W, applied, misses, active = {}, {}, {}, {}
        local function stateOf(plr, rs)
            local ch = plr and plr.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum then
                if hum.FloorMaterial == Enum.Material.Air then return 3 end
                if hum.HipHeight and ch:FindFirstChild("Head") and hum:GetState() == Enum.HumanoidStateType.Running and hum.MoveDirection.Magnitude > 0.1 then return 2 end
            end
            local hd, rt = ch and ch:FindFirstChild("Head"), ch and ch:FindFirstChild("HumanoidRootPart")
            if hd and rt and (hd.Position.Y - rt.Position.Y) < 1.2 then return 4 end
            local pr = ch and ch:FindFirstChild("HumanoidRootPart")
            if pr and pr.AssemblyLinearVelocity.Magnitude > 4 then return 2 end
            if rs and rs.isMoving then return 2 end
            return 1
        end
        local function bucket(slot, st)
            local w = W[slot]
            if not w then w = {} W[slot] = w end
            local b = w[st]
            if not b then
                b = {}
                for i = 1, N do b[i] = 1 / N end
                w[st] = b
            end
            return b
        end
        local function normalize(b)
            local s = 0
            for i = 1, N do if b[i] < 0.002 then b[i] = 0.002 end s = s + b[i] end
            for i = 1, N do b[i] = b[i] / s end
        end
        local function toDeg(v)
            if type(v) ~= "number" or v ~= v then return nil end
            if math.abs(v) <= 6.5 then return math.deg(v) end
            return v
        end
        local function wrap(a)
            a = (a + 180) % 360 - 180
            return a
        end
        local function pick(slot, plr)
            local rs = Bb.GetResolverState and Bb.GetResolverState(slot)
            local st = stateOf(plr, rs)
            local b = bucket(slot, st)
            local score = table.create(N, 0)
            local twist = rs and toDeg(rs.lastTwist)
            local sig = math.max(S.rsSigma, 4)
            local best, bestV, second, secondV = 1, -1, nil, -1
            for i = 1, N do
                local v = b[i]
                if twist and math.abs(twist) >= 7 and st ~= 2 then
                    local d = wrap(OFFS[i] - (-twist))
                    v = v * (0.15 + math.exp(-(d * d) / (2 * sig * sig)))
                end
                if not (twist and math.abs(twist) >= 7) and st ~= 2 then
                    local ao = math.abs(OFFS[i])
                    v = v * ((i == ZERO) and 3 or (ao <= 29 and 1.5 or 0.6))
                end
                if st == 2 and S.rsMoveZero then
                    v = v * ((i == ZERO) and 4 or 0.4)
                end
                score[i] = v
            end
            local total = 0
            for i = 1, N do total = total + score[i] end
            local pen = misses[slot] or 0
            for i = 1, N do
                local v = score[i]
                if v > bestV then second, secondV = best, bestV best, bestV = i, v
                elseif v > secondV then second, secondV = i, v end
            end
            local chosen = best
            if pen >= 1 and second then chosen = (pen % 2 == 1) and second or best end
            local conf = total > 0 and (score[chosen] / total * 100) or 0
            return chosen, conf, st, rs
        end
        local function apply(slot, plr)
            local idx, conf, st, rs = pick(slot, plr)
            if S.xBrute and RZ.tslot == slot then return end
            if S.rsDefHold and rs and (rs.defensiveActive or rs.lbyFlickActive) then
                return
            end
            if conf >= S.rsMin or S.rsOnly then
                Bb.SetPlist(slot, "Override yaw offset", OFFS[idx])
                applied[slot] = { st = st, i = idx }
                active[slot] = true
                RZ.last = string.format("slot %d  off %d  conf %d%%  st %d", slot, OFFS[idx], conf, st)
            else
                if active[slot] then Bb.SetPlist(slot, "Override yaw offset", nil) active[slot] = nil end
                applied[slot] = nil
            end
        end
        local builtinOff = false
        local function setBuiltin()
            local want = not (S.rs and S.rsOnly)
            if builtinOff == want then
                builtinOff = not want
                pcall(Bb.SetResolverEnabled, want)
            end
        end
        undo[#undo + 1] = function() pcall(Bb.SetResolverEnabled, true) end
        local frame = 0
        bind(RunService.Heartbeat, function()
            setBuiltin()
            if not S.rs then
                for slot in pairs(active) do Bb.SetPlist(slot, "Override yaw offset", nil) active[slot] = nil end
                return
            end
            frame = frame + 1
            if frame % math.max(1, S.rsTick) ~= 0 then return end
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LP and plr.Team ~= LP.Team or (plr ~= LP and plr.Team == nil) then
                    local slot = Bb.ResolveSlotId(plr)
                    if slot ~= nil then pcall(apply, slot, plr) end
                end
            end
        end)
        local function learn(ev, hit)
            if not S.rsLearn or type(ev) ~= "table" then return end
            local slot = ev.target
            local a = slot and applied[slot]
            if not a then return end
            local b = bucket(slot, a.st)
            if hit then
                b[a.i] = b[a.i] * S.rsHitBoost
                for k = -2, 2 do
                    local j = a.i + k
                    if k ~= 0 and j >= 1 and j <= N then b[j] = b[j] * (1 + (S.rsHitBoost - 1) * (k % 2 == 0 and 0.15 or 0.45)) end
                end
                if RZ.slotMiss then RZ.slotMiss[slot] = 0 end
                misses[slot] = 0
                RZ.hits = RZ.hits + 1
            else
                local reason = tostring(ev.reason or ""):lower()
                if reason:find("resolver") or reason:find("resolv") or reason == "" or reason:find("unknown") then
                    b[a.i] = b[a.i] * S.rsMissPen
                    for k = -1, 1, 2 do
                        local j = a.i + k
                        if j >= 1 and j <= N then b[j] = b[j] * (1 - (1 - S.rsMissPen) * 0.25) end
                    end
                    misses[slot] = (misses[slot] or 0) + 1
                    RZ.slotMiss = RZ.slotMiss or {}
                    RZ.slotMiss[slot] = (RZ.slotMiss[slot] or 0) + 1
                    RZ.miss = RZ.miss + 1
                end
            end
            normalize(b)
        end
        RZ.hits, RZ.miss = RZ.hits or 0, RZ.miss or 0
        if type(Bb.RegisterEventListener) == "function" then
            local u1 = Bb.RegisterEventListener("aim_hit", function(ev) learn(ev, true) end)
            local u2 = Bb.RegisterEventListener("aim_miss", function(ev) learn(ev, false) end)
            undo[#undo + 1] = function() if type(u1) == "function" then u1() end if type(u2) == "function" then u2() end end
        end
        local PFILE = "gptwin_rs_w.json"
        if S.rsPersist and type(isfile) == "function" and type(readfile) == "function" then
            pcall(function()
                if isfile(PFILE) then
                    local d = HttpService:JSONDecode(readfile(PFILE))
                    local byName = d and d.n or {}
                    for _, plr in ipairs(Players:GetPlayers()) do
                        local blob = byName[plr.Name]
                        local slot = blob and Bb.ResolveSlotId(plr)
                        if slot ~= nil then
                            for st, arr in pairs(blob) do
                                if type(arr) == "table" and #arr == N then W[slot] = W[slot] or {} W[slot][tonumber(st)] = arr end
                            end
                        end
                    end
                end
            end)
        end
        local function persist()
            if not S.rsPersist or type(writefile) ~= "function" then return end
            local out = { n = {} }
            for _, plr in ipairs(Players:GetPlayers()) do
                local slot = Bb.ResolveSlotId(plr)
                local w = slot ~= nil and W[slot]
                if w then
                    local blob = {}
                    for st, arr in pairs(w) do blob[tostring(st)] = arr end
                    out.n[plr.Name] = blob
                end
            end
            pcall(writefile, PFILE, HttpService:JSONEncode(out))
        end
        task.spawn(function()
            while gui and gui.Parent do task.wait(20) persist() end
        end)
        undo[#undo + 1] = persist
        RZ.reset = function()
            table.clear(W) table.clear(applied) table.clear(misses)
            RZ.hits, RZ.miss = 0, 0
        end
        undo[#undo + 1] = function()
            for slot in pairs(active) do pcall(Bb.SetPlist, slot, "Override yaw offset", nil) end
        end

        local lastRage = ""
        local rf = 0
        bind(RunService.Heartbeat, function()
            rf = rf + 1
            if rf % 6 ~= 0 then return end
            if not S.rage then
                if lastRage ~= "off" then
                    pcall(Bb.OverrideHitchance, nil) pcall(Bb.OverrideMinDmg, nil) pcall(Bb.OverrideHitboxes, nil)
                    if Bb.OverrideForceSafePoint then pcall(Bb.OverrideForceSafePoint, nil) end
                    lastRage = "off"
                end
                return
            end
            local hc = S.rageHc
            local ch = LP.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if S.rageAirOn and hum and hum.FloorMaterial == Enum.Material.Air then hc = S.rageHcAir end
            if S.prec then hc = math.max(hc, S.precHc) end
            if S.prec and S.precAir and hum and hum.FloorMaterial == Enum.Material.Air then hc = 100 end
            pcall(Bb.OverrideHitchance, hc)
            local md = S.rageMd
            if S.lethal then
                local ct = Bb.GetCurrentTarget and Bb.GetCurrentTarget() or Bb.CurrentTarget
                local tp = ct and ct.player
                local th = tp and tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
                if th and th.Health > 0 and th.Health < md then md = math.max(1, math.floor(th.Health)) end
            end
            pcall(Bb.OverrideMinDmg, md)
            local boxes = {}
            if S.rageHead then boxes[#boxes + 1] = "Head" end
            if S.rageBody then boxes[#boxes + 1] = "UpperTorso" boxes[#boxes + 1] = "LowerTorso" end
            if S.rageLegs then
                boxes[#boxes + 1] = "LeftLeg" boxes[#boxes + 1] = "RightLeg"
            end
            if S.autoBox and RZ.slotMiss then
                local ct = Bb.GetCurrentTarget and Bb.GetCurrentTarget() or Bb.CurrentTarget
                local sl = ct and ct.slot
                if sl ~= nil and (RZ.slotMiss[sl] or 0) >= S.autoBoxMiss then
                    boxes = { "UpperTorso", "LowerTorso" }
                end
            end
            if #boxes > 0 then pcall(Bb.OverrideHitboxes, boxes) end
            if Bb.OverrideForceSafePoint then pcall(Bb.OverrideForceSafePoint, S.rageSafe and true or nil) end
            if Bb.SetResolverBaimAfterMisses and S.rageBaimMiss > 0 then pcall(Bb.SetResolverBaimAfterMisses, S.rageBaimMiss) end
            lastRage = "on"
        end)
        undo[#undo + 1] = function()
            pcall(Bb.OverrideHitchance, nil) pcall(Bb.OverrideMinDmg, nil) pcall(Bb.OverrideHitboxes, nil)
            if Bb.OverrideForceSafePoint then pcall(Bb.OverrideForceSafePoint, nil) end
        end
        do
            local xf, xs = 0, ""
            bind(RunService.Heartbeat, function()
                xf = xf + 1
                if xf % 10 ~= 0 then return end
                local sig = table.concat({ tostring(S.xBaim), tostring(S.xSafe), S.xMulti, tostring(S.xAwall), S.xMode, S.xMiss, S.xBaimMiss, tostring(S.rage) }, "|")
                if S.xAuto and sig == xs then return end
                xs = sig
                pcall(Bb.OverrideForceBAim, S.xBaim and true or nil)
                if not S.rageSafe then pcall(Bb.OverrideForceSafePoint, S.xSafe and true or nil) end
                pcall(Bb.OverrideMultipointScale, S.xMulti > 0 and S.xMulti or nil)
                pcall(Bb.OverrideAutowall, S.xAwall and true or nil)
                pcall(Bb.SetResolverMissLimit, S.xMiss)
                if S.xBaimMiss > 0 and Bb.SetResolverBaimAfterMisses then pcall(Bb.SetResolverBaimAfterMisses, S.xBaimMiss) end
                RZ.xStatus = "applied: " .. sig
            end)
            undo[#undo + 1] = function()
                pcall(Bb.OverrideForceBAim, nil) pcall(Bb.OverrideMultipointScale, nil)
                pcall(Bb.OverrideAutowall, nil) pcall(Bb.SetResolverMode, "Adaptive")
            end
        end
        if type(Bb.RegisterEventListener) == "function" then
            local u3 = Bb.RegisterEventListener("aim_fire", function()
                RZ.fired = os.clock()
                if S.xFlick then RZ.shotFlick = S.xFlickFrames end
                if S.xUnchoke and RZ.Ep and type(RZ.Ep.UnchokeFakeLag) == "function" then pcall(RZ.Ep.UnchokeFakeLag) end
            end)
            undo[#undo + 1] = function() if type(u3) == "function" then u3() end end
        end
        do
            local bf, pitched = 0, {}
            local PV = { Zero = 0, Down = 89, Up = -89 }
            bind(RunService.Heartbeat, function()
                bf = bf + 1
                local ct = Bb.GetCurrentTarget and Bb.GetCurrentTarget() or Bb.CurrentTarget
                local sl = ct and ct.slot
                RZ.tslot = (S.xBrute and sl ~= nil) and sl or nil
                if RZ.tslot ~= nil then
                    local idx = (bf // math.max(1, S.xBruteSpeed)) % N + 1
                    pcall(Bb.SetPlist, RZ.tslot, "Override yaw offset", OFFS[idx])
                end
                if bf % 6 == 0 then
                    pcall(Bb.OverrideSilentAim, S.xSilent and true or nil)
                    local pv = PV[S.xPitch]
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr ~= LP then
                            local slot = Bb.ResolveSlotId(plr)
                            if slot ~= nil then
                                if pv ~= nil then pcall(Bb.SetPlist, slot, "Force pitch", pv) pitched[slot] = true
                                elseif pitched[slot] then pcall(Bb.SetPlist, slot, "Force pitch", nil) pitched[slot] = nil end
                            end
                        end
                    end
                    pcall(Bb.OverrideHitboxMinDmg, "Head", S.xHeadDmg > 0 and S.xHeadDmg or nil)
                    pcall(Bb.OverrideHitboxMinDmg, "UpperTorso", S.xBodyDmg > 0 and S.xBodyDmg or nil)
                    pcall(Bb.OverrideHitboxMinDmg, "LowerTorso", S.xBodyDmg > 0 and S.xBodyDmg or nil)
                    for _, n in ipairs({ "LeftLeg", "RightLeg" }) do
                        pcall(Bb.OverrideHitboxMinDmg, n, S.xLegDmg > 0 and S.xLegDmg or nil)
                    end
                end
            end)
            undo[#undo + 1] = function()
                pcall(Bb.OverrideSilentAim, nil)
                for slot in pairs(pitched) do pcall(Bb.SetPlist, slot, "Force pitch", nil) end
                for _, n in ipairs({ "Head", "UpperTorso", "LowerTorso", "LeftLeg", "RightLeg" }) do pcall(Bb.OverrideHitboxMinDmg, n, nil) end
            end
        end
        RZ.status = "bb: ready"
    end)
    if not ok then RZ.status = "bb error: " .. tostring(err):sub(1, 80) end
end)


local pAA = newPage("AA")
addToggle(pAA, "Anti-Aim", "aa")
addChoice(pAA, "Preset", "aaPreset", { "Manual", "Sway", "Brute Break", "LBY Break", "Chaos", "Static Safe", "Ultra Jitter", "Spin Sync", "Dual Phase", "Edge Flip", "Auto" })
addStepper(pAA, "Preset speed", "aaPresetSpeed", 1, 30, 1, 0)
addStepper(pAA, "Preset min limit", "aaMinLimit", 0, 84, 2, 0)
addStepper(pAA, "Yaw offset", "aaYaw", -180, 180, 15, 0)
addToggle(pAA, "At targets", "aaAt")
addChoice(pAA, "Yaw modifier", "aaMod", { "Disabled", "Center", "Offset", "Random", "Spin" })
addStepper(pAA, "Modifier offset", "aaModOff", 0, 180, 5, 0)
addChoice(pAA, "Pitch", "aaPitch", { "Disabled", "Down", "Up", "Zero" })
addStepper(pAA, "Desync left", "aaL", 0, 84, 2, 0)
addStepper(pAA, "Desync right", "aaR", 0, 84, 2, 0)
addChoice(pAA, "Inverter", "aaInv", { "Static", "Jitter", "Random", "Hold" })
addStepper(pAA, "Inverter speed (frames)", "aaSpeed", 1, 30, 1, 0)
addToggle(pAA, "Yaw flick", "aaFlick")
addStepper(pAA, "Flick every N ticks", "aaFlickEvery", 4, 40, 1, 0)
addStepper(pAA, "Flick amount", "aaFlickAmt", 30, 180, 10, 0)
addToggle(pAA, "Fake lag", "aaFl")
addStepper(pAA, "Lag limit", "aaFlLim", 1, 14, 1, 0)
addStepper(pAA, "Lag variability", "aaFlVar", 0, 100, 5, 0)
local lblAA = addLabel(pAA, "", 30)

RZ.aaStatus = "ep: loading..."
task.spawn(function()
    local ok, err = pcall(function()
        local se = RS:WaitForChild("SharedEngine", 10)
        local epm = se and se:WaitForChild("ep", 10)
        if not epm then RZ.aaStatus = "ep module not found" return end
        local Ep = require(epm)
        if type(Ep) ~= "table" or type(Ep.SetYawOffset) ~= "function" then RZ.aaStatus = "ep API missing" return end
        local function call(name, ...)
            local f = Ep[name]
            if type(f) == "function" then pcall(f, ...) end
        end
        local function off()
            call("SetYawEnabled", false) call("SetYawModifier", "Disabled") call("SetPitch", "Disabled")
            call("SetBodyYawEnabled", false) call("SetFakeLagEnabled", false) call("SetYawOffset", 0)
        end
        local f, inv, tick, rng = 0, false, 0, Random.new()
        local wasOn = false
        bind(RunService.Heartbeat, function()
            if not S.aa then
                if wasOn then off() wasOn = false end
                return
            end
            wasOn = true
            f = f + 1
            tick = tick + 1
            local yaw = S.aaYaw
            if S.aaFlick and tick % math.max(2, S.aaFlickEvery) == 0 then yaw = yaw + S.aaFlickAmt end
            call("SetYawEnabled", true)
            call("SetYawOffset", yaw)
            call("SetAtTargets", S.aaAt)
            call("SetYawModifier", S.aaMod)
            call("SetYawModifierOffset", S.aaModOff)
            call("SetPitch", S.aaPitch)
            call("SetBodyYawEnabled", true)
            call("SetBodyYawLimits", math.clamp(S.aaL, 0, 84), math.clamp(S.aaR, 0, 84))
            if S.aaInv == "Static" then
                inv = false
            elseif S.aaInv == "Jitter" then
                if f % math.max(1, S.aaSpeed) == 0 then inv = not inv end
            elseif S.aaInv == "Random" then
                if f % math.max(1, S.aaSpeed) == 0 then inv = rng:NextInteger(0, 1) == 1 end
            else
                if f % math.max(1, S.aaSpeed * 8) == 0 then inv = not inv end
            end
            do
                local p = S.aaPreset
                if p == "Auto" then
                    local A = RZ.auto
                    if not A then
                        A = { names = { "Sway", "Brute Break", "LBY Break", "Chaos", "Static Safe", "Ultra Jitter", "Spin Sync", "Dual Phase", "Edge Flip" }, hit = {}, n = {}, cur = 1, t = 0 }
                        for i = 1, #A.names do A.hit[i] = 0 A.n[i] = 1 end
                        RZ.auto = A
                    end
                    A.t = A.t + 1
                    if A.t % 120 == 0 then
                        local bi, bv = 1, math.huge
                        for i = 1, #A.names do
                            local v = A.hit[i] / A.n[i] + rng:NextNumber() * 0.15
                            if v < bv then bi, bv = i, v end
                        end
                        A.cur = bi
                    end
                    A.n[A.cur] = A.n[A.cur] + 1 / 120
                    p = A.names[A.cur]
                    RZ.autoName = p
                end
                local sp = math.max(1, S.aaPresetSpeed)
                local lo, hi = S.aaMinLimit, 84
                if p == "Sway" then
                    local t = math.sin(f / (sp * 2))
                    local lim = lo + (hi - lo) * (t * 0.5 + 0.5)
                    call("SetBodyYawLimits", lim, lim)
                    inv = t > 0
                elseif p == "Brute Break" then
                    if f % sp == 0 then
                        local step = rng:NextInteger(0, 4)
                        RZ.bb = ((RZ.bb or 0) + 1 + step) % 5
                        inv = RZ.bb % 2 == 0
                        local lim = ({ 84, 58, 29, 72, 43 })[RZ.bb + 1]
                        RZ.bbLim = math.max(lim, lo)
                    end
                    local l = RZ.bbLim or 84
                    call("SetBodyYawLimits", l, l)
                    call("SetYawOffset", yaw + (RZ.bb or 0) * 7 - 14)
                elseif p == "LBY Break" then
                    local ph = (f // sp) % 9
                    if ph == 0 then
                        call("SetBodyYawLimits", 84, 84) inv = true
                        call("SetYawOffset", yaw + 110)
                    elseif ph < 5 then
                        call("SetBodyYawLimits", lo, lo) inv = false
                    else
                        call("SetBodyYawLimits", hi, hi) inv = (ph % 2 == 0)
                    end
                elseif p == "Chaos" then
                    if f % sp == 0 then
                        RZ.cL = rng:NextInteger(lo, hi)
                        RZ.cR = rng:NextInteger(lo, hi)
                        RZ.cI = rng:NextInteger(0, 1) == 1
                        RZ.cY = rng:NextInteger(-35, 35)
                    end
                    call("SetBodyYawLimits", RZ.cL or 84, RZ.cR or 84)
                    call("SetYawOffset", yaw + (RZ.cY or 0))
                    inv = RZ.cI or false
                elseif p == "Ultra Jitter" then
                    local flip = f % 2 == 0
                    call("SetBodyYawLimits", flip and 84 or lo, flip and lo or 84)
                    call("SetYawOffset", yaw + (flip and 8 or -8))
                    inv = flip
                elseif p == "Spin Sync" then
                    local a = (f * sp * 3) % 360
                    call("SetYawOffset", a - 180)
                    local lim = 40 + 44 * (0.5 + 0.5 * math.sin(f / sp))
                    call("SetBodyYawLimits", lim, lim)
                    inv = math.sin(f / (sp * 1.5)) > 0
                elseif p == "Dual Phase" then
                    local ch = LP.Character
                    local rt = ch and ch:FindFirstChild("HumanoidRootPart")
                    local spd = rt and rt.AssemblyLinearVelocity.Magnitude or 0
                    if spd > 3 then
                        call("SetBodyYawLimits", math.max(lo, 30), math.max(lo, 30))
                        inv = f % (sp * 2) < sp
                    else
                        call("SetBodyYawLimits", 84, 84)
                        inv = (f // (sp * 6)) % 2 == 0
                        if f % (sp * 18) == 0 then call("SetYawOffset", yaw + 120) end
                    end
                elseif p == "Edge Flip" then
                    local ph = f % (sp * 4)
                    if ph < sp then call("SetBodyYawLimits", 84, 0) inv = true
                    elseif ph < sp * 2 then call("SetBodyYawLimits", 0, 84) inv = false
                    elseif ph < sp * 3 then call("SetBodyYawLimits", 58, 58) inv = true
                    else call("SetBodyYawLimits", 84, 84) inv = false end
                elseif p == "Static Safe" then
                    call("SetBodyYawLimits", 58, 58)
                    inv = (f // (sp * 10)) % 2 == 0
                end
            end
            if (RZ.shotFlick or 0) > 0 then
                RZ.shotFlick = RZ.shotFlick - 1
                inv = not inv
                call("SetYawOffset", yaw + S.xFlickAmt)
            end
            call("SetBodyYawInverter", inv)
            if not S.axLagPulse then call("SetFakeLagEnabled", S.aaFl) end
            if S.aaFl and not S.axLagPulse then
                call("SetFakeLagLimit", S.aaFlLim)
                call("SetFakeLagVariability", S.aaFlVar)
            end
        end)
        do
            local last
            local function watch(ch)
                local hum = ch:WaitForChild("Humanoid", 10)
                if not hum then return end
                last = hum.Health
                bind(hum.HealthChanged, function(h)
                    if last and h < last and RZ.auto then
                        RZ.auto.hit[RZ.auto.cur] = RZ.auto.hit[RZ.auto.cur] + (last - h) / 100
                    end
                    last = h
                end)
            end
            if LP.Character then task.spawn(watch, LP.Character) end
            bind(LP.CharacterAdded, function(ch) task.spawn(watch, ch) end)
        end
        RZ.Ep = Ep
        do
            local xf, rng2, mi = 0, Random.new(), 0
            local MAN = { "Left", "Right", "Back" }
            local touched = {}
            local function air()
                local ch = LP.Character
                local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                return hum and hum.FloorMaterial == Enum.Material.Air
            end
            bind(RunService.Heartbeat, function()
                xf = xf + 1
                if not S.aa then
                    if touched.any then
                        call("OverridePitch", nil) call("OverrideFakePitch", nil) call("SetManualsEnabled", false)
                        call("SetFreestanding", false) touched = {}
                    end
                    return
                end
                if S.axPitchFlip or (S.axAir and air()) then
                    local a, b = S.axPitchA, S.axPitchB
                    if S.axAir and air() then a, b = S.axAirPitch, S.axAirPitch end
                    local flip = (xf // math.max(1, S.axPitchSpeed)) % 2 == 0
                    call("OverridePitch", flip and a or b, flip and b or a)
                    touched.any, touched.pitch = true, true
                elseif touched.pitch then
                    call("OverridePitch", nil) call("OverrideFakePitch", nil) touched.pitch = nil
                end
                if S.axManual then
                    call("SetManualsEnabled", true)
                    if xf % math.max(2, S.axManualSpeed) == 0 then
                        mi = S.axManualRand and rng2:NextInteger(1, 3) or (mi % 3 + 1)
                        call("SetActiveManual", MAN[mi])
                    end
                    touched.any, touched.man = true, true
                elseif touched.man then
                    call("SetManualsEnabled", false) call("SetActiveManual", nil) touched.man = nil
                end
                call("SetBodyYawOptions", { Jitter = S.axBJit, RandomizeJitter = S.axBRand, AntiBruteforce = S.axAB, AvoidOverlap = S.axOverlap })
                call("SetFreestanding", S.axFree)
                if S.axLagPulse then
                    local hi = (xf // math.max(2, S.axLagSpeed)) % 2 == 0
                    call("SetFakeLagEnabled", true)
                    call("SetFakeLagLimit", hi and S.axLagHi or S.axLagLo)
                    touched.any = true
                end
            end)
        end
        undo[#undo + 1] = off
        RZ.aaStatus = "ep: ready"
    end)
    if not ok then RZ.aaStatus = "ep error: " .. tostring(err):sub(1, 80) end
end)

do
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local function nearestEnemy(hrp)
        local best, bd
        for _, plr in ipairs(Players:GetPlayers()) do
            if isEnemy(plr) then
                local c, hum, eh = charParts(plr)
                if c then
                    local d = (eh.Position - hrp.Position).Magnitude
                    if d <= S.peekRange and (not bd or d < bd) then best, bd = c, d end
                end
            end
        end
        return best
    end
    local function visible(from, c)
        local head = c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")
        if not head then return false end
        rp.FilterDescendantsInstances = { LP.Character, c }
        local dir = head.Position - from
        local hit = Workspace:Raycast(from, dir, rp)
        return hit == nil
    end
    local lastFired = 0
    bind(RunService.RenderStepped, function(dt)
        if not (S.peek and PK.on) then return end
        local ch = LP.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        local head = ch and ch:FindFirstChild("Head")
        if not (hum and hrp and head) or hum.Health <= 0 then return end
        if (RZ.fired or 0) > lastFired then
            lastFired = RZ.fired
            if PK.phase == "out" or PK.phase == "hold" then PK.phase = "back" end
        end
        local target = nearestEnemy(hrp)
        if PK.phase == "idle" then
            if not target then hum:Move(Vector3.zero, false) return end
            PK.origin = hrp.Position
            PK.phase, PK.t, PK.tried = "out", 0, 0
            if visible(head.Position, target) then PK.phase = "hold" end
        end
        if PK.phase == "out" then
            if not target then PK.phase = "back" return end
            PK.t = PK.t + dt
            local toE = target:FindFirstChild("HumanoidRootPart").Position - hrp.Position
            local flat = Vector3.new(toE.X, 0, toE.Z)
            if flat.Magnitude < 0.1 then return end
            local side = Vector3.new(-flat.Z, 0, flat.X).Unit * PK.side
            hum:Move(side, false)
            if visible(head.Position, target) then
                PK.phase, PK.t = "hold", 0
                hum:Move(Vector3.zero, false)
            elseif (hrp.Position - PK.origin).Magnitude >= S.peekDist or PK.t > 1.2 then
                PK.side = -PK.side
                PK.tried = PK.tried + 1
                PK.phase = "back"
            end
        elseif PK.phase == "hold" then
            hum:Move(Vector3.zero, false)
            PK.t = PK.t + dt
            if not target or PK.t >= S.peekHold then PK.phase = S.peekReturn and "back" or "idle" end
        elseif PK.phase == "back" then
            local o = PK.origin or hrp.Position
            local d = Vector3.new(o.X - hrp.Position.X, 0, o.Z - hrp.Position.Z)
            if d.Magnitude < 1.2 or not S.peekReturn then
                hum:Move(Vector3.zero, false)
                PK.phase = "idle"
                if S.peekOnce then setPeek(false) end
            else
                hum:Move(d.Unit, false)
            end
        end
    end)
end

RZ.ctStatus = "clantag: loading..."
task.spawn(function()
    local ok, err = pcall(function()
        local se = RS:WaitForChild("SharedEngine", 10)
        local p = se and se:WaitForChild("p", 10)
        local ce = p and p:WaitForChild("ce", 10)
        local fw = ce and ce:WaitForChild("fw", 10)
        if not fw then RZ.ctStatus = "clantag: fw module not found" return end
        local eng = require(fw).ClantagEngine
        if type(eng) ~= "table" or type(eng.Set) ~= "function" then RZ.ctStatus = "clantag: engine unavailable" return end
        local f, last, on = 0, nil, false
        local function frameText()
            local t = S.ctText
            local sp = math.max(1, S.ctSpeed)
            local step = f // sp
            if S.ctAnim == "Type" then
                local n = step % (#t * 2 + 2)
                if n > #t then n = #t * 2 - n + 1 end
                return t:sub(1, math.max(n, 1))
            elseif S.ctAnim == "Scroll" then
                local pad = t .. " "
                local k = step % #pad
                return (pad:sub(k + 1) .. pad:sub(1, k))
            elseif S.ctAnim == "Blink" then
                return (step % 2 == 0) and t or " "
            end
            return t
        end
        bind(RunService.Heartbeat, function()
            f = f + 1
            if not S.ct then
                if on then pcall(eng.Reset) on = false last = nil end
                return
            end
            local txt = frameText()
            if txt ~= last and f % math.max(1, math.min(S.ctSpeed, 10)) == 0 or last == nil then
                local okS = pcall(eng.Set, txt)
                last = txt
                on = true
                local cur = type(eng.Get) == "function" and select(2, pcall(eng.Get)) or nil
                RZ.ctStatus = okS and ("clantag set: [" .. txt .. "]  engine: [" .. tostring(cur) .. "]") or "clantag: Set failed"
            end
        end)
        undo[#undo + 1] = function() pcall(eng.Reset) end
        RZ.ctStatus = "clantag: engine found"
    end)
    if not ok then RZ.ctStatus = "clantag error: " .. tostring(err):sub(1, 80) end
end)

local pTools = newPage("Tools")
local lblCaps = addLabel(pTools, "", 44)
local dumpLbl
addButton(pTools, "Dump modules -> clipboard", function()
    local text = dumpModules()
    if type(setclipboard) == "function" then
        pcall(setclipboard, text)
        dumpLbl.Text = "Copied " .. #text .. " chars."
    else
        for i = 1, #text, 800 do print(text:sub(i, i + 799)) end
        dumpLbl.Text = "No clipboard: printed to console (" .. #text .. " chars)."
    end
end)
dumpLbl = addLabel(pTools, "Dumps the key names of the game's engine modules (locked ones are marked).")
addButton(pTools, "Reset Settings", function()
    for k, v in pairs(DEFAULTS) do S[k] = v end
    refreshAll() save()
end)
addButton(pTools, "Unload", function()
    if type(GEnv.__GPTWIN_UNLOAD) == "function" then GEnv.__GPTWIN_UNLOAD() end
end)

do
    local caps = {}
    local function c(n, v) caps[#caps + 1] = n .. (v and "+" or "-") end
    c("require", type(require) == "function")
    c("hookfunction", type(hookfunction) == "function")
    c("getgc", type(getgc) == "function")
    c("clipboard", type(setclipboard) == "function")
    c("writefile", type(writefile) == "function")
    c("gethui", type(gethui) == "function")
    lblCaps.Text = table.concat(caps, "  ")
end

showPage("Move")
refreshAll()

local tick = 0
bind(RunService.Heartbeat, function()
    tick = tick + 1
    if not panel.Visible or tick % 15 ~= 0 then return end
    lblBhop.Text = "bhop: " .. ST.bhop
    lblGame.Text = GM.status
    lblRes.Text = RZ.status .. "\n" .. RZ.last .. "  hit " .. RZ.hits .. " miss " .. RZ.miss
    lblRage.Text = RZ.status
    lblX.Text = RZ.xStatus or "-"
    lblCT.Text = RZ.ctStatus
    lblAA.Text = RZ.aaStatus .. (RZ.autoName and ("  auto: " .. RZ.autoName) or "")
end)

GEnv.__GPTWIN_UNLOAD = function()
    S.aim, S.esp = false, false
    for plr in pairs(espObjects) do clearEsp(plr) end
    for _, fn in ipairs(undo) do pcall(fn) end
    table.clear(undo)
    for _, cn in ipairs(conns) do pcall(function() cn:Disconnect() end) end
    table.clear(conns)
    pcall(function() gui:Destroy() end)
    GEnv.__GPTWIN_UNLOAD = nil
end
btnX.MouseButton1Click:Connect(function() GEnv.__GPTWIN_UNLOAD() end)
