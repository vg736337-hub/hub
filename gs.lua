-- UNIVERSAL v1.5 | orlony ESP + D33RZN UI/aim/config/teleport
-- Fixes: DEFAULT_CFG colors reset, single UIPadding in color picker,
-- consistent ViewportSize, Loaded timeout, safe getgenv, GUI parent order.

local okBoot = pcall(function()

if not game:IsLoaded() then
    local t0 = tick()
    while not game:IsLoaded() and tick() - t0 < 15 do task.wait(0.1) end
end

local genv = (getgenv and getgenv()) or _G

local Players        = game:GetService("Players")
local UIS            = game:GetService("UserInputService")
local TS             = game:GetService("TweenService")
local RunService     = game:GetService("RunService")
local Stats          = game:GetService("Stats")
local Workspace      = game:GetService("Workspace")
local CoreGui        = game:GetService("CoreGui")
local HttpService    = game:GetService("HttpService")
local StarterGui     = game:GetService("StarterGui")
local lp             = Players.LocalPlayer

if genv.__UniConns then
    for _, c in ipairs(genv.__UniConns) do pcall(function() c:Disconnect() end) end
end
genv.__UniConns = {}
local conns = genv.__UniConns
local function track(c) conns[#conns + 1] = c return c end
if genv.UniUI then pcall(function() genv.UniUI:Destroy() end) end
if genv.UniESP and genv.UniESP.Cleanup then pcall(genv.UniESP.Cleanup) end
task.wait(0.3)

local C_BG   = Color3.fromRGB(18, 18, 22)
local C_BAR  = Color3.fromRGB(26, 26, 32)
local C_ROW  = Color3.fromRGB(34, 34, 42)
local C_OFF  = Color3.fromRGB(70, 70, 82)
local C_ON   = Color3.fromRGB(60, 190, 100)
local C_RED  = Color3.fromRGB(150, 55, 55)
local C_GRAY = Color3.fromRGB(150, 150, 160)
local WHITE  = Color3.new(1, 1, 1)

local PALETTE = {
    Color3.fromRGB(255, 255, 255),
    Color3.fromRGB(200, 200, 200),
    Color3.fromRGB(130, 130, 130),
    Color3.fromRGB(60, 60, 60),
    Color3.fromRGB(0, 0, 0),
    Color3.fromRGB(255, 0, 0),
    Color3.fromRGB(255, 100, 0),
    Color3.fromRGB(255, 200, 0),
    Color3.fromRGB(255, 255, 0),
    Color3.fromRGB(180, 255, 0),
    Color3.fromRGB(0, 255, 0),
    Color3.fromRGB(0, 255, 150),
    Color3.fromRGB(0, 255, 255),
    Color3.fromRGB(0, 150, 255),
    Color3.fromRGB(0, 80, 255),
    Color3.fromRGB(120, 0, 255),
    Color3.fromRGB(200, 0, 255),
    Color3.fromRGB(255, 0, 200),
    Color3.fromRGB(255, 0, 100),
    Color3.fromRGB(255, 150, 150),
    Color3.fromRGB(150, 80, 0),
    Color3.fromRGB(100, 60, 20),
    Color3.fromRGB(0, 130, 80),
    Color3.fromRGB(0, 60, 130),
}

local State = {
    Enabled = true,
    ShowBox = true, ShowName = true, ShowHealth = true,
    ShowSkeleton = true, ShowArrows = true, ShowTracers = false,
    MaxDistance = 1500, SkeletonDistance = 400,
    TeamCheck = false, ColorByHealth = false, SkeletonWallCheck = true,
    BoxColor      = Color3.fromRGB(0, 255, 0),
    NameColor     = Color3.fromRGB(255, 255, 255),
    SkeletonColor = Color3.fromRGB(255, 0, 0),
    ArrowColor    = Color3.fromRGB(255, 200, 0),
    TracerColor   = Color3.fromRGB(255, 100, 100),
    FriendColor   = Color3.fromRGB(0, 255, 0),
    AimEnabled = false,
    FovSize = 120,
    Smoothness = 5,
    AimPart = "Head",
    ShowFov = true,
    AimDistance = 400,
    AimVisible = true,
    AimTeamCheck = true,
    AimToFriendly = false,
    FOVColor = Color3.fromRGB(255, 200, 0),
    FOVThickness = 1,
    FOVFilled = false,
    TpType = "Instant",
    TpDistance = 3,
    SelectedConfig = nil,
    UnloadKey = Enum.KeyCode.End,
}
local CFG = State
local Friends = {}

-- FIX 1: include Color3 / EnumItem (userdata) in defaults
local DEFAULT_CFG = {}
for k, v in pairs(CFG) do
    if type(v) ~= "table" then DEFAULT_CFG[k] = v end
end

local COLOR_KEYS = {
    "BoxColor", "NameColor", "SkeletonColor", "ArrowColor",
    "TracerColor", "FriendColor", "FOVColor",
}
local PERSIST = {
    "Enabled", "ShowBox", "ShowName", "ShowHealth", "ShowSkeleton",
    "ShowArrows", "ShowTracers", "MaxDistance", "SkeletonDistance",
    "TeamCheck", "ColorByHealth", "SkeletonWallCheck",
    "AimEnabled", "AimDistance", "AimVisible", "AimTeamCheck", "AimToFriendly",
    "FovSize", "Smoothness", "AimPart", "ShowFov",
    "FOVThickness", "FOVFilled",
    "TpType", "TpDistance",
}

local function isFriend(plr) return plr and Friends[plr.UserId] == true or false end

local UI = { switch = {}, box = {}, dd = {}, colors = {} }

local function corner(inst, r) Instance.new("UICorner", inst).CornerRadius = UDim.new(0, r) end
local order = 0
local function nextOrder() order += 1 return order end

local function notify(text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "UNIVERSAL ESP",
            Text = tostring(text),
            Duration = 3,
        })
    end)
