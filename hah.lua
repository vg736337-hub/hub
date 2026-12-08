-- orlony ESP v8.0
-- v7.1 + curve smoothing, silent aim (raycast hook), config save/load,
-- color-by-health, skeleton wall-check, tracers, FOV tuning, friends,
-- aim-to-friendly, auto-reload on respawn.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

if not Drawing or not Drawing.new then
    warn("[orlony] Drawing API not available.")
    return
end
local DrawingNew = Drawing.new

local Player = Players.LocalPlayer
while not Player do Player = Players.LocalPlayer; task.wait(0.1) end

local Camera = Workspace.CurrentCamera
while not Camera do task.wait(); Camera = Workspace.CurrentCamera end

local CFG = {
    -- ESP
    Enabled = true, ShowBox = true, ShowName = true, ShowHealth = true,
    ShowSkeleton = true, ShowArrows = true, ShowTracers = false,
    MaxDistance = 1500, SkeletonDistance = 400,
    BoxColor = Color3.fromRGB(0, 255, 0),
    NameColor = Color3.fromRGB(255, 255, 255),
    SkeletonColor = Color3.fromRGB(255, 0, 0),
    ArrowColor = Color3.fromRGB(255, 200, 0),
    TracerColor = Color3.fromRGB(255, 100, 100),
    TeamCheck = false,
    ColorByHealth = false,
    SkeletonWallCheck = true,
    FriendColor = Color3.fromRGB(0, 255, 0),
    -- Aim
    AimEnabled = false, AimDistance = 400, AimFOV = 15, AimSmooth = 0.25,
    AimHead = true, AimVisible = true, AimTeamCheck = true, AimToFriendly = false,
    AimCurveSmooth = true,
    SilentAim = false,
    -- FOV circle
    FOVColor = Color3.fromRGB(255, 200, 0), FOVThickness = 1, FOVFilled = false,
    -- Meta
    UnloadKey = Enum.KeyCode.End,
    Friends = {},
}

local DEFAULT_CFG = {}
for k, v in pairs(CFG) do
    if type(v) ~= "table" then DEFAULT_CFG[k] = v end
end

local Drawings = {}
local Snapshots = {}
local connections = {}
local Actions = {}
local Binds = {}
local BindButtons = {}
local Refreshers = {}
local listeningFor = nil

local function addRefresher(fn) table.insert(Refreshers, fn) end

local function isFriend(plr)
    if not plr then return false end
    return CFG.Friends[plr.UserId] == true
end

table.insert(connections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    Camera = Workspace.CurrentCamera
end))

-- ===== Silent aim state (declared before anything that might use it) =====

local silentAimTargetPos = nil
local insideInternalRay = false
local orlonyOrigNamecall = nil

-- ===== Drawing helpers =====

local function newDrawing(cls)
    local d = DrawingNew(cls)
    d.Visible = false; d.Thickness = 1; d.Transparency = 1
    return d
end

local function destroyDrawing(d)
    if d and d.Remove then pcall(function() d:Remove() end) end
end

local function healthColor(hp, maxHp)
    local m = math.max(maxHp, 1)
    local r = hp / m
    if r > 0.6 then return Color3.fromRGB(0, 255, 0) end
    if r > 0.3 then return Color3.fromRGB(255, 165, 0) end
    return Color3.fromRGB(255, 0, 0)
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

-- ===== Character snapshot =====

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

local function setupPlayer(plr)
    if plr == Player or Drawings[plr] then return end
    Drawings[plr] = createDrawings()
    Snapshots[plr] = { conns = {}, charConns = {}, visible = true, lastVisCheck = 0 }
    local snap = Snapshots[plr]
    table.insert(snap.conns, plr.CharacterAdded:Connect(function(char) attachCharacter(plr, char) end))
    table.insert(snap.conns, plr.CharacterRemoving:Connect(function() clearCharSnapshot(plr) end))
    if plr.Character then attachCharacter(plr, plr.Character) end
end

for _, plr in ipairs(Players:GetPlayers()) do setupPlayer(plr) end
table.insert(connections, Players.PlayerAdded:Connect(function(plr)
    setupPlayer(plr)
    if rebuildFriendsList then rebuildFriendsList() end
end))
table.insert(connections, Players.PlayerRemoving:Connect(function(plr)
    pcall(removeESP, plr)
    if rebuildFriendsList then rebuildFriendsList() end
end))

-- ===== Projection helpers =====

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

-- ===== Ray compatibility =====

local rayFilterType = nil
if Enum.RaycastFilterType.Exclude then
    rayFilterType = Enum.RaycastFilterType.Exclude
elseif Enum.RaycastFilterType.Blacklist then
    rayFilterType = Enum.RaycastFilterType.Blacklist
end

local function makeRayParams()
    local rp = RaycastParams.new()
    if rayFilterType then rp.FilterType = rayFilterType end
    local myChar = Player.Character
    rp.FilterDescendantsInstances = myChar and {myChar} or {}
    return rp
end

local function safeRaycast(origin, direction, params)
    insideInternalRay = true
    local r = Workspace:Raycast(origin, direction, params)
    insideInternalRay = false
    return r
end

-- ===== Render one player =====

local function renderPlayer(plr)
    local data = Drawings[plr]; local snap = Snapshots[plr]
    if not data or not snap then return end
    local hrp = snap.hrp; local hum = snap.hum
    if not hrp or not hum then hideAll(data); return end
    local hp = hum.Health
    if hp <= 0 then hideAll(data); return end
    if CFG.TeamCheck and plr.Team ~= nil and plr.Team == Player.Team then hideAll(data); return end

    local friend = isFriend(plr)
    local maxHp = math.max(hum.MaxHealth, 1)
    local boxColor, nameColor, skelColor, arrowColor, tracerColor
    if friend then
        boxColor = CFG.FriendColor; nameColor = CFG.FriendColor
        skelColor = CFG.FriendColor; arrowColor = CFG.FriendColor
        tracerColor = CFG.FriendColor
    else
        if CFG.ColorByHealth then
            local hc = healthColor(hp, maxHp)
            boxColor = hc; nameColor = hc; arrowColor = hc; tracerColor = hc
        else
            boxColor = CFG.BoxColor; nameColor = CFG.NameColor
            arrowColor = CFG.ArrowColor; tracerColor = CFG.TracerColor
        end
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

-- ===== Aimbot + Silent aim =====

local aimCircle = DrawingNew("Circle")
aimCircle.Visible = false
aimCircle.Thickness = 1
aimCircle.NumSides = 60
aimCircle.Radius = 100
aimCircle.Filled = false
aimCircle.Transparency = 0.7
aimCircle.Color = Color3.fromRGB(255, 200, 0)

local mouseOverrideUntil = 0
local lastAimTarget = nil
local lastAimTargetPlayer = nil
local lastAimAcquiredAt = 0
local AIM_STICKY_TIMEOUT = 1.5
local currentAimTarget = nil
local currentAimTargetPlayer = nil

