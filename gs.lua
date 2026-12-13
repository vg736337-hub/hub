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

local WIN_W, WIN_H = 470, 320
local main = Instance.new("Frame")
main.Size = UDim2.new(0, WIN_W, 0, WIN_H)
main.Position = UDim2.new(0.5, -WIN_W / 2, 0.5, -WIN_H / 2)
main.BackgroundColor3 = C_BG
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Parent = gui
corner(main, 12)
Instance.new("UIStroke", main).Color = Color3.fromRGB(60, 60, 72)

local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 32)
bar.BackgroundColor3 = C_BAR
bar.BorderSizePixel = 0
bar.Parent = main

local titleBox = Instance.new("Frame")
titleBox.Size = UDim2.new(1, -220, 1, 0)
titleBox.Position = UDim2.new(0, 12, 0, 0)
titleBox.BackgroundTransparency = 1
titleBox.Parent = bar
local tbl = Instance.new("UIListLayout", titleBox)
tbl.FillDirection = Enum.FillDirection.Horizontal
tbl.VerticalAlignment = Enum.VerticalAlignment.Center
tbl.SortOrder = Enum.SortOrder.LayoutOrder
tbl.Padding = UDim.new(0, 5)

local title = lbl(titleBox, "UNIVERSAL ESP V1.5", 12, true, WHITE, UDim2.new(0, 0, 0, 16))
title.AutomaticSize = Enum.AutomaticSize.X
title.LayoutOrder = 1
local credit = lbl(titleBox, "orlony + D33RZN", 7, false, C_GRAY, UDim2.new(0, 0, 0, 10))
credit.AutomaticSize = Enum.AutomaticSize.X
credit.LayoutOrder = 2

local search = Instance.new("TextBox")
search.Size = UDim2.new(0, 120, 0, 22)
search.Position = UDim2.new(1, -196, 0, 5)
search.BackgroundColor3 = C_BG
search.PlaceholderText = "Search"
search.PlaceholderColor3 = C_GRAY
search.Text = ""
search.TextColor3 = WHITE
search.Font = Enum.Font.Gotham
search.TextSize = 11
search.ClearTextOnFocus = false
search.Parent = bar
corner(search, 6)

local function barBtn(text, xOff, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 28, 0, 22)
    b.Position = UDim2.new(1, xOff, 0, 5)
    b.BackgroundColor3 = color
    b.Text = text
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.Parent = bar
    corner(b, 6)
    return b
end
local minBtn = barBtn("-", -64, C_OFF)
local closeBtn = barBtn("X", -32, Color3.fromRGB(200, 50, 50))

local dlg = Instance.new("Frame")
dlg.Size = UDim2.new(1, 0, 1, 0)
dlg.BackgroundColor3 = Color3.new(0, 0, 0)
dlg.BackgroundTransparency = 0.45
dlg.BorderSizePixel = 0
dlg.Active = true
dlg.Visible = false
dlg.ZIndex = 50
dlg.Parent = main

local dbox = Instance.new("Frame")
dbox.Size = UDim2.new(0, 270, 0, 110)
dbox.AnchorPoint = Vector2.new(0.5, 0.5)
dbox.Position = UDim2.new(0.5, 0, 0.5, 0)
dbox.BackgroundColor3 = C_ROW
dbox.BorderSizePixel = 0
dbox.ZIndex = 51
dbox.Parent = dlg
corner(dbox, 10)
Instance.new("UIStroke", dbox).Color = Color3.fromRGB(70, 70, 85)

local dtxt = lbl(dbox, "Do you want to close this window", 13, true, WHITE,
    UDim2.new(1, -20, 0, 50), UDim2.new(0, 10, 0, 10))
dtxt.TextWrapped = true
dtxt.TextXAlignment = Enum.TextXAlignment.Center
dtxt.ZIndex = 52

local function dlgBtn(text, xScale, xOff, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 105, 0, 30)
    b.Position = UDim2.new(xScale, xOff, 1, -42)
    b.BackgroundColor3 = color
    b.Text = text
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.ZIndex = 52
    b.Parent = dbox
    corner(b, 8)
    return b
end
local noBtn = dlgBtn("No", 0, 20, C_OFF)
local yesBtn = dlgBtn("Yes", 1, -125, Color3.fromRGB(200, 50, 50))