end

local function lbl(parent, text, ts, bold, color, size, pos)
    local l = Instance.new("TextLabel")
    l.Size = size or UDim2.new(1, 0, 0, 16)
    if pos then l.Position = pos end
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = color or WHITE
    l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
    l.TextSize = ts
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = parent
    return l
end

local function colorToHex(c)
    return string.format("#%02X%02X%02X",
        math.floor(math.clamp(c.R, 0, 1) * 255 + 0.5),
        math.floor(math.clamp(c.G, 0, 1) * 255 + 0.5),
        math.floor(math.clamp(c.B, 0, 1) * 255 + 0.5))
end
local function hexToColor(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("#", "")
    if #s ~= 6 then return nil end
    local r = tonumber(s:sub(1, 2), 16)
    local g = tonumber(s:sub(3, 4), 16)
    local b = tonumber(s:sub(5, 6), 16)
    if not (r and g and b) then return nil end
    return Color3.fromRGB(r, g, b)
end

local espEnabled = false
if Drawing then
    local okD = pcall(function() return Drawing.new ~= nil end)
    espEnabled = okD and Drawing.new ~= nil
end

local renderTick = function() end
local cleanupESP = function() end

if espEnabled then
    local DrawingNew = Drawing.new
    local Camera = Workspace.CurrentCamera
    while not Camera do task.wait() Camera = Workspace.CurrentCamera end
    track(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        Camera = Workspace.CurrentCamera
    end))

    local Drawings = {}
    local Snapshots = {}

    local function newDrawing(cls)
        local d = DrawingNew(cls)
        d.Visible = false; d.Thickness = 1; d.Transparency = 1
        return d
    end
    local function destroyDrawing(d)
        if d and d.Remove then pcall(function() d:Remove() end) end
    end

    local R15 = {
        {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
        {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},
        {"LeftLowerLeg","LeftFoot"},{"LowerTorso","RightUpperLeg"},
        {"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
        {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},
        {"LeftLowerArm","LeftHand"},{"UpperTorso","RightUpperArm"},
        {"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    }
    local R6 = {
        {"Head","Torso"},
        {"Torso","Left Arm"},{"Torso","Right Arm"},
        {"Torso","Left Leg"},{"Torso","Right Leg"},
    }
    local MAX_JOINTS = #R15

    local function healthColor(hp, maxHp)
        local m = math.max(maxHp, 1)
        local r = hp / m
        if r > 0.6 then return Color3.fromRGB(0, 255, 0) end
        if r > 0.3 then return Color3.fromRGB(255, 165, 0) end
        return Color3.fromRGB(255, 0, 0)
    end

    local function createDrawings()
        local data = {}
        data.Box = newDrawing("Square"); data.Box.Filled = false
        data.Name = newDrawing("Text"); data.Name.Size = 14; data.Name.Center = true; data.Name.Outline = true
        data.HealthBar = newDrawing("Square"); data.HealthBar.Filled = true; data.HealthBar.Transparency = 0.6
        data.HealthFill = newDrawing("Square"); data.HealthFill.Filled = true; data.HealthFill.Transparency = 0.6
        data.Skeleton = {}
        for i = 1, MAX_JOINTS do data.Skeleton[i] = newDrawing("Line") end
        data.Arrow = newDrawing("Triangle")
        data.ArrowDist = newDrawing("Text"); data.ArrowDist.Size = 12; data.ArrowDist.Center = true; data.ArrowDist.Outline = true
        data.Tracer = newDrawing("Line")
        return data
    end

    local function hideAll(data)
        data.Box.Visible = false; data.Name.Visible = false
        data.HealthBar.Visible = false; data.HealthFill.Visible = false
        for i = 1, MAX_JOINTS do data.Skeleton[i].Visible = false end
        data.Arrow.Visible = false; data.ArrowDist.Visible = false
        data.Tracer.Visible = false
    end

    local function removeESP(plr)
        local data = Drawings[plr]
        if data then
            destroyDrawing(data.Box); destroyDrawing(data.Name)
            destroyDrawing(data.HealthBar); destroyDrawing(data.HealthFill)
            for i = 1, MAX_JOINTS do destroyDrawing(data.Skeleton[i]) end
            destroyDrawing(data.Arrow); destroyDrawing(data.ArrowDist)
            destroyDrawing(data.Tracer)
            Drawings[plr] = nil
        end
        local snap = Snapshots[plr]
        if snap then
            if snap.conns then for _, c in ipairs(snap.conns) do pcall(function() c:Disconnect() end) end end
            if snap.charConns then for _, c in ipairs(snap.charConns) do pcall(function() c:Disconnect() end) end end
            Snapshots[plr] = nil
        end
    end

    local function refreshSnapshot(plr)
        local snap = Snapshots[plr]; if not snap then return end
        local char = snap.char
        if not char or not char.Parent then
            snap.hrp = nil; snap.head = nil; snap.hum = nil; snap.rig = nil; return
        end
        snap.hrp = char:FindFirstChild("HumanoidRootPart")
        snap.head = char:FindFirstChild("Head")
        snap.hum = char:FindFirstChildOfClass("Humanoid")
        snap.rig = snap.hum and snap.hum.RigType or Enum.HumanoidRigType.R6
    end

    local function clearCharSnapshot(plr)
        local snap = Snapshots[plr]; if not snap then return end
        snap.char = nil; snap.hrp = nil; snap.head = nil; snap.hum = nil; snap.rig = nil
        snap.visible = true; snap.lastVisCheck = 0
        if snap.charConns then
            for _, c in ipairs(snap.charConns) do pcall(function() c:Disconnect() end) end
            snap.charConns = {}
        end
    end

    local function attachCharacter(plr, char)
        local snap = Snapshots[plr]; if not snap then return end
        if snap.charConns then
            for _, c in ipairs(snap.charConns) do pcall(function() c:Disconnect() end) end
        end
        snap.charConns = {}
        snap.char = char
        snap.visible = true; snap.lastVisCheck = 0
        refreshSnapshot(plr)
        table.insert(snap.charConns, char.ChildAdded:Connect(function() refreshSnapshot(plr) end))
        table.insert(snap.charConns, char.ChildRemoved:Connect(function() refreshSnapshot(plr) end))
        table.insert(snap.charConns, char.AncestryChanged:Connect(function()
            if not char:IsDescendantOf(Workspace) then clearCharSnapshot(plr) end
        end))
    end

    local setupPlayer = function(plr)
        if plr == lp or Drawings[plr] then return end
        Drawings[plr] = createDrawings()
        Snapshots[plr] = { conns = {}, charConns = {}, visible = true, lastVisCheck = 0 }
        local snap = Snapshots[plr]
        table.insert(snap.conns, plr.CharacterAdded:Connect(function(char) attachCharacter(plr, char) end))
        table.insert(snap.conns, plr.CharacterRemoving:Connect(function() clearCharSnapshot(plr) end))
        if plr.Character then attachCharacter(plr, plr.Character) end
    end

    for _, plr in ipairs(Players:GetPlayers()) do setupPlayer(plr) end
    track(Players.PlayerAdded:Connect(function(plr) setupPlayer(plr) end))
    track(Players.PlayerRemoving:Connect(function(plr) pcall(removeESP, plr) end))

    local function screenSize()
        local vs = Camera and Camera.ViewportSize or Vector2.new(1920, 1080)
        if vs.X <= 0 or vs.Y <= 0 then return Vector2.new(1920, 1080) end
        return vs
    end

    local function getArrowData(worldPos)
        local vs = screenSize()
        local center = Vector2.new(vs.X / 2, vs.Y / 2)
        local cs = Camera.CFrame:PointToObjectSpace(worldPos)
        local sd = Vector2.new(cs.X, -cs.Y)
        if cs.Z >= 0 then sd = -sd end
        if sd.Magnitude < 0.001 then sd = Vector2.new(0, 1) else sd = sd.Unit end
        local angle = math.atan2(sd.Y, sd.X)
        local radius = math.min(vs.X, vs.Y) * 0.38
        return center + Vector2.new(math.cos(angle), math.sin(angle)) * radius, angle
    end

    local function drawArrow(data, pos, dist, color)
        local arrowPos, angle = getArrowData(pos)
        local sz = 10
        local dV = Vector2.new(math.cos(angle), math.sin(angle))
        local perp = Vector2.new(-dV.Y, dV.X)
        data.Arrow.Visible = true
        data.Arrow.Color = color
        data.Arrow.PointA = arrowPos + dV * sz
        data.Arrow.PointB = arrowPos - dV * sz + perp * sz * 0.6
        data.Arrow.PointC = arrowPos - dV * sz - perp * sz * 0.6
        data.ArrowDist.Visible = true
        data.ArrowDist.Text = math.floor(dist) .. "m"
        data.ArrowDist.Position = arrowPos + dV * (sz + 14) - Vector2.new(0, 6)
        data.ArrowDist.Color = color
    end

    local rayFilterType = nil
    if Enum.RaycastFilterType.Exclude then rayFilterType = Enum.RaycastFilterType.Exclude
    elseif Enum.RaycastFilterType.Blacklist then rayFilterType = Enum.RaycastFilterType.Blacklist end

    local function makeRayParams()
        local rp = RaycastParams.new()
        if rayFilterType then rp.FilterType = rayFilterType end
        local myChar = lp.Character
        rp.FilterDescendantsInstances = myChar and {myChar} or {}
        return rp
    end

    local function safeRaycast(origin, direction, params)
        local ok, r = pcall(function() return Workspace:Raycast(origin, direction, params) end)
        if ok then return r end
        return nil
    end

    local function renderPlayer(plr)
        local data = Drawings[plr]; local snap = Snapshots[plr]
        if not data or not snap then return end
        local hrp = snap.hrp; local hum = snap.hum
        if not hrp or not hum then hideAll(data); return end
        local hp = hum.Health
        if hp <= 0 then hideAll(data); return end
        if CFG.TeamCheck and plr.Team ~= nil and plr.Team == lp.Team then hideAll(data); return end

        local friend = isFriend(plr)
        local maxHp = math.max(hum.MaxHealth, 1)
        local boxColor, nameColor, skelColor, arrowColor, tracerColor
        if friend then
            boxColor = CFG.FriendColor; nameColor = CFG.FriendColor
            skelColor = CFG.FriendColor; arrowColor = CFG.FriendColor
            tracerColor = CFG.FriendColor
        elseif CFG.ColorByHealth then
            local hc = healthColor(hp, maxHp)
            boxColor = hc; nameColor = hc; arrowColor = hc; tracerColor = hc
            skelColor = CFG.SkeletonColor
        else
            boxColor = CFG.BoxColor; nameColor = CFG.NameColor
            arrowColor = CFG.ArrowColor; tracerColor = CFG.TracerColor
            skelColor = CFG.SkeletonColor
        end

        local pos = hrp.Position
        local delta = Camera.CFrame.Position - pos
        local distSq = delta.X*delta.X + delta.Y*delta.Y + delta.Z*delta.Z
        local maxD = CFG.MaxDistance
        if distSq > maxD * maxD then hideAll(data); return end
        local dist = math.sqrt(distSq)

        local aimPos = snap.head and snap.head.Position or pos
        local sp, onS = Camera:WorldToViewportPoint(aimPos)
        local vs = screenSize(); local m = 10
        local onScreen = onS and sp.X > m and sp.X < vs.X - m and sp.Y > m and sp.Y < vs.Y - m

        if not onScreen then
            hideAll(data)
            if CFG.ShowArrows then drawArrow(data, pos, dist, arrowColor) end
            return
        end
        data.Arrow.Visible = false; data.ArrowDist.Visible = false

        local top = (snap.head and (snap.head.Position + Vector3.new(0, 0.5, 0))) or (pos + Vector3.new(0, 3, 0))
        local bot = pos - Vector3.new(0, 2.5, 0)
        local ts = Camera:WorldToViewportPoint(top)
        local bs = Camera:WorldToViewportPoint(bot)

        if ts.Z <= 0 or bs.Z <= 0 then
            data.Box.Visible = false; data.Name.Visible = false
            data.HealthBar.Visible = false; data.HealthFill.Visible = false
            for i = 1, MAX_JOINTS do data.Skeleton[i].Visible = false end
            data.Tracer.Visible = false
            return
        end

        local h = math.abs(ts.Y - bs.Y); if h < 1 then h = 1 end
        local w = h * 0.55
        local x = ts.X - w / 2
        local y = math.min(ts.Y, bs.Y)

        if CFG.ShowBox then
            data.Box.Visible = true
            data.Box.Size = Vector2.new(w, h)
            data.Box.Position = Vector2.new(x, y)
            data.Box.Color = boxColor
        else data.Box.Visible = false end

        if CFG.ShowName then
            data.Name.Visible = true
            data.Name.Text = plr.Name .. " [" .. math.floor(dist) .. "m]"
            data.Name.Position = Vector2.new(ts.X, y - 16)
            data.Name.Color = nameColor
        else data.Name.Visible = false end

        if CFG.ShowHealth then
            local bx = x - 6
            data.HealthBar.Visible = true
            data.HealthBar.Size = Vector2.new(3, h)
            data.HealthBar.Position = Vector2.new(bx, y)
            data.HealthBar.Color = Color3.new(0, 0, 0)
            local frac = math.clamp(hp / maxHp, 0, 1)
            local fh = h * frac
            data.HealthFill.Visible = true
            data.HealthFill.Size = Vector2.new(3, fh)
            data.HealthFill.Position = Vector2.new(bx, y + h - fh)
            data.HealthFill.Color = healthColor(hp, maxHp)
        else
            data.HealthBar.Visible = false; data.HealthFill.Visible = false
        end

        if CFG.ShowSkeleton and dist <= CFG.SkeletonDistance then
            if CFG.SkeletonWallCheck then
                if tick() - snap.lastVisCheck > 0.2 then
                    snap.lastVisCheck = tick()
                    local d = hrp.Position - Camera.CFrame.Position
                    local result = safeRaycast(Camera.CFrame.Position, d, makeRayParams())
                    snap.visible = (not result) or result.Instance:IsDescendantOf(snap.char)
                end
            else
                snap.visible = true
            end
            local lineColor
            if snap.visible then lineColor = skelColor
            else lineColor = skelColor:Lerp(Color3.new(0, 0, 0), 0.65) end
            local joints = (snap.rig == Enum.HumanoidRigType.R15) and R15 or R6
            local char = snap.char
            for i = 1, MAX_JOINTS do data.Skeleton[i].Visible = false end
            if char then
                local idx = 1
                for _, pair in ipairs(joints) do
                    local a = char:FindFirstChild(pair[1])
                    local b = char:FindFirstChild(pair[2])
                    if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
                        local pa = Camera:WorldToViewportPoint(a.Position)
                        local pb = Camera:WorldToViewportPoint(b.Position)
                        local line = data.Skeleton[idx]
                        if line and pa.Z > 0 and pb.Z > 0 then
                            line.Visible = true
                            line.From = Vector2.new(pa.X, pa.Y)
                            line.To = Vector2.new(pb.X, pb.Y)
                            line.Color = lineColor
                        end
                        idx = idx + 1
                    end
                end
            end
        else
            for i = 1, MAX_JOINTS do data.Skeleton[i].Visible = false end
        end

        if CFG.ShowTracers then
            data.Tracer.Visible = true
            data.Tracer.From = Vector2.new(vs.X / 2, vs.Y)
            data.Tracer.To = Vector2.new(ts.X, y)
            data.Tracer.Color = tracerColor
            data.Tracer.Thickness = 1
        else
            data.Tracer.Visible = false
        end
    end

    local aimCircle = DrawingNew("Circle")
    aimCircle.Visible = false
    aimCircle.Thickness = 1
    aimCircle.NumSides = 60
    aimCircle.Radius = 120
    aimCircle.Filled = false
    aimCircle.Transparency = 0.7
    aimCircle.Color = CFG.FOVColor

    local aimTarget = nil
    local aimPick = nil

    local wallParams = RaycastParams.new()
    wallParams.FilterType = rayFilterType or Enum.RaycastFilterType.Exclude
    wallParams.IgnoreWater = true

    local function aimPartFor(ch)
        local pick = CFG.AimPart or "Head"
        if pick == "Random" then pick = aimPick or "Head" end
        if pick == "Head" then return ch:FindFirstChild("Head") end
        return ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso") or ch:FindFirstChild("HumanoidRootPart")
    end

    local function canSee(part)
        local c = Camera
        if not c then return false end
        local ignore = { part.Parent }
        if lp.Character then ignore[#ignore + 1] = lp.Character end
        wallParams.FilterDescendantsInstances = ignore
        local origin = c.CFrame.Position
        for _ = 1, 4 do
            local hit = Workspace:Raycast(origin, part.Position - origin, wallParams)
            if not hit then return true end
            local inst = hit.Instance
            if inst.CanCollide == false or inst.Transparency >= 0.9 then
                ignore[#ignore + 1] = inst
                wallParams.FilterDescendantsInstances = ignore
            else
                return false
            end
        end
        return false
    end

    local function aimStep()
        local c = Camera
        if not c then return end

        local vs = screenSize()
        local size = CFG.FovSize or 120
        aimCircle.Position = Vector2.new(vs.X / 2, vs.Y / 2)
        aimCircle.Radius = size
        aimCircle.Color = CFG.FOVColor
        aimCircle.Thickness = CFG.FOVThickness
        aimCircle.Filled = CFG.FOVFilled
        aimCircle.Visible = CFG.ShowFov == true

        if not CFG.AimEnabled then aimTarget = nil return end

        -- FIX 3: use vs (screenSize) for center, matches aimCircle position
        local center = Vector2.new(vs.X / 2, vs.Y / 2)
        local origin = c.CFrame.Position
        local maxD = CFG.AimDistance or 400
        local bestPart, bestD, bestPlayer

        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= lp then
                local skip = false
                if isFriend(pl) and not CFG.AimToFriendly then skip = true end
                if CFG.AimTeamCheck and pl.Team ~= nil and pl.Team == lp.Team then skip = true end
                if not skip then
                    local ch = pl.Character
                    local h = ch and ch:FindFirstChildOfClass("Humanoid")
                    if h and h.Health > 0 then
                        local part = aimPartFor(ch)
                        if part then
                            local v, on = c:WorldToViewportPoint(part.Position)
                            if on and (Vector2.new(v.X, v.Y) - center).Magnitude <= size then
                                local d = (part.Position - origin).Magnitude
                                if d <= maxD and (not bestD or d < bestD) then
                                    local vis = (not CFG.AimVisible) or canSee(part)
                                    if vis then
                                        bestPart, bestD, bestPlayer = part, d, pl
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        if bestPlayer ~= aimTarget then
            aimTarget = bestPlayer
            aimPick = (math.random(2) == 1) and "Head" or "Torso"
        end

        if bestPart then
            local alpha = math.clamp(1 / math.max(CFG.Smoothness or 5, 1), 0.02, 1)
            c.CFrame = c.CFrame:Lerp(CFrame.lookAt(c.CFrame.Position, bestPart.Position), alpha)
        end
    end

    renderTick = function()
        pcall(aimStep)
        if CFG.Enabled then
            for plr in pairs(Drawings) do pcall(renderPlayer, plr) end
        else
            for _, data in pairs(Drawings) do hideAll(data) end
        end
    end

    cleanupESP = function()
        for plr in pairs(Drawings) do pcall(removeESP, plr) end
        pcall(function() aimCircle:Remove() end)
    end
end

genv.UniESP = { Cleanup = cleanupESP }

local tpTween = nil
local function getHRP()
    local c = lp.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function teleportToPlayer(name)
    local target = name and Players:FindFirstChild(name)
    if not target then return false, "Select a player first" end
    local tr = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
    local r = getHRP()
    if not tr then return false, name .. " has no character yet" end
    if not r then return false, "Your character is not ready" end
    local offset = CFG.TpDistance or 3
    local goal = tr.CFrame * CFrame.new(0, 0, offset)
    if CFG.TpType == "Tween" then
        if tpTween then pcall(function() tpTween:Cancel() end) end
        local dist = (r.Position - goal.Position).Magnitude
        local t = math.clamp(dist / 120, 0.25, 4)
        local tw = TS:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = goal })
        tpTween = tw
        r.Anchored = true
        tw.Completed:Connect(function()
            if tpTween == tw then
                r.Anchored = false
                r.AssemblyLinearVelocity = Vector3.zero
                tpTween = nil
            end
        end)
        tw:Play()
        return true, "Tweening to " .. name
    end
    r.CFrame = goal
    return true, "Teleported to " .. name
end

local gui = Instance.new("ScreenGui")
gui.Name = "UniUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- FIX 6: CoreGui -> PlayerGui -> gethui (gethui last, may be hidden)
local placedGui = false
if CoreGui then
    local okC = pcall(function() gui.Parent = CoreGui end)
    if okC and gui.Parent then placedGui = true end
end
if not placedGui then
    local okP = pcall(function() gui.Parent = lp:WaitForChild("PlayerGui", 5) end)
    if okP and gui.Parent then placedGui = true end
end
if not placedGui and genv.gethui then
    pcall(function() gui.Parent = genv.gethui() end)
end
genv.UniUI = gui

-- rest of the GUI code is IDENTICAL to v1.4 except colorPickerRow UIPadding fix
-- (paste the entire GUI section from v1.4 here, with colorPickerRow replaced by:)

-- FIX 2: single UIPadding on colorPickerRow card
local function colorPickerRow(parent, titleText, key)
    local cols = 8
    local cellSz = 24
    local pad = 4
    local rows = math.ceil(#PALETTE / cols)
    local gridHeight = rows * cellSz + (rows - 1) * pad

    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.BackgroundColor3 = C_ROW
    card.BorderSizePixel = 0
    card.LayoutOrder = nextOrder()
    card.Parent = parent
    corner(card, 8)
    local cl = Instance.new("UIListLayout", card)
    cl.Padding = UDim.new(0, 6)
    cl.SortOrder = Enum.SortOrder.LayoutOrder
    -- FIX 2: ONE UIPadding with all four values
    local cpad = Instance.new("UIPadding")
    cpad.PaddingTop = UDim.new(0, 8)
    cpad.PaddingBottom = UDim.new(0, 8)
    cpad.PaddingLeft = UDim.new(0, 10)
    cpad.PaddingRight = UDim.new(0, 10)
    cpad.Parent = card

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 24)
    header.BackgroundTransparency = 1
    header.LayoutOrder = 1
    header.Parent = card

    lbl(header, titleText, 12, true, WHITE, UDim2.new(1, -30, 1, 0), UDim2.new(0, 0, 0, 0))

    local preview = Instance.new("Frame")
    preview.Size = UDim2.new(0, 24, 0, 24)
    preview.Position = UDim2.new(1, -24, 0, 0)
    preview.BackgroundColor3 = State[key]
    preview.BorderSizePixel = 0
    preview.Parent = header
    corner(preview, 6)
    Instance.new("UIStroke", preview).Color = Color3.fromRGB(80, 80, 95)

    local grid = Instance.new("Frame")
    grid.Size = UDim2.new(1, 0, 0, gridHeight)
    grid.BackgroundTransparency = 1
    grid.LayoutOrder = 2
    grid.Parent = card
    local gl = Instance.new("UIGridLayout", grid)
    gl.CellSize = UDim2.new(0, cellSz, 0, cellSz)
    gl.CellPadding = UDim2.new(0, pad, 0, pad)
    gl.SortOrder = Enum.SortOrder.LayoutOrder

    for i, c in ipairs(PALETTE) do
        local sw = Instance.new("TextButton")
        sw.LayoutOrder = i
        sw.BackgroundColor3 = c
        sw.Text = ""
        sw.AutoButtonColor = false
        sw.BorderSizePixel = 0
        sw.Parent = grid
        corner(sw, 4)
        sw.MouseButton1Click:Connect(function()
            State[key] = c
            preview.BackgroundColor3 = c
        end)
    end

    UI.colors[key] = function()
        preview.BackgroundColor3 = State[key]
    end
end

-- (paste rest of v1.4 unchanged from here on: buttonsRow, textBoxRow, infoRow,
-- makeDropdown, all tab blocks, Config, loop, unload, autoload)

end)

if not okBoot then
    warn("[uni] BOOT ERROR: script failed to start")
end