local function targetStillValid(part, plr)
    if not part or not part.Parent then return false end
    local snap = Snapshots[plr]
    if not snap or not snap.hum then return false end
    if snap.hum.Health <= 0 then return false end
    return true
end

local function getAimTarget()
    if lastAimTarget and lastAimTargetPlayer and targetStillValid(lastAimTarget, lastAimTargetPlayer) then
        if tick() - lastAimAcquiredAt < AIM_STICKY_TIMEOUT then
            local camPos = Camera.CFrame.Position
            local camLook = Camera.CFrame.LookVector
            local d = lastAimTarget.Position - camPos
            if d.Magnitude > 0.1 then
                local angle = math.acos(math.clamp(camLook:Dot(d.Unit), -1, 1))
                if angle <= math.rad(CFG.AimFOV) then
                    local ok = true
                    if CFG.AimVisible then
                        local snap = Snapshots[lastAimTargetPlayer]
                        local result = safeRaycast(camPos, d, makeRayParams())
                        ok = (not result) or result.Instance:IsDescendantOf(snap.char)
                    end
                    if ok then return lastAimTarget, lastAimTargetPlayer end
                end
            end
        end
    end

    local camPos = Camera.CFrame.Position
    local camLook = Camera.CFrame.LookVector
    local fovRad = math.rad(CFG.AimFOV)
    local maxD = CFG.AimDistance
    local bestTarget, bestPlayer, bestAngle = nil, nil, fovRad
    local rp = makeRayParams()

    for plr, snap in pairs(Snapshots) do
        if plr ~= Player and snap.char and snap.hrp and snap.hum and snap.hum.Health > 0 then
            local skip = false
            if isFriend(plr) and not CFG.AimToFriendly then skip = true end
            if CFG.AimTeamCheck and plr.Team ~= nil and plr.Team == Player.Team then skip = true end
            if not skip then
                local aimPart
                if CFG.AimHead then aimPart = snap.head
                else aimPart = snap.char:FindFirstChild("UpperTorso") or snap.char:FindFirstChild("Torso") or snap.hrp end
                if aimPart then
                    local d = aimPart.Position - camPos
                    local dist = d.Magnitude
                    if dist <= maxD and dist > 0.1 then
                        local angle = math.acos(math.clamp(camLook:Dot(d.Unit), -1, 1))
                        if angle <= bestAngle then
                            local visible = true
                            if CFG.AimVisible then
                                local result = safeRaycast(camPos, d, rp)
                                visible = (not result) or result.Instance:IsDescendantOf(snap.char)
                            end
                            if visible then
                                bestTarget, bestPlayer, bestAngle = aimPart, plr, angle
                            end
                        end
                    end
                end
            end
        end
    end
    return bestTarget, bestPlayer
end

local function tickAim()
    if not Camera then return end
    if not CFG.AimEnabled and not CFG.SilentAim then
        currentAimTarget = nil; currentAimTargetPlayer = nil
        lastAimTarget = nil; lastAimTargetPlayer = nil
        silentAimTargetPos = nil
        if aimCircle.Visible then aimCircle.Visible = false end
        return
    end
    if tick() < mouseOverrideUntil then
        if aimCircle.Visible then aimCircle.Visible = false end
        currentAimTarget = nil; currentAimTargetPlayer = nil
        silentAimTargetPos = nil
        return
    end

    local vs = screenSize()
    aimCircle.Visible = true
    aimCircle.Position = Vector2.new(vs.X / 2, vs.Y / 2)
    aimCircle.Color = CFG.FOVColor
    aimCircle.Thickness = CFG.FOVThickness
    aimCircle.Filled = CFG.FOVFilled
    local camFovRad = math.rad(Camera.FieldOfView)
    local aimRad = math.rad(CFG.AimFOV)
    aimCircle.Radius = math.tan(aimRad) * (vs.Y / 2) / math.tan(camFovRad / 2)

    local target, targetPlr = getAimTarget()
    currentAimTarget = target; currentAimTargetPlayer = targetPlr

    if target and target.Parent then
        silentAimTargetPos = target.Position

        if CFG.AimEnabled then
            local camPos = Camera.CFrame.Position
            local delta = target.Position - camPos
            if delta.Magnitude > 0.01 then
                local desired = CFrame.lookAt(camPos, camPos + delta.Unit)
                local base = math.clamp(CFG.AimSmooth, 0, 0.95)
                local alpha
                if CFG.AimCurveSmooth then
                    local camLook = Camera.CFrame.LookVector
                    local remaining = math.acos(math.clamp(camLook:Dot(delta.Unit), -1, 1))
                    local norm = math.clamp(remaining / math.rad(CFG.AimFOV), 0, 1)
                    alpha = (1 - base) * (0.4 + 0.6 * norm)
                else
                    alpha = 1 - base
                end
                Camera.CFrame = Camera.CFrame:Lerp(desired, alpha)
                lastAimTarget = target
                lastAimTargetPlayer = targetPlr
                lastAimAcquiredAt = tick()
            end
        end
    else
        silentAimTargetPos = nil
        lastAimTarget = nil; lastAimTargetPlayer = nil
    end
end

-- ===== Silent aim hook install =====

local function installSilentHook()
    if orlonyOrigNamecall then return end
    if not hookmetamethod or not getnamecallmethod then
        warn("[orlony] silent aim: hookmetamethod unavailable, feature disabled")
        return
    end
    local ok, old = pcall(hookmetamethod, game, "__namecall", function(self, ...)
        if getnamecallmethod() == "Raycast" and not insideInternalRay and CFG.SilentAim and silentAimTargetPos then
            local origin, direction, params = ...
            if origin and direction and typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 0.1 then
                local newDir = silentAimTargetPos - origin
                if newDir.Magnitude > 0.1 then
                    if direction.Unit:Dot(newDir.Unit) > 0.5 then
                        return old(self, origin, newDir, params)
                    end
                end
            end
        end
        return old(self, ...)
    end)
    if ok then
        orlonyOrigNamecall = old
    else
        warn("[orlony] silent aim hook failed")
    end
end
installSilentHook()

-- ===== Overlay =====

local overlaySig = ""

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "orlonyESP_v8"; ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; ScreenGui.IgnoreGuiInset = true
pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ScreenGui.Parent then ScreenGui.Parent = Player:WaitForChild("PlayerGui") end

local OverlayFrame = Instance.new("Frame")
OverlayFrame.Size = UDim2.new(0, 190, 0, 40)
OverlayFrame.Position = UDim2.new(1, -210, 0, 20)
OverlayFrame.BackgroundColor3 = Color3.fromRGB(16, 14, 22)
OverlayFrame.BackgroundTransparency = 0.15
OverlayFrame.BorderSizePixel = 0
OverlayFrame.Visible = false
OverlayFrame.Active = false
OverlayFrame.Parent = ScreenGui
local OfC = Instance.new("UICorner"); OfC.CornerRadius = UDim.new(0, 8); OfC.Parent = OverlayFrame
local OfStroke = Instance.new("UIStroke"); OfStroke.Color = Color3.fromRGB(180, 130, 255); OfStroke.Thickness = 1; OfStroke.Transparency = 0.5; OfStroke.Parent = OverlayFrame