do
    local dragging, startPos, startPoint, dragInput
    bar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragInput = true, i
            startPoint, startPos = i.Position, main.Position
        end
    end)
    track(UIS.InputChanged:Connect(function(i)
        if dragging and (i == dragInput or i.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = i.Position - startPoint
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end))
    track(UIS.InputEnded:Connect(function(i)
        if i == dragInput then dragging = false end
    end))
end

local mini = Instance.new("TextButton")
mini.Size = UDim2.new(0, 46, 0, 46)
mini.BackgroundColor3 = C_BAR
mini.AutoButtonColor = false
mini.Text = "E"
mini.TextColor3 = WHITE
mini.Font = Enum.Font.GothamBold
mini.TextSize = 22
mini.Position = UDim2.new(0, 16, 0.5, -23)
mini.Visible = false
mini.Parent = gui
corner(mini, 12)
Instance.new("UIStroke", mini).Color = Color3.fromRGB(180, 130, 255)

local iconPlaced = false
minBtn.MouseButton1Click:Connect(function()
    if not iconPlaced then mini.Position = main.Position; iconPlaced = true end
    main.Visible = false
    mini.Visible = true
end)

do
    local dragging, moved, startPoint, startPos, dragInput
    mini.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
            dragging, moved, dragInput = true, false, i
            startPoint, startPos = i.Position, mini.Position
        end
    end)
    track(UIS.InputChanged:Connect(function(i)
        if dragging and (i == dragInput or i.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = i.Position - startPoint
            if d.Magnitude > 8 then moved = true end
            if moved then
                mini.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                    startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end
    end))
    track(UIS.InputEnded:Connect(function(i)
        if dragging and i == dragInput then
            dragging = false
            if not moved then mini.Visible = false; main.Visible = true end
        end
    end))
end

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -32)
body.Position = UDim2.new(0, 0, 0, 32)
body.BackgroundTransparency = 1
body.Parent = main

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 96, 1, 0)
sidebar.BackgroundColor3 = C_BAR
sidebar.BorderSizePixel = 0
sidebar.Parent = body

local tabList = Instance.new("Frame")
tabList.Size = UDim2.new(1, 0, 1, 0)
tabList.BackgroundTransparency = 1
tabList.Parent = sidebar
do
    local tl = Instance.new("UIListLayout", tabList)
    tl.Padding = UDim.new(0, 2)
    tl.SortOrder = Enum.SortOrder.LayoutOrder
    local tp = Instance.new("UIPadding", tabList)
    tp.PaddingTop = UDim.new(0, 8)
    tp.PaddingLeft = UDim.new(0, 6)
    tp.PaddingRight = UDim.new(0, 6)
end

local pages, tabs = {}, {}
local function newPage(name)
    local p = Instance.new("ScrollingFrame")
    p.Size = UDim2.new(1, -96, 1, 0)
    p.Position = UDim2.new(0, 96, 0, 0)
    p.BackgroundTransparency = 1
    p.BorderSizePixel = 0
    p.ScrollBarThickness = 4
    p.AutomaticCanvasSize = Enum.AutomaticSize.Y
    p.CanvasSize = UDim2.new(0, 0, 0, 0)
    p.Visible = false
    p.Parent = body
    local l = Instance.new("UIListLayout", p)
    l.Padding = UDim.new(0, 6)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", p)
    pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8)
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 8)
    pages[name] = p
    return p
end

local function setTab(name)
    for n, p in pairs(pages) do p.Visible = (n == name) end
    for n, b in pairs(tabs) do
        b.BackgroundColor3 = (n == name) and C_ROW or C_BAR
        b.TextColor3 = (n == name) and WHITE or C_GRAY
    end
end

local function newTab(name, ord, label)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 25)
    b.Text = label or name
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.TextXAlignment = Enum.TextXAlignment.Center
    b.LayoutOrder = ord
    b.Parent = tabList
    corner(b, 8)
    tabs[name] = b
    b.MouseButton1Click:Connect(function() setTab(name) end)
end

local tabDefs = {
    { "Main", "Main" },
    { "ESP", "ESP" },
    { "Aim", "Aim" },
    { "TP", "TP" },
    { "Colors", "Colors" },
    { "Friends", "Friends" },
    { "Config", "Config" },
}
for i, t in ipairs(tabDefs) do
    newPage(t[1])
    newTab(t[1], i, t[2])
end
setTab("Main")

