-- Roblox Universal ESP — HP, Name, Box, Skeleton
-- Works with Synapse, Krnl, Fluxus, Delta, Arceus, and most executors
-- Loadstring usage: loadstring(game:HttpGet("URL"))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Camera = Workspace.CurrentCamera

-- === CONFIG ===
local CFG = {
    Enabled = true,
    ShowBox = true,
    ShowName = true,
    ShowHealth = true,
    ShowSkeleton = true,
    MaxDistance = 1500,
    BoxColor = Color3.fromRGB(0, 255, 0),
    NameColor = Color3.fromRGB(255, 255, 255),
    HealthColor = Color3.fromRGB(0, 255, 0),
    SkeletonColor = Color3.fromRGB(255, 0, 0),
    TeamCheck = false,
    TeamColor = true,
}

local LocalPlayer = Players.LocalPlayer
local Drawings = {}
local DrawingNew = Drawing.new

-- === UTILS ===
local function newDrawing(class)
    local d = DrawingNew(class)
    d.Visible = false
    d.Thickness = 1
    d.Transparency = 1
    return d
end

local function clearAll()
    for _, data in pairs(Drawings) do
        for _, obj in pairs(data) do
            if obj and obj.Remove then obj:Remove() end
        end
    end
    Drawings = {}
end

local function getTeamColor(player)
    if player.Team then
        return player.TeamColor.Color
    end
    return Color3.fromRGB(255, 255, 255)
end

local function healthColor(hp, maxHp)
    local ratio = hp / maxHp
    if ratio > 0.6 then return Color3.fromRGB(0, 255, 0) end
    if ratio > 0.3 then return Color3.fromRGB(255, 165, 0) end
    return Color3.fromRGB(255, 0, 0)
end

-- Skeleton joints (R6/R15 compatible via Humanoid)
local R15_JOINTS = {
    {"Head", "UpperTorso"},
    {"UpperTorso", "LowerTorso"},
    {"LowerTorso", "LeftUpperLeg"},
    {"LeftUpperLeg", "LeftLowerLeg"},
    {"LeftLowerLeg", "LeftFoot"},
    {"LowerTorso", "RightUpperLeg"},
    {"RightUpperLeg", "RightLowerLeg"},
    {"RightLowerLeg", "RightFoot"},
    {"UpperTorso", "LeftUpperArm"},
    {"LeftUpperArm", "LeftLowerArm"},
    {"LeftLowerArm", "LeftHand"},
    {"UpperTorso", "RightUpperArm"},
    {"RightUpperArm", "RightLowerArm"},
    {"RightLowerArm", "RightHand"},
}

local R6_JOINTS = {
    {"Head", "Torso"},
    {"Torso", "Left Arm"},
    {"Left Arm", "Left Leg"},
    {"Torso", "Right Arm"},
    {"Right Arm", "Right Leg"},
    {"Torso", "Left Leg"},
    {"Torso", "Right Leg"},
}

-- === ESP FOR ONE PLAYER ===
local function buildESP(player)
    local data = {}

    if CFG.ShowBox then
        data.Box = newDrawing("Square")
    end
    if CFG.ShowName then
        data.Name = newDrawing("Text")
        data.Name.Size = 14
        data.Name.Center = true
        data.Name.Outline = true
    end
    if CFG.ShowHealth then
        data.HealthBar = newDrawing("Square")
        data.HealthBar.Thickness = 1
        data.HealthBar.Transparency = 0.6
        data.HealthBar.Color = Color3.fromRGB(0, 0, 0)
        data.HealthFill = newDrawing("Square")
        data.HealthFill.Thickness = 1
        data.HealthFill.Transparency = 0.6
    end
    if CFG.ShowSkeleton then
        local j = {}
        for i = 1, 20 do
            j[i] = newDrawing("Line")
        end
        data.Skeleton = j
    end

    Drawings[player] = data
end

local function removeESP(player)
    if Drawings[player] then
        for _, obj in pairs(Drawings[player]) do
            if type(obj) == "table" then
                for _, line in pairs(obj) do
                    if line.Remove then line:Remove() end
                end
            elseif obj.Remove then
                obj:Remove()
            end
        end
        Drawings[player] = nil
    end
end