local OverlayText = Instance.new("TextLabel")
OverlayText.Size = UDim2.new(1, -16, 1, -12)
OverlayText.Position = UDim2.new(0, 8, 0, 6)
OverlayText.BackgroundTransparency = 1
OverlayText.Font = Enum.Font.Code
OverlayText.TextSize = 12
OverlayText.TextColor3 = Color3.fromRGB(210, 210, 230)
OverlayText.TextXAlignment = Enum.TextXAlignment.Left
OverlayText.TextYAlignment = Enum.TextYAlignment.Top
OverlayText.RichText = true
OverlayText.Parent = OverlayFrame

local aimSubNames = { aim_head=true, aim_visible=true, aim_team=true, aim_to_friendly=true, aim_curve=true }

local function refreshOverlay()
    local lines = {}
    for name, a in pairs(Actions) do
        if a.get() then
            local skip = false
            if name ~= "esp_enabled" and name:sub(1, 4) == "esp_" and not CFG.Enabled then skip = true end
            if aimSubNames[name] and not CFG.AimEnabled and not CFG.SilentAim then skip = true end
            if not skip then
                local key = Binds[name]
                if key then table.insert(lines, {a.label, key.Name}) end
            end
        end
    end
    table.sort(lines, function(x, y) return x[1] < y[1] end)
    local parts = {}
    for _, ln in ipairs(lines) do
        table.insert(parts, ln[1] .. "  <font color='#b08aff'>" .. ln[2] .. "</font>")
    end
    local text = table.concat(parts, "\n")
    if text == overlaySig then return end
    overlaySig = text
    if #lines == 0 then OverlayFrame.Visible = false; return end
    OverlayFrame.Visible = true
    OverlayText.Text = text
    OverlayFrame.Size = UDim2.new(0, 190, 0, #lines * 17 + 12)
end

-- ===== Toast =====

local Toast = Instance.new("TextLabel")
Toast.Size = UDim2.new(0, 260, 0, 32)
Toast.Position = UDim2.new(0.5, -130, 1, -60)
Toast.BackgroundColor3 = Color3.fromRGB(24, 20, 34)
Toast.BackgroundTransparency = 0.1
Toast.TextColor3 = Color3.fromRGB(220, 220, 240)
Toast.TextSize = 13
Toast.Font = Enum.Font.GothamBold
Toast.BorderSizePixel = 0
Toast.Visible = false
Toast.Parent = ScreenGui
local TC = Instance.new("UICorner"); TC.CornerRadius = UDim.new(0, 8); TC.Parent = Toast

local toastToken = 0
local function showToast(msg)
    toastToken = toastToken + 1
    local myToken = toastToken
    Toast.Text = msg
    Toast.Visible = true
    Toast.TextTransparency = 0
    Toast.BackgroundTransparency = 0.1
    task.delay(2, function()
        if toastToken == myToken then Toast.Visible = false end
    end)
end

-- ===== Bind helpers =====

local function bindText(key)
    if not key then return "—" end
    return key.Name
end

local function refreshBindButtons()
    for _, fn in pairs(BindButtons) do fn() end
end

local function refreshUI()
    for _, fn in ipairs(Refreshers) do pcall(fn) end
    refreshBindButtons()
    refreshOverlay()
end

-- ===== Main render loop =====

local errLogged = {}
local wasEnabled = true

table.insert(connections, RunService.RenderStepped:Connect(function()
    if not Camera then return end
    local md = UserInputService:GetMouseDelta()
    if md.Magnitude > 3 then mouseOverrideUntil = tick() + 0.25 end
    pcall(tickAim)
    if not CFG.Enabled then
        if wasEnabled then
            for _, data in pairs(Drawings) do hideAll(data) end
            wasEnabled = false
        end
        return
    end
    wasEnabled = true
    for plr in pairs(Drawings) do
        local ok, err = pcall(renderPlayer, plr)
        if not ok and not errLogged[plr] then
            errLogged[plr] = true
            warn("[orlony] render error for " .. tostring(plr) .. ": " .. tostring(err))
        end
    end
end))

-- ===== GUI base =====

local Icon = Instance.new("TextButton")
Icon.Size = UDim2.new(0, 50, 0, 50)
Icon.Position = UDim2.new(0, 20, 0, 120)
Icon.BackgroundColor3 = Color3.fromRGB(20, 18, 28)
Icon.BorderSizePixel = 0
Icon.Text = "◈"
Icon.TextColor3 = Color3.fromRGB(180, 130, 255)
Icon.TextSize = 30
Icon.Font = Enum.Font.GothamBold
Icon.AutoButtonColor = false
Icon.Active = true
Icon.Parent = ScreenGui
local IC = Instance.new("UICorner"); IC.CornerRadius = UDim.new(0, 14); IC.Parent = Icon
local IS = Instance.new("UIStroke"); IS.Color = Color3.fromRGB(180, 130, 255); IS.Thickness = 1.5; IS.Transparency = 0.2; IS.Parent = Icon

local iconDragging, iconStartMouse, iconLastMouse, iconStartPos, iconTotalMoved = false, nil, nil, nil, 0

table.insert(connections, Icon.MouseButton1Down:Connect(function()
    iconDragging = true
    iconStartMouse = UserInputService:GetMouseLocation()
    iconLastMouse = iconStartMouse
    iconStartPos = Icon.Position
    iconTotalMoved = 0
end))

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
    if iconDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local cur = UserInputService:GetMouseLocation()
        iconTotalMoved = iconTotalMoved + (cur - iconLastMouse).Magnitude
        iconLastMouse = cur
        local delta = cur - iconStartMouse
        Icon.Position = UDim2.new(
            iconStartPos.X.Scale, iconStartPos.X.Offset + delta.X,
            iconStartPos.Y.Scale, iconStartPos.Y.Offset + delta.Y
        )
    end
end))

local Menu = Instance.new("Frame")
Menu.Size = UDim2.new(0, 420, 0, 560)
Menu.Position = UDim2.new(0, 90, 0, 50)
Menu.BackgroundColor3 = Color3.fromRGB(16, 14, 22)
Menu.BorderSizePixel = 0; Menu.Visible = false; Menu.Active = true
Menu.Parent = ScreenGui
local MC = Instance.new("UICorner"); MC.CornerRadius = UDim.new(0, 14); MC.Parent = Menu
local MS = Instance.new("UIStroke"); MS.Color = Color3.fromRGB(180, 130, 255); MS.Thickness = 1; MS.Transparency = 0.4; MS.Parent = Menu

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if iconDragging and iconTotalMoved < 5 then Menu.Visible = not Menu.Visible end
        iconDragging = false
    end