local sections = {}
local function section(parent, keyword)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 0)
    f.AutomaticSize = Enum.AutomaticSize.Y
    f.BackgroundTransparency = 1
    f.LayoutOrder = nextOrder()
    f.Parent = parent
    local l = Instance.new("UIListLayout", f)
    l.Padding = UDim.new(0, 4)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    sections[#sections + 1] = { f, (keyword or ""):lower() }
    return f
end

track(search:GetPropertyChangedSignal("Text"):Connect(function()
    local q = search.Text:lower()
    for _, s in ipairs(sections) do
        s[1].Visible = (q == "") or (s[2]:find(q, 1, true) ~= nil)
    end
end))

local function groupTitle(parent, text)
    local l = lbl(parent, text, 12, true)
    l.LayoutOrder = nextOrder()
    return l
end

local function textBlock(parent, titleText, desc, widthOffset)
    local txt = Instance.new("Frame")
    txt.Size = UDim2.new(1, widthOffset, 0, 0)
    txt.AutomaticSize = Enum.AutomaticSize.Y
    txt.BackgroundTransparency = 1
    txt.Position = UDim2.new(0, 10, 0, 0)
    txt.Parent = parent
    local l = Instance.new("UIListLayout", txt)
    l.Padding = UDim.new(0, 2)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", txt)
    pad.PaddingTop = UDim.new(0, 7)
    pad.PaddingBottom = UDim.new(0, 7)
    lbl(txt, titleText, 12, true).LayoutOrder = 1
    if desc then
        local d = lbl(txt, desc, 10, false, C_GRAY, UDim2.new(1, 0, 0, 0))
        d.AutomaticSize = Enum.AutomaticSize.Y
        d.TextWrapped = true
        d.TextYAlignment = Enum.TextYAlignment.Top
        d.LayoutOrder = 2
    end
end

local function switchRow(parent, text, desc, key)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 0)
    row.AutomaticSize = Enum.AutomaticSize.Y
    row.BackgroundColor3 = C_ROW
    row.Text = ""
    row.AutoButtonColor = false
    row.LayoutOrder = nextOrder()
    row.Parent = parent
    corner(row, 8)
    Instance.new("UISizeConstraint", row).MinSize = Vector2.new(0, 38)
    textBlock(row, text, desc, -64)

    local pill = Instance.new("Frame")
    pill.Size = UDim2.new(0, 40, 0, 20)
    pill.Position = UDim2.new(1, -50, 0.5, -10)
    pill.Parent = row
    corner(pill, 10)
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.BackgroundColor3 = WHITE
    knob.Parent = pill
    corner(knob, 8)

    local function refresh(animate)
        local on = State[key]
        local col = on and C_ON or C_OFF
        local pos = on and UDim2.new(1, -18, 0, 2) or UDim2.new(0, 2, 0, 2)
        if animate then
            local info = TweenInfo.new(0.15)
            TS:Create(pill, info, { BackgroundColor3 = col }):Play()
            TS:Create(knob, info, { Position = pos }):Play()
        else
            pill.BackgroundColor3 = col
            knob.Position = pos
        end
    end
    row.MouseButton1Click:Connect(function()
        State[key] = not State[key]
        refresh(true)
    end)
    refresh(false)
    UI.switch[key] = function() refresh(false) end
end

local function numRow(parent, text, desc, key, default, minV, maxV)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 0)
    row.AutomaticSize = Enum.AutomaticSize.Y
    row.BackgroundColor3 = C_ROW
    row.BorderSizePixel = 0
    row.LayoutOrder = nextOrder()
    row.Parent = parent
    corner(row, 8)
    Instance.new("UISizeConstraint", row).MinSize = Vector2.new(0, 38)
    textBlock(row, text, desc, -84)

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(0, 64, 0, 24)
    box.Position = UDim2.new(1, -74, 0.5, -12)
    box.BackgroundColor3 = C_BG
    box.Text = tostring(default)
    box.PlaceholderText = tostring(default)
    box.PlaceholderColor3 = C_GRAY
    box.TextColor3 = WHITE
    box.Font = Enum.Font.Gotham
    box.TextSize = 11
    box.ClearTextOnFocus = false
    box.TextXAlignment = Enum.TextXAlignment.Center
    box.Parent = row
    corner(box, 6)

    State[key] = default
    UI.box[key] = box
    box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then State[key] = math.clamp(n, minV, maxV) end
        box.Text = tostring(State[key])
    end)
end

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

local function buttonsRow(parent, defs)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundTransparency = 1
    row.LayoutOrder = nextOrder()
    row.Parent = parent
    local l = Instance.new("UIListLayout", row)
    l.FillDirection = Enum.FillDirection.Horizontal
    l.Padding = UDim.new(0, 6)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    local n = #defs
    local gap = (n - 1) * 6 / n
    for i, d in ipairs(defs) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1 / n, -gap, 1, 0)
        b.BackgroundColor3 = d[3] or C_ROW
        b.Text = d[1]
        b.TextColor3 = WHITE
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.LayoutOrder = i
        b.Parent = row
        corner(b, 8)
        b.MouseButton1Click:Connect(d[2] or function() end)
    end
end

local function textBoxRow(parent, titleText, placeholder)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 54)
    row.BackgroundColor3 = C_ROW
    row.BorderSizePixel = 0
    row.LayoutOrder = nextOrder()
    row.Parent = parent
    corner(row, 8)
    lbl(row, titleText, 12, true, WHITE, UDim2.new(1, -20, 0, 16), UDim2.new(0, 10, 0, 6))

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -20, 0, 24)
    box.Position = UDim2.new(0, 10, 0, 25)
    box.BackgroundColor3 = C_BG
    box.PlaceholderText = placeholder
    box.PlaceholderColor3 = C_GRAY
    box.Text = ""
    box.TextColor3 = WHITE
    box.Font = Enum.Font.Gotham
    box.TextSize = 11
    box.ClearTextOnFocus = false
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.TextTruncate = Enum.TextTruncate.AtEnd
    box.Parent = row
    corner(box, 6)
    Instance.new("UIPadding", box).PaddingLeft = UDim.new(0, 8)
    return box
end