-- === RENDER LOOP ===
RunService.RenderStepped:Connect(function()
    if not CFG.Enabled then
        clearAll()
        return
    end

    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")

            local data = Drawings[player]

            if hrp and hum and hum.Health > 0 then
                if not data then
                    buildESP(player)
                    data = Drawings[player]
                end

                local pos = hrp.Position
                local dist = (Camera.CFrame.Position - pos).Magnitude

                if dist <= CFG.MaxDistance then
                    local top = pos + Vector3.new(0, 3, 0)
                    local bottom = pos - Vector3.new(0, 3, 0)
                    local topScreen, topVis = Camera:WorldToViewportPoint(top)
                    local botScreen, botVis = Camera:WorldToViewportPoint(bottom)

                    if topVis and botVis then
                        local height = math.abs(topScreen.Y - botScreen.Y)
                        local width = height * 0.55
                        local x = topScreen.X - width / 2
                        local y = topScreen.Y

                        local isEnemy = not CFG.TeamCheck or player.Team ~= LocalPlayer.Team
                        local boxColor = (CFG.TeamColor and player.Team) and getTeamColor(player) or CFG.BoxColor

                        if CFG.ShowBox and data.Box then
                            data.Box.Visible = isEnemy
                            data.Box.Size = Vector2.new(width, height)
                            data.Box.Position = Vector2.new(x, y)
                            data.Box.Color = boxColor
                            data.Box.Thickness = 1
                        end

                        if CFG.ShowName and data.Name then
                            data.Name.Visible = true
                            data.Name.Text = player.Name .. " [" .. math.floor(dist) .. "m]"
                            data.Name.Position = Vector2.new(topScreen.X, y - 16)
                            data.Name.Color = CFG.NameColor
                        end

                        if CFG.ShowHealth and data.HealthBar then
                            local barX = x - 6
                            local barH = height
                            data.HealthBar.Visible = isEnemy
                            data.HealthBar.Size = Vector2.new(3, barH)
                            data.HealthBar.Position = Vector2.new(barX, y)
                            data.HealthBar.Color = Color3.fromRGB(0, 0, 0)

                            data.HealthFill.Visible = isEnemy
                            data.HealthFill.Size = Vector2.new(3, barH * (hum.Health / hum.MaxHealth))
                            data.HealthFill.Position = Vector2.new(barX, y + barH * (1 - hum.Health / hum.MaxHealth))
                            data.HealthFill.Color = healthColor(hum.Health, hum.MaxHealth)
                        end

                        if CFG.ShowSkeleton and data.Skeleton then
                            local joints = (hum.RigType == Enum.HumanoidRigType.R15) and R15_JOINTS or R6_JOINTS
                            local idx = 1
                            for _, pair in ipairs(joints) do
                                local a = char:FindFirstChild(pair[1])
                                local b = char:FindFirstChild(pair[2])
                                if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
                                    local pa, va = Camera:WorldToViewportPoint(a.Position)
                                    local pb, vb = Camera:WorldToViewportPoint(b.Position)
                                    local line = data.Skeleton[idx]
                                    if line then
                                        line.Visible = va and vb
                                        line.From = Vector2.new(pa.X, pa.Y)
                                        line.To = Vector2.new(pb.X, pb.Y)
                                        line.Color = CFG.SkeletonColor
                                        line.Thickness = 1
                                    end
                                    idx = idx + 1
                                end
                            end
                            for i = idx, #data.Skeleton do
                                data.Skeleton[i].Visible = false
                            end
                        end
                    else
                        -- off screen: hide
                        if data.Box then data.Box.Visible = false end
                        if data.Name then data.Name.Visible = false end
                        if data.HealthBar then data.HealthBar.Visible = false; data.HealthFill.Visible = false end
                        if data.Skeleton then
                            for _, line in ipairs(data.Skeleton) do line.Visible = false end
                        end
                    end
                else
                    if data.Box then data.Box.Visible = false end
                    if data.Name then data.Name.Visible = false end
                    if data.HealthBar then data.HealthBar.Visible = false; data.HealthFill.Visible = false end
                    if data.Skeleton then
                        for _, line in ipairs(data.Skeleton) do line.Visible = false end
                    end
                end
            else
                if data then removeESP(player) end
            end
        end
    end
end)

-- clean up on player leave
Players.PlayerRemoving:Connect(function(p)
    removeESP(p)
end)

-- === TOGGLE MENU (optional simple hotkeys) ===
local UserInputService = game:GetService("UserInputService")
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        CFG.Enabled = not CFG.Enabled
    end
end)

print("[spectral] ESP loaded. RightShift toggles.")