end))

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 44)
Header.BackgroundColor3 = Color3.fromRGB(24, 20, 34)
Header.BorderSizePixel = 0; Header.Parent = Menu
local HC = Instance.new("UICorner"); HC.CornerRadius = UDim.new(0, 14); HC.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -60, 1, 0); Title.Position = UDim2.new(0, 16, 0, 0)
Title.BackgroundTransparency = 1; Title.Text = "orlony v8"
Title.TextColor3 = Color3.fromRGB(180, 130, 255); Title.TextSize = 20
Title.Font = Enum.Font.GothamBold; Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30); CloseBtn.Position = UDim2.new(1, -38, 0, 7)
CloseBtn.BackgroundColor3 = Color3.fromRGB(60, 25, 35); CloseBtn.Text = "×"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255); CloseBtn.TextSize = 18
CloseBtn.Font = Enum.Font.GothamBold; CloseBtn.BorderSizePixel = 0; CloseBtn.Parent = Header
local CBC = Instance.new("UICorner"); CBC.CornerRadius = UDim.new(0, 8); CBC.Parent = CloseBtn

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 36); TabBar.Position = UDim2.new(0, 10, 0, 52)
TabBar.BackgroundColor3 = Color3.fromRGB(22, 19, 30); TabBar.BorderSizePixel = 0; TabBar.Parent = Menu
local TBC = Instance.new("UICorner"); TBC.CornerRadius = UDim.new(0, 8); TBC.Parent = TabBar

local TabLayout = Instance.new("UIListLayout")
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 3)
TabLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabLayout.Parent = TabBar

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -20, 1, -160)
Content.Position = UDim2.new(0, 10, 0, 96)
Content.BackgroundColor3 = Color3.fromRGB(18, 15, 25)
Content.BorderSizePixel = 0; Content.Parent = Menu
local CC = Instance.new("UICorner"); CC.CornerRadius = UDim.new(0, 8); CC.Parent = Content

local Pages = {}

local function makePage(name)
    local sc = Instance.new("ScrollingFrame")
    sc.Name = name .. "Page"
    sc.Size = UDim2.new(1, 0, 1, 0)
    sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0
    sc.ScrollBarThickness = 6
    sc.ScrollBarImageColor3 = Color3.fromRGB(180, 130, 255)
    sc.ScrollingDirection = Enum.ScrollingDirection.Y
    sc.CanvasSize = UDim2.new(0, 0, 0, 500)
    sc.Visible = false; sc.Parent = Content
    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6)
    pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)
    pad.Parent = sc
    local lay = Instance.new("UIListLayout")
    lay.Padding = UDim.new(0, 6); lay.SortOrder = Enum.SortOrder.LayoutOrder
    lay.Parent = sc
    Pages[name] = sc
    return sc
end

local function finalizePage(sc)
    local lay = sc:FindFirstChildOfClass("UIListLayout")
    local pad = sc:FindFirstChildOfClass("UIPadding")
    if not lay then return end
    local topPad = pad and pad.PaddingTop.Offset or 0
    local botPad = pad and pad.PaddingBottom.Offset or 0
    local order, totalH, count = 0, topPad + botPad, 0
    for _, c in ipairs(sc:GetChildren()) do
        if c:IsA("GuiObject") then
            order = order + 1
            c.LayoutOrder = order
            totalH = totalH + c.Size.Y.Offset
            count = count + 1
        end
    end
    if count > 0 then totalH = totalH + lay.Padding.Offset * (count - 1) end
    sc.CanvasSize = UDim2.new(0, 0, 0, totalH + 10)
end

local function switchTab(name)
    for n, page in pairs(Pages) do page.Visible = (n == name) end
    for _, btn in pairs(TabBar:GetChildren()) do
        if btn:IsA("TextButton") then
            local active = btn.Name == name .. "Tab"
            TweenService:Create(btn, TweenInfo.new(0.15), {
                BackgroundColor3 = active and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(35, 30, 48),
                TextColor3 = active and Color3.fromRGB(20, 18, 28) or Color3.fromRGB(200, 200, 210),
            }):Play()
        end
    end
end

local function makeTab(name)
    local btn = Instance.new("TextButton")
    btn.Name = name .. "Tab"
    btn.Size = UDim2.new(0, 70, 0, 28)
    btn.BackgroundColor3 = Color3.fromRGB(35, 30, 48)
    btn.Text = name
    btn.TextColor3 = Color3.fromRGB(200, 200, 210)
    btn.TextSize = 11; btn.Font = Enum.Font.GothamBold
    btn.BorderSizePixel = 0; btn.AutoButtonColor = false
    btn.Parent = TabBar
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = btn
    table.insert(connections, btn.MouseButton1Click:Connect(function() switchTab(name) end))
end

local function makeLabel(text, parent)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 20); lbl.BackgroundTransparency = 1
    lbl.Text = text; lbl.TextColor3 = Color3.fromRGB(160, 150, 180)
    lbl.TextSize = 11; lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = parent
end

local function makeToggle(actionName, text, getter, setter, parent)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 34)
    btn.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    btn.Text = ""; btn.BorderSizePixel = 0; btn.AutoButtonColor = false
    btn.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = btn

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -140, 1, 0); lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240); lbl.TextSize = 11
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = btn

    local bindBtn = Instance.new("TextButton")
    bindBtn.Size = UDim2.new(0, 44, 0, 22)
    bindBtn.Position = UDim2.new(1, -96, 0.5, -11)
    bindBtn.BackgroundColor3 = Color3.fromRGB(40, 35, 55)
    bindBtn.Text = bindText(Binds[actionName])
    bindBtn.TextColor3 = Color3.fromRGB(180, 170, 220)
    bindBtn.TextSize = 10; bindBtn.Font = Enum.Font.GothamBold
    bindBtn.BorderSizePixel = 0; bindBtn.AutoButtonColor = false
    bindBtn.Parent = btn
    local bbc = Instance.new("UICorner"); bbc.CornerRadius = UDim.new(0, 5); bbc.Parent = bindBtn

    BindButtons[actionName] = function()
        if listeningFor == actionName then
            bindBtn.Text = "..."
            bindBtn.TextColor3 = Color3.fromRGB(255, 200, 100)
        else
            bindBtn.Text = bindText(Binds[actionName])
            bindBtn.TextColor3 = Color3.fromRGB(180, 170, 220)
        end
    end

    bindBtn.MouseButton1Click:Connect(function()
        listeningFor = (listeningFor == actionName) and nil or actionName
        refreshBindButtons()
    end)
    bindBtn.MouseButton2Click:Connect(function()
        Binds[actionName] = nil
        refreshBindButtons(); refreshOverlay()
    end)

    local box = Instance.new("Frame")
    box.Size = UDim2.new(0, 38, 0, 20); box.Position = UDim2.new(1, -48, 0.5, -10)
    box.BackgroundColor3 = getter() and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(50, 45, 60)
    box.BorderSizePixel = 0; box.Parent = btn
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = box
    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 16, 0, 16)
    dot.Position = getter() and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255); dot.BorderSizePixel = 0; dot.Parent = box
    local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1, 0); dc.Parent = dot

    local function updateVisual()
        local a = getter()
        TweenService:Create(box, TweenInfo.new(0.15), {BackgroundColor3 = a and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(50, 45, 60)}):Play()
        TweenService:Create(dot, TweenInfo.new(0.15), {Position = a and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)}):Play()
    end

    Actions[actionName] = {
        get = getter,
        set = function(v) setter(v); updateVisual(); refreshOverlay() end,
        label = text,
    }
    addRefresher(updateVisual)

    btn.MouseButton1Click:Connect(function()
        Actions[actionName].set(not getter())
    end)