local function infoRow(parent, initial)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 0)
    row.AutomaticSize = Enum.AutomaticSize.Y
    row.BackgroundColor3 = C_ROW
    row.BorderSizePixel = 0
    row.LayoutOrder = nextOrder()
    row.Parent = parent
    corner(row, 8)
    local l = lbl(row, initial, 11, false, C_GRAY, UDim2.new(1, -20, 0, 0), UDim2.new(0, 10, 0, 0))
    l.AutomaticSize = Enum.AutomaticSize.Y
    l.TextWrapped = true
    l.TextYAlignment = Enum.TextYAlignment.Top
    Instance.new("UIPadding", l).PaddingTop = UDim.new(0, 8)
    Instance.new("UIPadding", row).PaddingBottom = UDim.new(0, 8)
    return l
end

local function makeDropdown(parent, titleText, getItems, onPick, defaultText)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 0)
    holder.AutomaticSize = Enum.AutomaticSize.Y
    holder.BackgroundTransparency = 1
    holder.LayoutOrder = nextOrder()
    holder.Parent = parent
    local hl = Instance.new("UIListLayout", holder)
    hl.Padding = UDim.new(0, 4)
    hl.SortOrder = Enum.SortOrder.LayoutOrder

    local head = Instance.new("TextButton")
    head.Size = UDim2.new(1, 0, 0, 38)
    head.BackgroundColor3 = C_ROW
    head.Text = ""
    head.AutoButtonColor = false
    head.LayoutOrder = 1
    head.Parent = holder
    corner(head, 8)
    local tLbl = lbl(head, titleText, 12, true, WHITE, UDim2.new(1, -52, 0, 16), UDim2.new(0, 10, 0, 11))
    local valueLbl = lbl(head, "", 10, false, C_GRAY, UDim2.new(1, -52, 0, 14), UDim2.new(0, 10, 0, 21))
    valueLbl.Visible = false
    local arrow = lbl(head, "v", 13, true, WHITE, UDim2.new(0, 26, 0, 20), UDim2.new(1, -34, 0.5, -10))
    arrow.TextXAlignment = Enum.TextXAlignment.Center

    local list = Instance.new("ScrollingFrame")
    list.Size = UDim2.new(1, 0, 0, 30)
    list.BackgroundColor3 = C_ROW
    list.BorderSizePixel = 0
    list.ScrollBarThickness = 3
    list.AutomaticCanvasSize = Enum.AutomaticSize.Y
    list.CanvasSize = UDim2.new(0, 0, 0, 0)
    list.Visible = false
    list.LayoutOrder = 2
    list.Parent = holder
    corner(list, 8)
    local ll = Instance.new("UIListLayout", list)
    ll.Padding = UDim.new(0, 2)
    ll.SortOrder = Enum.SortOrder.LayoutOrder
    local lpad = Instance.new("UIPadding", list)
    lpad.PaddingTop = UDim.new(0, 3)
    lpad.PaddingLeft = UDim.new(0, 4)
    lpad.PaddingRight = UDim.new(0, 4)

    local api = {}
    function api.setValue(text)
        if text and text ~= "" then
            valueLbl.Text = text
            valueLbl.Visible = true
            tLbl.Position = UDim2.new(0, 10, 0, 5)
        else
            valueLbl.Text = ""
            valueLbl.Visible = false
            tLbl.Position = UDim2.new(0, 10, 0, 11)
        end
    end

    local function close()
        list.Visible = false
        arrow.Text = "v"
    end

    head.MouseButton1Click:Connect(function()
        if list.Visible then close() return end
        for _, c in ipairs(list:GetChildren()) do
            if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
        end
        local items = getItems()
        if #items == 0 then
            local e = lbl(list, "(empty)", 11, false, C_GRAY, UDim2.new(1, 0, 0, 24))
            e.TextXAlignment = Enum.TextXAlignment.Center
        end
        for i, name in ipairs(items) do
            local b = Instance.new("TextButton")
            b.Size = UDim2.new(1, 0, 0, 24)
            b.BackgroundColor3 = C_BG
            b.Text = name
            b.TextColor3 = WHITE
            b.Font = Enum.Font.Gotham
            b.TextSize = 11
            b.LayoutOrder = i
            b.Parent = list
            corner(b, 6)
            b.MouseButton1Click:Connect(function()
                api.setValue(name)
                close()
                if onPick then onPick(name) end
            end)
        end
        list.Size = UDim2.new(1, 0, 0, math.clamp(#items * 26 + 8, 30, 112))
        list.Visible = true
        arrow.Text = "^"
    end)

    if defaultText then api.setValue(defaultText) end
    return api
end

do
    local p = pages.Main
    groupTitle(p, "Status")

    local s1 = section(p, "esp aim enable quick")
    switchRow(s1, "ESP Master", "Toggle all ESP visuals", "Enabled")
    switchRow(s1, "Aimbot", "Enable camera aim assist", "AimEnabled")

    groupTitle(p, "Stats")
    local s2 = section(p, "fps ping statistik")
    local statCard = Instance.new("Frame")
    statCard.Size = UDim2.new(1, 0, 0, 40)
    statCard.BackgroundColor3 = C_ROW
    statCard.BorderSizePixel = 0
    statCard.LayoutOrder = nextOrder()
    statCard.Parent = s2
    corner(statCard, 8)
    local fpsLbl = lbl(statCard, "FPS: -", 12, true, WHITE, UDim2.new(0.5, -10, 1, 0), UDim2.new(0, 12, 0, 0))
    local pingLbl = lbl(statCard, "Ping: - ms", 12, true, WHITE, UDim2.new(0.5, -10, 1, 0), UDim2.new(0.5, 0, 0, 0))

    local frames, last = 0, os.clock()
    track(RunService.Heartbeat:Connect(function() frames += 1 end))
    task.spawn(function()
        while gui.Parent do
            task.wait(1)
            local now = os.clock()
            local fps = math.floor(frames / (now - last) + 0.5)
            frames, last = 0, now
            local ms
            pcall(function() ms = Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
            if not ms then ms = lp:GetNetworkPing() * 1000 end
            if fpsLbl.Parent then fpsLbl.Text = "FPS: " .. fps end
            if pingLbl.Parent then pingLbl.Text = "Ping: " .. math.floor(ms + 0.5) .. " ms" end
        end
    end)

    groupTitle(p, "Hotkeys")
    local s3 = section(p, "hotkey unload end")
    local hotInfo = infoRow(s3, "Unload: End key or X button on title bar.")
    hotInfo.Text = "Unload: End key or X button on title bar."

    local s4 = section(p, "unload stop")
    buttonsRow(s4, {
        { "Unload Script", function()
            if genv.UniUnload then genv.UniUnload() end
        end, C_RED },
    })
end

do
    local p = pages.ESP
    groupTitle(p, "Player ESP")

    local s1 = section(p, "esp toggle master")
    switchRow(s1, "ESP Enabled", "Master switch for all visuals", "Enabled")

    local s2 = section(p, "box name health skeleton")
    switchRow(s2, "Show Box", "Draw 2D bounding box around players", "ShowBox")
    switchRow(s2, "Show Name", "Display player name and distance", "ShowName")
    switchRow(s2, "Show Health", "Health bar to the left of the box", "ShowHealth")
    switchRow(s2, "Show Skeleton", "Draw bone lines between joints", "ShowSkeleton")

    local s3 = section(p, "arrows tracers offscreen")
    switchRow(s3, "Show Arrows", "Off-screen indicators with distance", "ShowArrows")
    switchRow(s3, "Show Tracers", "Line from screen bottom to player", "ShowTracers")

    groupTitle(p, "Filters")
    local s4 = section(p, "team check color health wall")
    switchRow(s4, "Team Check", "Skip teammates", "TeamCheck")
    switchRow(s4, "Color by Health", "Box color reflects HP percentage", "ColorByHealth")
    switchRow(s4, "Skeleton Wall Check", "Fade skeleton when behind walls", "SkeletonWallCheck")

    groupTitle(p, "Distances")
    local s5 = section(p, "max distance range render")
    numRow(s5, "Max Distance", "Max meters to render ESP", "MaxDistance", 1500, 50, 5000)

    local s6 = section(p, "skeleton range distance")
    numRow(s6, "Skeleton Range", "Max meters to draw skeleton", "SkeletonDistance", 400, 50, 1500)
end

do
    local p = pages.Aim
    groupTitle(p, "Aimbot")

    local s1 = section(p, "aim enable toggle")
    switchRow(s1, "Aimbot Enabled", "Enable camera aim assist", "AimEnabled")

    groupTitle(p, "Target")
    local s2 = section(p, "aim part head torso random")
    local partDd = makeDropdown(s2, "Aim Part", function()
        return { "Head", "Torso", "Random" }
    end, function(name) CFG.AimPart = name end, CFG.AimPart)
    UI.dd.AimPart = partDd

    local s3 = section(p, "visible wall check raycast")
    switchRow(s3, "Visible Only", "Ignore players behind walls", "AimVisible")

    local s4 = section(p, "team check friendly aim")
    switchRow(s4, "Aim Team Check", "Skip teammates", "AimTeamCheck")
    switchRow(s4, "Aim to Friendly", "Allow aiming at friends list", "AimToFriendly")

    groupTitle(p, "Tuning")
    local s5 = section(p, "fov size field view pixel radius")
    numRow(s5, "FOV Size (px)", "FOV circle radius in pixels", "FovSize", 120, 10, 800)

    local s6 = section(p, "smoothness speed lerp")
    numRow(s6, "Smoothness", "1 = instant, 50 = slow pull", "Smoothness", 5, 1, 50)

    local s7 = section(p, "aim distance max range")
    numRow(s7, "Max Distance", "Max meters to acquire target", "AimDistance", 400, 50, 1000)

    groupTitle(p, "FOV Circle")
    local s8 = section(p, "show fov circle draw")
    switchRow(s8, "Show FOV", "Draw the FOV circle on screen", "ShowFov")

    local s9 = section(p, "fov circle thickness filled")
    numRow(s9, "FOV Thickness", "Circle outline width", "FOVThickness", 1, 1, 6)
    switchRow(s9, "FOV Filled", "Fill the FOV circle", "FOVFilled")
end

do
    local p = pages.TP
    groupTitle(p, "Teleport")

    local info = section(p, "teleport info")
    local inf = infoRow(info, "Instant = snap. Tween = smooth pull (slower but smoother).")
    inf.Text = "Instant = snap. Tween = smooth pull (slower but smoother)."

    local s1 = section(p, "target player pilih pemain")
    local targetDd = makeDropdown(s1, "Target Player", function()
        local out = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= lp then out[#out + 1] = pl.Name end
        end
        table.sort(out)
        return out
    end, function(name) State.TpTarget = name end)
    UI.dd.TpTarget = targetDd

    local s2 = section(p, "teleport type instant tween")
    local typeDd = makeDropdown(s2, "Teleport Type", function()
        return { "Instant", "Tween" }
    end, function(name) CFG.TpType = name end, CFG.TpType)
    UI.dd.TpType = typeDd

    local s3 = section(p, "teleport offset distance behind")
    numRow(s3, "Offset (studs)", "How far in front of target to land", "TpDistance", 3, 0, 20)

    local s4 = section(p, "teleport button action")
    buttonsRow(s4, {
        { "Teleport", function()
            local name = State.TpTarget
            if not name or name == "" then
                notify("Select a player first")
                return
            end
            local ok, msg = teleportToPlayer(name)
            notify(msg)
        end, C_ON },
    })

    local s5 = section(p, "teleport back to spawn")
    buttonsRow(s5, {
        { "Teleport to Spawn", function()
            local r = getHRP()
            if not r then notify("Character not ready") return end
            local sp = Workspace:FindFirstChildOfClass("SpawnLocation")
            if not sp then notify("No SpawnLocation in map") return end
            r.CFrame = sp.CFrame + Vector3.new(0, 5, 0)
            notify("Teleported to spawn")
        end, C_ROW },
    })
end

do
    local p = pages.Colors
    groupTitle(p, "ESP Colors")

    local s1 = section(p, "box color")
    colorPickerRow(s1, "Box Color", "BoxColor")

    local s2 = section(p, "name color")
    colorPickerRow(s2, "Name Color", "NameColor")

    local s3 = section(p, "skeleton color")
    colorPickerRow(s3, "Skeleton Color", "SkeletonColor")

    local s4 = section(p, "arrow color")
    colorPickerRow(s4, "Arrow Color", "ArrowColor")

    local s5 = section(p, "tracer color")
    colorPickerRow(s5, "Tracer Color", "TracerColor")

    local s6 = section(p, "friend color")
    colorPickerRow(s6, "Friend Color", "FriendColor")

    groupTitle(p, "Aim FOV")
    local s7 = section(p, "fov color")
    colorPickerRow(s7, "FOV Color", "FOVColor")
end

local rebuildFriendsList
do
    local p = pages.Friends
    groupTitle(p, "Player List")
    local info = section(p, "friends toggle click")
    local inf = infoRow(info, "Click a player to toggle friend. Friends are skipped by aim and drawn in Friend Color.")
    inf.Text = "Click a player to toggle friend. Friends are skipped by aim and drawn in Friend Color."

    local listSection = section(p, "player list")
    local listScroll = Instance.new("ScrollingFrame")
    listScroll.Size = UDim2.new(1, 0, 0, 260)
    listScroll.BackgroundTransparency = 1
    listScroll.BorderSizePixel = 0
    listScroll.ScrollBarThickness = 4
    listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    listScroll.LayoutOrder = nextOrder()
    listScroll.Parent = listSection
    local ll = Instance.new("UIListLayout", listScroll)
    ll.Padding = UDim.new(0, 4)
    ll.SortOrder = Enum.SortOrder.LayoutOrder
    local listPad = Instance.new("UIPadding", listScroll)
    listPad.PaddingBottom = UDim.new(0, 8)

    rebuildFriendsList = function()
        for _, c in ipairs(listScroll:GetChildren()) do
            if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
        end
        local shown = 0
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= lp then
                shown += 1
                local friend = isFriend(plr)
                local row = Instance.new("TextButton")
                row.Size = UDim2.new(1, 0, 0, 30)
                row.BackgroundColor3 = friend and Color3.fromRGB(35, 60, 40) or C_ROW
                row.Text = plr.Name .. "  (@" .. plr.DisplayName .. ")"
                row.TextColor3 = friend and Color3.fromRGB(140, 255, 140) or WHITE
                row.Font = Enum.Font.Gotham
                row.TextSize = 11
                row.TextXAlignment = Enum.TextXAlignment.Left
                row.AutoButtonColor = false
                row.LayoutOrder = shown
                row.Parent = listScroll
                corner(row, 6)
                Instance.new("UIPadding", row).PaddingLeft = UDim.new(0, 10)
                row.MouseButton1Click:Connect(function()
                    if isFriend(plr) then Friends[plr.UserId] = nil
                    else Friends[plr.UserId] = true end
                    rebuildFriendsList()
                end)
            end
        end
        if shown == 0 then
            local emptyLbl = Instance.new("TextLabel")
            emptyLbl.Size = UDim2.new(1, 0, 0, 30)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Text = "No other players in server."
            emptyLbl.TextColor3 = C_GRAY
            emptyLbl.Font = Enum.Font.Gotham
            emptyLbl.TextSize = 11
            emptyLbl.Parent = listScroll
        end
        listScroll.CanvasSize = UDim2.new(0, 0, 0, math.max(shown * 34, 36) + 8)
    end
    rebuildFriendsList()
    track(Players.PlayerAdded:Connect(function() task.wait(0.2) rebuildFriendsList() end))
    track(Players.PlayerRemoving:Connect(function() task.wait(0.2) rebuildFriendsList() end))
end

local CFG_DIR = "UniESP"
local CFG_FOLDER = CFG_DIR .. "/configs"
local AUTO_FILE = CFG_DIR .. "/autoload.txt"

local function cfgReady()
    return writefile and readfile and isfile and isfolder and makefolder and true or false
end
local function ensureDirs()
    if not isfolder(CFG_DIR) then makefolder(CFG_DIR) end
    if not isfolder(CFG_FOLDER) then makefolder(CFG_FOLDER) end
end
local function cleanName(n)
    return (tostring(n or ""):gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end
local function cfgPath(name) return CFG_FOLDER .. "/" .. name .. ".json" end

local Config = {}

function Config.list()
    local out = {}
    if not (cfgReady() and listfiles) then return out end
    pcall(function()
        ensureDirs()
        for _, path in ipairs(listfiles(CFG_FOLDER)) do
            local name = path:match("([^/\\]+)%.json$")
            if name then out[#out + 1] = name end
        end
    end)
    table.sort(out)
    return out
end

function Config.exists(name)
    return cfgReady() and name ~= "" and isfile(cfgPath(name)) or false
end

function Config.save(name)
    name = cleanName(name)
    if name == "" then return false, "Write a config name first" end
    if not cfgReady() then return false, "Executor has no file support" end
    local data = {}
    for _, k in ipairs(PERSIST) do data[k] = State[k] end
    data.Colors = {}
    for _, ck in ipairs(COLOR_KEYS) do data.Colors[ck] = colorToHex(State[ck]) end
    data.Friends = {}
    for uid, v in pairs(Friends) do data.Friends[tostring(uid)] = v end
    local okW, err = pcall(function()
        ensureDirs()
        writefile(cfgPath(name), HttpService:JSONEncode(data))
    end)
    return okW, okW and ("Saved: " .. name) or tostring(err)
end

function Config.load(name)
    name = cleanName(name)
    if name == "" then return false, "Select a config first" end
    if not cfgReady() then return false, "Executor has no file support" end
    if not isfile(cfgPath(name)) then return false, "Config not found: " .. name end
    local okR, data = pcall(function() return HttpService:JSONDecode(readfile(cfgPath(name))) end)
    if not okR or typeof(data) ~= "table" then return false, "Config file is corrupted" end
    for _, k in ipairs(PERSIST) do
        if data[k] ~= nil then State[k] = data[k] end
    end
    if type(data.Colors) == "table" then
        for _, ck in ipairs(COLOR_KEYS) do
            local c = hexToColor(data.Colors[ck])
            if c then State[ck] = c end
        end
    end
    if type(data.Friends) == "table" then
        Friends = {}
        for uid, v in pairs(data.Friends) do
            local n = tonumber(uid)
            if n and v then Friends[n] = true end
        end
    end
    for _, refresh in pairs(UI.switch) do pcall(refresh) end
    for k, box in pairs(UI.box) do
        if State[k] ~= nil then box.Text = tostring(State[k]) end
    end
    for _, refresh in pairs(UI.colors) do pcall(refresh) end
    if UI.dd.AimPart and State.AimPart then UI.dd.AimPart.setValue(State.AimPart) end
    if UI.dd.TpType and State.TpType then UI.dd.TpType.setValue(State.TpType) end
    if rebuildFriendsList then rebuildFriendsList() end
    return true, "Loaded: " .. name
end

function Config.getAuto()
    if cfgReady() and isfile(AUTO_FILE) then
        local n = cleanName(readfile(AUTO_FILE))
        if n ~= "" then return n end
    end
    return nil
end

function Config.clearAuto()
    if cfgReady() and delfile and isfile(AUTO_FILE) then pcall(delfile, AUTO_FILE) end
end

function Config.setAuto(name)
    name = cleanName(name)
    if name == "" then return false, "Select a config first" end
    if not Config.exists(name) then return false, "Save the config first" end
    local okW = pcall(function() ensureDirs(); writefile(AUTO_FILE, name) end)
    return okW, okW and ("Active: " .. name) or "Failed to save"
end

function Config.delete(name)
    name = cleanName(name)
    if name == "" then return false, "Select a config first" end
    if not (cfgReady() and delfile) then return false, "Executor has no file support" end
    if not isfile(cfgPath(name)) then return false, "Config not found: " .. name end
    local okD = pcall(delfile, cfgPath(name))
    if okD and Config.getAuto() == name then Config.clearAuto() end
    return okD, okD and ("Deleted: " .. name) or "Failed to delete"
end

function Config.autoload()
    local name = Config.getAuto()
    if name then
        local ok = Config.load(name)
        if ok then return name end
    end
    return nil
end

function Config.reset()
    for k, v in pairs(DEFAULT_CFG) do State[k] = v end
    Friends = {}
    for _, refresh in pairs(UI.switch) do pcall(refresh) end
    for k, box in pairs(UI.box) do
        if State[k] ~= nil then box.Text = tostring(State[k]) end
    end
    for _, refresh in pairs(UI.colors) do pcall(refresh) end
    if UI.dd.AimPart and State.AimPart then UI.dd.AimPart.setValue(State.AimPart) end
    if UI.dd.TpType and State.TpType then UI.dd.TpType.setValue(State.TpType) end
    if rebuildFriendsList then rebuildFriendsList() end
end

do
    local p = pages.Config
    groupTitle(p, "Profile")

    local s1 = section(p, "config name profile")
    local cfgName = textBoxRow(s1, "Config Name", "Write config name here")
    if State.SelectedConfig then cfgName.Text = State.SelectedConfig end

    local function pickName()
        local n = cleanName(cfgName.Text)
        if n == "" then n = State.SelectedConfig or "" end
        return n
    end

    local s2 = section(p, "select config pilih")
    local cfgDd = makeDropdown(s2, "Select Config", Config.list, function(name)
        State.SelectedConfig = name
        cfgName.Text = name
    end)
    UI.dd.ConfigSelect = cfgDd

    local s3 = section(p, "save load delete config")
    buttonsRow(s3, {
        { "Save Config", function()
            local name = pickName()
            if name == "" then notify("Write a config name first") return end
            local okS, msg = Config.save(name)
            notify(msg)
            if okS then State.SelectedConfig = name; cfgDd.setValue(name) end
        end },
        { "Load Config", function()
            local name = pickName()
            if name == "" then notify("Select a config first") return end
            local okL, msg = Config.load(name)
            notify(msg)
            if okL then State.SelectedConfig = name; cfgDd.setValue(name) end
        end },
        { "Delete Config", function()
            local name = pickName()
            if name == "" then notify("Select a config first") return end
            local okD, msg = Config.delete(name)
            notify(msg)
            if okD then State.SelectedConfig = nil; cfgDd.setValue(""); cfgName.Text = "" end
        end, C_RED },
    })

    groupTitle(p, "Auto Load Config")
    local s4 = section(p, "autoload status info")
    local autoInfo = infoRow(s4, "Inactive")
    local savedAuto = Config.getAuto()
    if savedAuto then autoInfo.Text = "Active: " .. savedAuto end

    local s5 = section(p, "autoload set delete")
    buttonsRow(s5, {
        { "Set", function()
            local name = pickName()
            if name == "" then notify("Select a config first") return end
            local okS, msg = Config.setAuto(name)
            autoInfo.Text = msg
        end },
        { "Delete", function()
            Config.clearAuto()
            autoInfo.Text = "Inactive"
        end, C_RED },
    })

    groupTitle(p, "Reset")
    local s6 = section(p, "reset defaults")
    buttonsRow(s6, {
        { "Reset All Settings", function()
            Config.reset()
            notify("Reset to defaults")
        end, C_RED },
    })
end

track(RunService.RenderStepped:Connect(function()
    pcall(renderTick)
end))

track(UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == CFG.UnloadKey then
        if genv.UniUnload then genv.UniUnload() end
    end
end))

genv.UniUnload = function()
    CFG.Enabled = false
    CFG.AimEnabled = false
    if tpTween then pcall(function() tpTween:Cancel() end) tpTween = nil end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    conns = {}
    pcall(cleanupESP)
    pcall(function() gui:Destroy() end)
    warn("[uni] unloaded")
end

closeBtn.MouseButton1Click:Connect(function() dlg.Visible = true end)
noBtn.MouseButton1Click:Connect(function() dlg.Visible = false end)
yesBtn.MouseButton1Click:Connect(function()
    if genv.UniUnload then genv.UniUnload() end
end)

gui.Destroying:Connect(function()
    pcall(cleanupESP)
end)

local autoName = Config.autoload()
if autoName then
    State.SelectedConfig = autoName
    if UI.dd.ConfigSelect then UI.dd.ConfigSelect.setValue(autoName) end
end

warn("[uni] loaded v1.5")

end)

if not okBoot then
    warn("[uni] BOOT ERROR - see above")
end