end

local function makeSlider(text, min, max, getter, setter, parent, format)
    format = format or function(v) return tostring(math.floor(v)) end
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 48)
    frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    frame.BorderSizePixel = 0; frame.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = frame
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 0, 22); lbl.Position = UDim2.new(0, 12, 0, 4)
    lbl.BackgroundTransparency = 1; lbl.Text = text .. ": " .. format(getter())
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240); lbl.TextSize = 12
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -24, 0, 6); bar.Position = UDim2.new(0, 12, 0, 32)
    bar.BackgroundColor3 = Color3.fromRGB(50, 45, 60); bar.BorderSizePixel = 0; bar.Parent = frame
    local barc = Instance.new("UICorner"); barc.CornerRadius = UDim.new(1, 0); barc.Parent = bar
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((getter() - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(180, 130, 255); fill.BorderSizePixel = 0; fill.Parent = bar
    local fillc = Instance.new("UICorner"); fillc.CornerRadius = UDim.new(1, 0); fillc.Parent = fill
    local drag = false
    local function upd(mx)
        local rel = math.clamp((mx - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        local val = min + rel * (max - min)
        setter(val); fill.Size = UDim2.new(rel, 0, 1, 0)
        lbl.Text = text .. ": " .. format(val)
    end
    table.insert(connections, bar.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            drag = true; upd(inp.Position.X)
        end
    end))
    table.insert(connections, UserInputService.InputChanged:Connect(function(inp)
        if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            upd(inp.Position.X)
        end
    end))
    table.insert(connections, UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then drag = false end
    end))
    addRefresher(function()
        local v = getter()
        local rel = (v - min) / (max - min)
        fill.Size = UDim2.new(rel, 0, 1, 0)
        lbl.Text = text .. ": " .. format(v)
    end)
end

local function makeColorWheel(text, getter, setter, parent)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 260)
    frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    frame.BorderSizePixel = 0; frame.Parent = parent
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(0, 7); fc.Parent = frame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 0, 24); lbl.Position = UDim2.new(0, 12, 0, 2)
    lbl.BackgroundTransparency = 1; lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240); lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame

    local preview = Instance.new("Frame")
    preview.Size = UDim2.new(0, 24, 0, 24); preview.Position = UDim2.new(1, -36, 0, 2)
    preview.BackgroundColor3 = getter(); preview.BorderSizePixel = 0; preview.Parent = frame
    local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 4); pc.Parent = preview

    local wheelSize = 140
    local wheel = Instance.new("Frame")
    wheel.Size = UDim2.new(0, wheelSize, 0, wheelSize)
    wheel.Position = UDim2.new(0.5, -wheelSize / 2, 0, 30)
    wheel.BackgroundColor3 = Color3.fromRGB(18, 15, 25)
    wheel.BorderSizePixel = 0; wheel.ClipsDescendants = false; wheel.Parent = frame
    local wc = Instance.new("UICorner"); wc.CornerRadius = UDim.new(1, 0); wc.Parent = wheel

    local N = 120
    local segSize = 12
    local ringRadius = wheelSize / 2 - segSize / 2 - 2
    local cx, cy = wheelSize / 2, wheelSize / 2
    for i = 0, N - 1 do
        local a = (i / N) * math.pi * 2
        local seg = Instance.new("Frame")
        seg.Size = UDim2.new(0, segSize, 0, segSize)
        seg.Position = UDim2.new(0, cx + math.cos(a) * ringRadius - segSize / 2, 0, cy + math.sin(a) * ringRadius - segSize / 2)
        seg.BackgroundColor3 = Color3.fromHSV(i / N, 1, 1)
        seg.BorderSizePixel = 0
        seg.Rotation = math.deg(a)
        seg.Parent = wheel
        local sc = Instance.new("UICorner"); sc.CornerRadius = UDim.new(1, 0); sc.Parent = seg
    end

    local cursorSize = 14
    local cursor = Instance.new("Frame")
    cursor.Size = UDim2.new(0, cursorSize, 0, cursorSize)
    cursor.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    cursor.BorderSizePixel = 0; cursor.ZIndex = 5; cursor.Parent = wheel
    local cc2 = Instance.new("UICorner"); cc2.CornerRadius = UDim.new(1, 0); cc2.Parent = cursor
    local cstroke = Instance.new("UIStroke"); cstroke.Color = Color3.fromRGB(0, 0, 0); cstroke.Thickness = 2; cstroke.Parent = cursor

    local initColor = getter()
    local ih, is_, iv = initColor:ToHSV()
    local state = { h = ih, s = is_, v = iv }

    local function positionCursor()
        local a = state.h * math.pi * 2
        cursor.Position = UDim2.new(0, cx + math.cos(a) * ringRadius - cursorSize / 2, 0, cy + math.sin(a) * ringRadius - cursorSize / 2)
    end

    local function apply()
        local col = Color3.fromHSV(state.h, state.s, state.v)
        setter(col)
        preview.BackgroundColor3 = col
        cursor.BackgroundColor3 = col
        positionCursor()
    end

    positionCursor()
    cursor.BackgroundColor3 = initColor

    local wheelDragging = false
    local function setHueFromMouse(mx, my)
        local rel = wheel.AbsolutePosition
        local dx = mx - (rel.X + wheelSize / 2)
        local dy = my - (rel.Y + wheelSize / 2)
        if dx == 0 and dy == 0 then return end
        local ang = math.atan2(dy, dx)
        if ang < 0 then ang = ang + math.pi * 2 end
        state.h = ang / (math.pi * 2)
        apply()
    end
    table.insert(connections, wheel.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            wheelDragging = true; setHueFromMouse(inp.Position.X, inp.Position.Y)
        end
    end))
    table.insert(connections, UserInputService.InputChanged:Connect(function(inp)
        if wheelDragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            setHueFromMouse(inp.Position.X, inp.Position.Y)
        end
    end))
    table.insert(connections, UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            wheelDragging = false
        end
    end))

    local miniRefreshers = {}

    local function makeMiniSlider(yPos, labelText, getVal, setVal)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -24, 0, 24); row.Position = UDim2.new(0, 12, 0, yPos)
        row.BackgroundTransparency = 1; row.Parent = frame
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(0, 14, 1, 0); l.BackgroundTransparency = 1
        l.Text = labelText; l.TextColor3 = Color3.fromRGB(180, 170, 200)
        l.TextSize = 11; l.Font = Enum.Font.GothamBold; l.Parent = row
        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, -60, 0, 6); bar.Position = UDim2.new(0, 20, 0.5, -3)
        bar.BackgroundColor3 = Color3.fromRGB(50, 45, 60); bar.BorderSizePixel = 0; bar.Parent = row
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bar
        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(getVal(), 0, 1, 0); fill.BackgroundColor3 = Color3.fromRGB(180, 130, 255)
        fill.BorderSizePixel = 0; fill.Parent = bar
        local fc2 = Instance.new("UICorner"); fc2.CornerRadius = UDim.new(1, 0); fc2.Parent = fill
        local vLbl = Instance.new("TextLabel")
        vLbl.Size = UDim2.new(0, 32, 1, 0); vLbl.Position = UDim2.new(1, -34, 0, 0)
        vLbl.BackgroundTransparency = 1; vLbl.Text = tostring(math.floor(getVal() * 100)) .. "%"
        vLbl.TextColor3 = Color3.fromRGB(180, 170, 200); vLbl.TextSize = 11
        vLbl.Font = Enum.Font.GothamBold; vLbl.Parent = row
        local d = false
        local function upd(mx)
            local rel = math.clamp((mx - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
            fill.Size = UDim2.new(rel, 0, 1, 0)
            vLbl.Text = tostring(math.floor(rel * 100)) .. "%"
            setVal(rel); apply()
        end
        table.insert(connections, bar.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                d = true; upd(inp.Position.X)
            end
        end))
        table.insert(connections, UserInputService.InputChanged:Connect(function(inp)
            if d and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
                upd(inp.Position.X)
            end
        end))
        table.insert(connections, UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then d = false end
        end))
        table.insert(miniRefreshers, function()
            local val = getVal()
            fill.Size = UDim2.new(val, 0, 1, 0)
            vLbl.Text = tostring(math.floor(val * 100)) .. "%"
        end)
    end
    makeMiniSlider(30 + wheelSize + 6, "S", function() return state.s end, function(x) state.s = x end)
    makeMiniSlider(30 + wheelSize + 6 + 26, "V", function() return state.v end, function(x) state.v = x end)

    addRefresher(function()
        local c = getter()
        state.h, state.s, state.v = c:ToHSV()
        preview.BackgroundColor3 = c
        cursor.BackgroundColor3 = c
        positionCursor()
        for _, fn in ipairs(miniRefreshers) do fn() end
    end)
end

-- ===== FRIENDS list container =====

local FriendsListContent = nil
local FriendsListScroll = nil

function rebuildFriendsList()
    if not FriendsListContent then return end
    for _, c in ipairs(FriendsListContent:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    local shown = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= Player then
            shown = shown + 1
            local friend = isFriend(plr)
            local row = Instance.new("TextButton")
            row.Size = UDim2.new(1, 0, 0, 30)
            row.BackgroundColor3 = friend and Color3.fromRGB(35, 60, 40) or Color3.fromRGB(26, 22, 36)
            row.Text = plr.Name
            row.TextColor3 = friend and Color3.fromRGB(140, 255, 140) or Color3.fromRGB(220, 220, 235)
            row.TextSize = 12
            row.Font = Enum.Font.Gotham
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.BorderSizePixel = 0
            row.AutoButtonColor = false
            row.Parent = FriendsListContent
            local pad = Instance.new("UIPadding")
            pad.PaddingLeft = UDim.new(0, 12); pad.Parent = row
            local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 6); rc.Parent = row
            row.MouseButton1Click:Connect(function()
                if isFriend(plr) then CFG.Friends[plr.UserId] = nil
                else CFG.Friends[plr.UserId] = true end
                rebuildFriendsList()
                refreshOverlay()
            end)
        end
    end
    if shown == 0 then
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 0, 30)
        lbl.BackgroundTransparency = 1
        lbl.Text = "No other players in server."
        lbl.TextColor3 = Color3.fromRGB(160, 150, 180)
        lbl.TextSize = 11
        lbl.Font = Enum.Font.Gotham
        lbl.Parent = FriendsListContent
    end
    if FriendsListScroll then
        local lay = FriendsListContent:FindFirstChildOfClass("UIListLayout")
        local totalH = shown * 30 + math.max(0, shown - 1) * 4 + 6
        if shown == 0 then totalH = 36 end
        FriendsListScroll.CanvasSize = UDim2.new(0, 0, 0, totalH)
    end
end

-- ===== Config save / load =====

local CFG_DIR = "orlony"
local CFG_FILE = "orlony/config.json"

local function canFile()
    return writefile and readfile and isfile
end

local function ensureDir()
    if makefolder and isfolder and not isfolder(CFG_DIR) then
        pcall(makefolder, CFG_DIR)
    end
end

local function doSave()
    if not canFile() then showToast("Executor has no writefile") return end
    ensureDir()
    local out = {}
    for k, v in pairs(CFG) do
        if type(v) == "Color3" then
            out[k] = {__c3 = {v.R, v.G, v.B}}
        elseif type(v) == "EnumItem" then
            out[k] = {__enum = {tostring(v.EnumType), v.Name}}
        elseif type(v) == "table" then
            local t = {}
            for k2, v2 in pairs(v) do t[tostring(k2)] = v2 end
            out[k] = t
        elseif type(v) == "boolean" or type(v) == "number" or type(v) == "string" then
            out[k] = v
        end
    end
    out.Binds = {}
    for name, key in pairs(Binds) do out.Binds[name] = key.Name end
    local ok, err = pcall(function()
        writefile(CFG_FILE, HttpService:JSONEncode(out))
    end)
    if ok then showToast("Saved to " .. CFG_FILE)
    else showToast("Save failed") warn("[orlony] save: " .. tostring(err)) end
end

local function doLoad()
    if not canFile() or not isfile(CFG_FILE) then showToast("No config file") return end
    local ok, err = pcall(function()
        local data = HttpService:JSONDecode(readfile(CFG_FILE))
        for k, v in pairs(data) do
            if k == "Binds" and type(v) == "table" then
                Binds = {}
                for name, keyName in pairs(v) do
                    local kc = Enum.KeyCode[keyName]
                    if kc then Binds[name] = kc end
                end
            elseif type(v) == "table" and v.__c3 then
                CFG[k] = Color3.new(v.__c3[1], v.__c3[2], v.__c3[3])
            elseif type(v) == "table" and v.__enum then
                local et = Enum[v.__enum[1]]
                if et and et[v.__enum[2]] then CFG[k] = et[v.__enum[2]] end
            elseif type(v) == "table" and k == "Friends" then
                CFG.Friends = {}
                for uid, val in pairs(v) do
                    local n = tonumber(uid)
                    if n then CFG.Friends[n] = val end
                end
            elseif type(v) ~= "table" then
                CFG[k] = v
            end
        end
    end)
    if ok then
        refreshUI()
        rebuildFriendsList()
        showToast("Config loaded")
    else
        showToast("Load failed")
        warn("[orlony] load: " .. tostring(err))
    end
end

local function doReset()
    for k, v in pairs(DEFAULT_CFG) do CFG[k] = v end
    CFG.Friends = {}
    refreshUI()
    rebuildFriendsList()
    showToast("Config reset")
end

-- ===== Build pages =====

local espPage = makePage("ESP")
makeLabel("ESP", espPage)
makeToggle("esp_enabled", "ESP Enabled", function() return CFG.Enabled end, function(v) CFG.Enabled = v end, espPage)
makeToggle("esp_box", "Show Box", function() return CFG.ShowBox end, function(v) CFG.ShowBox = v end, espPage)
makeToggle("esp_name", "Show Name", function() return CFG.ShowName end, function(v) CFG.ShowName = v end, espPage)
makeToggle("esp_health", "Show Health", function() return CFG.ShowHealth end, function(v) CFG.ShowHealth = v end, espPage)
makeToggle("esp_skeleton", "Show Skeleton", function() return CFG.ShowSkeleton end, function(v) CFG.ShowSkeleton = v end, espPage)
makeToggle("esp_arrows", "Show Arrows", function() return CFG.ShowArrows end, function(v) CFG.ShowArrows = v end, espPage)
makeToggle("esp_tracers", "Show Tracers", function() return CFG.ShowTracers end, function(v) CFG.ShowTracers = v end, espPage)
makeToggle("esp_team", "ESP Team Check", function() return CFG.TeamCheck end, function(v) CFG.TeamCheck = v end, espPage)
makeToggle("esp_health_color", "Color by Health", function() return CFG.ColorByHealth end, function(v) CFG.ColorByHealth = v end, espPage)
makeToggle("esp_skel_wall", "Skeleton Wall Check", function() return CFG.SkeletonWallCheck end, function(v) CFG.SkeletonWallCheck = v end, espPage)
makeLabel("DISTANCES", espPage)
makeSlider("Max Distance", 50, 5000, function() return CFG.MaxDistance end, function(v) CFG.MaxDistance = v end, espPage)
makeSlider("Skeleton Range", 50, 1500, function() return CFG.SkeletonDistance end, function(v) CFG.SkeletonDistance = v end, espPage)
finalizePage(espPage)

local aimPage = makePage("AIM")
makeLabel("AIMBOT", aimPage)
makeToggle("aim_enabled", "Aimbot Enabled", function() return CFG.AimEnabled end, function(v) CFG.AimEnabled = v end, aimPage)
makeToggle("aim_silent", "Silent Aim", function() return CFG.SilentAim end, function(v) CFG.SilentAim = v end, aimPage)
makeToggle("aim_head", "Aim at Head", function() return CFG.AimHead end, function(v) CFG.AimHead = v end, aimPage)
makeToggle("aim_visible", "Visible Only", function() return CFG.AimVisible end, function(v) CFG.AimVisible = v end, aimPage)
makeToggle("aim_team", "Aim Team Check", function() return CFG.AimTeamCheck end, function(v) CFG.AimTeamCheck = v end, aimPage)
makeToggle("aim_to_friendly", "Aim to Friendly", function() return CFG.AimToFriendly end, function(v) CFG.AimToFriendly = v end, aimPage)
makeToggle("aim_curve", "Curve Smoothing", function() return CFG.AimCurveSmooth end, function(v) CFG.AimCurveSmooth = v end, aimPage)
makeLabel("TUNING", aimPage)
makeSlider("Max Distance", 50, 1000, function() return CFG.AimDistance end, function(v) CFG.AimDistance = v end, aimPage)
makeSlider("FOV (deg)", 1, 60, function() return CFG.AimFOV end, function(v) CFG.AimFOV = v end, aimPage)
makeSlider("Smooth", 0, 0.95, function() return CFG.AimSmooth end, function(v) CFG.AimSmooth = v end, aimPage, function(v) return string.format("%.2f", v) end)
makeLabel("FOV CIRCLE", aimPage)
makeSlider("FOV Thickness", 1, 6, function() return CFG.FOVThickness end, function(v) CFG.FOVThickness = v end, aimPage)
makeToggle("aim_fov_filled", "FOV Filled", function() return CFG.FOVFilled end, function(v) CFG.FOVFilled = v end, aimPage)
finalizePage(aimPage)

local rgbPage = makePage("RGB")
makeLabel("COLORS", rgbPage)
makeColorWheel("Box Color", function() return CFG.BoxColor end, function(c) CFG.BoxColor = c end, rgbPage)
makeColorWheel("Skeleton Color", function() return CFG.SkeletonColor end, function(c) CFG.SkeletonColor = c end, rgbPage)
makeColorWheel("Arrow Color", function() return CFG.ArrowColor end, function(c) CFG.ArrowColor = c end, rgbPage)
makeColorWheel("Tracer Color", function() return CFG.TracerColor end, function(c) CFG.TracerColor = c end, rgbPage)
makeColorWheel("Name Color", function() return CFG.NameColor end, function(c) CFG.NameColor = c end, rgbPage)
makeColorWheel("Friend Color", function() return CFG.FriendColor end, function(c) CFG.FriendColor = c end, rgbPage)
makeColorWheel("FOV Color", function() return CFG.FOVColor end, function(c) CFG.FOVColor = c end, rgbPage)
finalizePage(rgbPage)

local friendsPage = makePage("FRIENDS")
makeLabel("TOGGLE FRIENDS", friendsPage)
local friendsInfo = Instance.new("TextLabel")
friendsInfo.Size = UDim2.new(1, 0, 0, 24)
friendsInfo.BackgroundTransparency = 1
friendsInfo.Text = "Click a player to toggle friend status."
friendsInfo.TextColor3 = Color3.fromRGB(160, 150, 180)
friendsInfo.TextSize = 11
friendsInfo.Font = Enum.Font.Gotham
friendsInfo.TextXAlignment = Enum.TextXAlignment.Left
friendsInfo.Parent = friendsPage

FriendsListScroll = Instance.new("ScrollingFrame")
FriendsListScroll.Size = UDim2.new(1, 0, 0, 380)
FriendsListScroll.BackgroundColor3 = Color3.fromRGB(20, 17, 28)
FriendsListScroll.BorderSizePixel = 0
FriendsListScroll.ScrollBarThickness = 6
FriendsListScroll.ScrollBarImageColor3 = Color3.fromRGB(180, 130, 255)
FriendsListScroll.CanvasSize = UDim2.new(0, 0, 0, 400)
FriendsListScroll.Parent = friendsPage
local FLSC = Instance.new("UICorner"); FLSC.CornerRadius = UDim.new(0, 7); FLSC.Parent = FriendsListScroll
local FLSPad = Instance.new("UIPadding")
FLSPad.PaddingTop = UDim.new(0, 6); FLSPad.PaddingBottom = UDim.new(0, 6)
FLSPad.PaddingLeft = UDim.new(0, 6); FLSPad.PaddingRight = UDim.new(0, 6)
FLSPad.Parent = FriendsListScroll
FriendsListContent = Instance.new("Frame")
FriendsListContent.Size = UDim2.new(1, 0, 0, 400)
FriendsListContent.BackgroundTransparency = 1
FriendsListContent.Parent = FriendsListScroll
local FLLay = Instance.new("UIListLayout")
FLLay.Padding = UDim.new(0, 4)
FLLay.SortOrder = Enum.SortOrder.LayoutOrder
FLLay.Parent = FriendsListContent
finalizePage(friendsPage)

local configPage = makePage("CONFIG")
makeLabel("PROFILE", configPage)
local saveBtn = Instance.new("TextButton")
saveBtn.Size = UDim2.new(1, 0, 0, 40)
saveBtn.BackgroundColor3 = Color3.fromRGB(180, 130, 255)
saveBtn.Text = "Save Config"
saveBtn.TextColor3 = Color3.fromRGB(20, 18, 28)
saveBtn.TextSize = 14; saveBtn.Font = Enum.Font.GothamBold
saveBtn.BorderSizePixel = 0; saveBtn.AutoButtonColor = false
saveBtn.Parent = configPage
local SBC = Instance.new("UICorner"); SBC.CornerRadius = UDim.new(0, 7); SBC.Parent = saveBtn
table.insert(connections, saveBtn.MouseButton1Click:Connect(doSave))

local loadBtn = Instance.new("TextButton")
loadBtn.Size = UDim2.new(1, 0, 0, 40)
loadBtn.BackgroundColor3 = Color3.fromRGB(35, 30, 48)
loadBtn.Text = "Load Config"
loadBtn.TextColor3 = Color3.fromRGB(230, 230, 240)
loadBtn.TextSize = 14; loadBtn.Font = Enum.Font.GothamBold
loadBtn.BorderSizePixel = 0; loadBtn.AutoButtonColor = false
loadBtn.Parent = configPage
local LBC = Instance.new("UICorner"); LBC.CornerRadius = UDim.new(0, 7); LBC.Parent = loadBtn
table.insert(connections, loadBtn.MouseButton1Click:Connect(doLoad))

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(1, 0, 0, 40)
resetBtn.BackgroundColor3 = Color3.fromRGB(60, 25, 35)
resetBtn.Text = "Reset to Defaults"
resetBtn.TextColor3 = Color3.fromRGB(255, 180, 180)
resetBtn.TextSize = 14; resetBtn.Font = Enum.Font.GothamBold
resetBtn.BorderSizePixel = 0; resetBtn.AutoButtonColor = false
resetBtn.Parent = configPage
local RBC = Instance.new("UICorner"); RBC.CornerRadius = UDim.new(0, 7); RBC.Parent = resetBtn
table.insert(connections, resetBtn.MouseButton1Click:Connect(doReset))

makeLabel("INFO", configPage)
local infoLbl = Instance.new("TextLabel")
infoLbl.Size = UDim2.new(1, 0, 0, 80)
infoLbl.BackgroundTransparency = 1
infoLbl.Text = "Config file: orlony/config.json\nRequires executor with writefile/readfile.\nSilent aim requires hookmetamethod + getnamecallmethod."
infoLbl.TextColor3 = Color3.fromRGB(160, 150, 180)
infoLbl.TextSize = 11
infoLbl.Font = Enum.Font.Code
infoLbl.TextXAlignment = Enum.TextXAlignment.Left
infoLbl.TextYAlignment = Enum.TextYAlignment.Top
infoLbl.Parent = configPage
finalizePage(configPage)

makeTab("ESP")
makeTab("AIM")
makeTab("RGB")
makeTab("FRIENDS")
makeTab("CONFIG")
switchTab("ESP")

-- ===== Unload =====

local function doUnload()
    CFG.Enabled = false; CFG.AimEnabled = false; CFG.SilentAim = false
    silentAimTargetPos = nil
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    connections = {}
    local keys = {}
    for plr in pairs(Drawings) do keys[#keys + 1] = plr end
    for _, plr in ipairs(keys) do pcall(removeESP, plr) end
    Drawings = {}; Snapshots = {}
    pcall(function() aimCircle:Remove() end)
    if orlonyOrigNamecall and hookmetamethod then
        pcall(function() hookmetamethod(game, "__namecall", orlonyOrigNamecall) end)
        orlonyOrigNamecall = nil
    end
    pcall(function() ScreenGui:Destroy() end)
    print("[orlony] unloaded.")
end

local UnloadBtn = Instance.new("TextButton")
UnloadBtn.Size = UDim2.new(1, -20, 0, 34)
UnloadBtn.Position = UDim2.new(0, 10, 1, -44)
UnloadBtn.BackgroundColor3 = Color3.fromRGB(120, 30, 50)
UnloadBtn.Text = "Unload  ·  End"
UnloadBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
UnloadBtn.TextSize = 13
UnloadBtn.Font = Enum.Font.GothamBold; UnloadBtn.BorderSizePixel = 0
UnloadBtn.AutoButtonColor = false; UnloadBtn.Parent = Menu
local UBC = Instance.new("UICorner"); UBC.CornerRadius = UDim.new(0, 7); UBC.Parent = UnloadBtn

table.insert(connections, UnloadBtn.MouseButton1Click:Connect(doUnload))
table.insert(connections, Icon.MouseButton2Click:Connect(doUnload))

-- ===== Global input =====

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == CFG.UnloadKey then doUnload(); return end

    if listeningFor then
        if input.KeyCode == Enum.KeyCode.Escape then
            listeningFor = nil
            refreshBindButtons()
            return
        end
        if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
            Binds[listeningFor] = input.KeyCode
        end
        listeningFor = nil
        refreshBindButtons(); refreshOverlay()
        return
    end

    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    for name, key in pairs(Binds) do
        if key == input.KeyCode then
            local a = Actions[name]
            if a then a.set(not a.get()) end
        end
    end
end))

-- ===== Menu drag / close =====

local menuDragging, menuDragStart, menuStartPos = false, nil, nil
table.insert(connections, Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        local mp = UserInputService:GetMouseLocation()
        local cb = CloseBtn.AbsolutePosition
        local cs = CloseBtn.AbsoluteSize
        if mp.X >= cb.X and mp.X <= cb.X + cs.X and mp.Y >= cb.Y and mp.Y <= cb.Y + cs.Y then return end
        menuDragging = true; menuDragStart = mp; menuStartPos = Menu.Position
    end
end))
table.insert(connections, UserInputService.InputChanged:Connect(function(input)
    if menuDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = UserInputService:GetMouseLocation() - menuDragStart
        Menu.Position = UDim2.new(
            menuStartPos.X.Scale, menuStartPos.X.Offset + d.X,
            menuStartPos.Y.Scale, menuStartPos.Y.Offset + d.Y
        )
    end
end))
table.insert(connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        menuDragging = false
    end
end))

table.insert(connections, CloseBtn.MouseButton1Click:Connect(function()
    Menu.Visible = false
    if listeningFor then
        listeningFor = nil
        refreshBindButtons()
    end
end))

-- ===== Local respawn (item 10) =====

table.insert(connections, Player.CharacterAdded:Connect(function()
    task.wait(0.15)
    Camera = Workspace.CurrentCamera
    lastAimTarget = nil; lastAimTargetPlayer = nil
    currentAimTarget = nil; currentAimTargetPlayer = nil
    silentAimTargetPos = nil
end))

-- ===== Init =====

refreshBindButtons()
refreshOverlay()
rebuildFriendsList()

print("[orlony] loaded v8.0. End or right-click ◈ to unload.")