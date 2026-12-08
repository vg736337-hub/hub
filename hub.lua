-- Roblox Universal ESP — HP, Name, Box, Skeleton, Arrows, Unload
-- Fixed: ESP hides when player leaves MaxDistance
-- Synapse, Krnl, Fluxus, Delta, Arceus compatible

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local CFG = {
    Enabled = true,
    ShowBox = true,
    ShowName = true,
    ShowHealth = true,
    ShowSkeleton = true,
    ShowArrows = true,
    MaxDistance = 1500,
    BoxColor = Color3.fromRGB(0, 255, 0),
    NameColor = Color3.fromRGB(255, 255, 255),
    SkeletonColor = Color3.fromRGB(255, 0, 0),
    ArrowColor = Color3.fromRGB(255, 200, 0),
    TeamCheck = false,
}

local Drawings = {}
local DrawingNew = Drawing.new
local Player = Players.LocalPlayer
local connections = {}

local function newDrawing(class)
    local d = DrawingNew(class)
    d.Visible = false
    d.Thickness = 1
    d.Transparency = 1
    return d
end

local function hideData(data)
    for _, obj in pairs(data) do
        if type(obj) == "table" then
            for _, line in pairs(obj) do
                if line and line.Visible ~= nil then line.Visible = false end
            end
        elseif obj and obj.Visible ~= nil then
            obj.Visible = false
        end
    end
end

local function removeESP(plr)
    local data = Drawings[plr]
    if not data then return end
    for _, obj in pairs(data) do
        if type(obj) == "table" then
            for _, line in pairs(obj) do if line.Remove then line:Remove() end end
        elseif obj.Remove then obj:Remove() end
    end
    Drawings[plr] = nil
end

local function healthColor(hp, maxHp)
    local r = hp / maxHp
    if r > 0.6 then return Color3.fromRGB(0, 255, 0) end
    if r > 0.3 then return Color3.fromRGB(255, 165, 0) end
    return Color3.fromRGB(255, 0, 0)
end

local R15_JOINTS = {
    {"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
    {"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"},
    {"LeftLowerLeg", "LeftFoot"}, {"LowerTorso", "RightUpperLeg"},
    {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
    {"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"},
    {"LeftLowerArm", "LeftHand"}, {"UpperTorso", "RightUpperArm"},
    {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
}
local R6_JOINTS = {
    {"Head", "Torso"}, {"Torso", "Left Arm"}, {"Left Arm", "Left Leg"},
    {"Torso", "Right Arm"}, {"Right Arm", "Right Leg"},
    {"Torso", "Left Leg"}, {"Torso", "Right Leg"},
}

local function buildESP(plr)
    local data = {}
    if CFG.ShowBox then data.Box = newDrawing("Square") end
    if CFG.ShowName then
        data.Name = newDrawing("Text")
        data.Name.Size = 14; data.Name.Center = true; data.Name.Outline = true
    end
    if CFG.ShowHealth then
        data.HealthBar = newDrawing("Square"); data.HealthBar.Thickness = 1; data.HealthBar.Transparency = 0.6
        data.HealthFill = newDrawing("Square"); data.HealthFill.Thickness = 1; data.HealthFill.Transparency = 0.6
    end
    if CFG.ShowSkeleton then
        local j = {}
        for i = 1, 20 do j[i] = newDrawing("Line") end
        data.Skeleton = j
    end
    if CFG.ShowArrows then
        data.Arrow = newDrawing("Triangle")
        data.ArrowDist = newDrawing("Text")
        data.ArrowDist.Size = 12; data.ArrowDist.Center = true; data.ArrowDist.Outline = true
    end
    Drawings[plr] = data
end

local function screenSize() return Camera.ViewportSize end

local function isOnScreen(pos)
    local sp, onScreen = Camera:WorldToViewportPoint(pos)
    local vs = screenSize()
    local margin = 10
    return onScreen and sp.Z > 0
        and sp.X > margin and sp.X < vs.X - margin
        and sp.Y > margin and sp.Y < vs.Y - margin
end

local function getArrowData(worldPos)
    local vs = screenSize()
    local center = Vector2.new(vs.X / 2, vs.Y / 2)
    local camSpace = Camera.CFrame:PointToObjectSpace(worldPos)
    local screenDir = Vector2.new(camSpace.X, -camSpace.Y)
    if screenDir.Magnitude < 0.001 then
        screenDir = Vector2.new(0, 1)
    else
        screenDir = screenDir.Unit
    end
    local angle = math.atan2(screenDir.Y, screenDir.X)
    local radius = math.min(vs.X, vs.Y) * 0.38
    local arrowPos = center + Vector2.new(math.cos(angle), math.sin(angle)) * radius
    return arrowPos, angle
end

-- === RENDER ===
table.insert(connections, RunService.RenderStepped:Connect(function()
    if not CFG.Enabled then
        for _, data in pairs(Drawings) do hideData(data) end
        return
    end

    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= Player then
            local char = plr.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local head = char and char:FindFirstChild("Head")
            local hum = char and char:FindFirstChildOfClass("Humanoid")

            if hrp and hum and hum.Health > 0 then
                if not Drawings[plr] then buildESP(plr) end
                local data = Drawings[plr]

                local pos = hrp.Position
                local dist = (Camera.CFrame.Position - pos).Magnitude
                local isEnemy = not CFG.TeamCheck or plr.Team ~= Player.Team

                if dist <= CFG.MaxDistance then
                    local onScreen = isOnScreen(head and head.Position or pos)

                    if onScreen then
                        if data.Arrow then data.Arrow.Visible = false; data.ArrowDist.Visible = false end

                        local top = pos + Vector3.new(0, 3, 0)
                        local bottom = pos - Vector3.new(0, 3, 0)
                        local ts, tv = Camera:WorldToViewportPoint(top)
                        local bs, bv = Camera:WorldToViewportPoint(bottom)
                        if tv and bv then
                            local h = math.abs(ts.Y - bs.Y)
                            local w = h * 0.55
                            local x = ts.X - w / 2
                            local y = ts.Y

                            if CFG.ShowBox and data.Box then
                                data.Box.Visible = isEnemy
                                data.Box.Size = Vector2.new(w, h)
                                data.Box.Position = Vector2.new(x, y)
                                data.Box.Color = CFG.BoxColor
                            end
                            if CFG.ShowName and data.Name then
                                data.Name.Visible = true
                                data.Name.Text = plr.Name .. " [" .. math.floor(dist) .. "m]"
                                data.Name.Position = Vector2.new(ts.X, y - 16)
                                data.Name.Color = CFG.NameColor
                            end
                            if CFG.ShowHealth and data.HealthBar then
                                local bx = x - 6
                                data.HealthBar.Visible = isEnemy
                                data.HealthBar.Size = Vector2.new(3, h)
                                data.HealthBar.Position = Vector2.new(bx, y)
                                data.HealthBar.Color = Color3.new(0, 0, 0)
                                data.HealthFill.Visible = isEnemy
                                data.HealthFill.Size = Vector2.new(3, h * (hum.Health / hum.MaxHealth))
                                data.HealthFill.Position = Vector2.new(bx, y + h * (1 - hum.Health / hum.MaxHealth))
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
                                        end
                                        idx = idx + 1
                                    end
                                end
                                for i = idx, #data.Skeleton do data.Skeleton[i].Visible = false end
                            end
                        end
                    else
                        if data.Box then data.Box.Visible = false end
                        if data.Name then data.Name.Visible = false end
                        if data.HealthBar then data.HealthBar.Visible = false; data.HealthFill.Visible = false end
                        if data.Skeleton then for _, l in ipairs(data.Skeleton) do l.Visible = false end end

                        if CFG.ShowArrows and data.Arrow then
                            local arrowPos, angle = getArrowData(pos)
                            local size = 10
                            local dirV = Vector2.new(math.cos(angle), math.sin(angle))
                            local perp = Vector2.new(-dirV.Y, dirV.X)
                            local tip = arrowPos + dirV * size
                            local back1 = arrowPos - dirV * size + perp * size * 0.6
                            local back2 = arrowPos - dirV * size - perp * size * 0.6

                            data.Arrow.Visible = true
                            data.Arrow.Color = CFG.ArrowColor
                            data.Arrow.PointA = tip
                            data.Arrow.PointB = back1
                            data.Arrow.PointC = back2

                            data.ArrowDist.Visible = true
                            data.ArrowDist.Text = math.floor(dist) .. "m"
                            data.ArrowDist.Position = arrowPos + dirV * (size + 14) - Vector2.new(0, 6)
                            data.ArrowDist.Color = CFG.ArrowColor
                        end
                    end
                else
                    -- FIX: out of MaxDistance — hide everything
                    hideData(data)
                end
            else
                if Drawings[plr] then
                    hideData(Drawings[plr])
                    removeESP(plr)
                end
            end
        end
    end
end))

table.insert(connections, Players.PlayerRemoving:Connect(removeESP))

-- === GUI ===
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "spectralESP"; ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; ScreenGui.IgnoreGuiInset = true
pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ScreenGui.Parent then ScreenGui.Parent = Player:WaitForChild("PlayerGui") end

local Icon = Instance.new("TextButton")
Icon.Size = UDim2.new(0, 46, 0, 46); Icon.Position = UDim2.new(0, 20, 0, 120)
Icon.BackgroundColor3 = Color3.fromRGB(20, 20, 25); Icon.BorderSizePixel = 0
Icon.Text = "⌖"; Icon.TextColor3 = Color3.fromRGB(0, 255, 120)
Icon.TextSize = 26; Icon.Font = Enum.Font.GothamBold
Icon.AutoButtonColor = false; Icon.Parent = ScreenGui
local IC = Instance.new("UICorner"); IC.CornerRadius = UDim.new(0, 12); IC.Parent = Icon
local IS = Instance.new("UIStroke"); IS.Color = Color3.fromRGB(0, 255, 120); IS.Thickness = 1; IS.Transparency = 0.4; IS.Parent = Icon

local Menu = Instance.new("Frame")
Menu.Size = UDim2.new(0, 260, 0, 440)
Menu.Position = UDim2.new(0, 20, 0, 180)
Menu.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
Menu.BorderSizePixel = 0; Menu.Visible = false; Menu.Active = true
Menu.Parent = ScreenGui
local MC = Instance.new("UICorner"); MC.CornerRadius = UDim.new(0, 12); MC.Parent = Menu
local MS = Instance.new("UIStroke"); MS.Color = Color3.fromRGB(0, 255, 120); MS.Thickness = 1; MS.Transparency = 0.5; MS.Parent = Menu

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 40)
Header.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
Header.BorderSizePixel = 0; Header.Parent = Menu
local HC = Instance.new("UICorner"); HC.CornerRadius = UDim.new(0, 12); HC.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -20, 1, 0); Title.Position = UDim2.new(0, 10, 0, 0)
Title.BackgroundTransparency = 1; Title.Text = "spectral ESP"
Title.TextColor3 = Color3.fromRGB(0, 255, 120); Title.TextSize = 16
Title.Font = Enum.Font.GothamBold; Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28); CloseBtn.Position = UDim2.new(1, -34, 0, 6)
CloseBtn.BackgroundColor3 = Color3.fromRGB(60, 20, 20); CloseBtn.Text = "×"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255); CloseBtn.TextSize = 18
CloseBtn.Font = Enum.Font.GothamBold; CloseBtn.BorderSizePixel = 0; CloseBtn.Parent = Header
local CBC = Instance.new("UICorner"); CBC.CornerRadius = UDim.new(0, 6); CBC.Parent = CloseBtn

local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, -16, 1, -56); Scroll.Position = UDim2.new(0, 8, 0, 48)
Scroll.BackgroundTransparency = 1; Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 4; Scroll.ScrollBarImageColor3 = Color3.fromRGB(0, 255, 120)
Scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
Scroll.Parent = Menu

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 6); Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Scroll

local function makeLabel(text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 20); lbl.BackgroundTransparency = 1
    lbl.Text = text; lbl.TextColor3 = Color3.fromRGB(180, 180, 190)
    lbl.TextSize = 12; lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = Scroll
end

local function makeToggle(text, getter, setter)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    btn.Text = ""; btn.BorderSizePixel = 0; btn.AutoButtonColor = false
    btn.Parent = Scroll
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = btn

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0); lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 235); lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = btn

    local box = Instance.new("Frame")
    box.Size = UDim2.new(0, 36, 0, 20); box.Position = UDim2.new(1, -46, 0.5, -10)
    box.BackgroundColor3 = getter() and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(50, 50, 55)
    box.BorderSizePixel = 0; box.Parent = btn
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = box

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 16, 0, 16); dot.Position = UDim2.new(0, 2, 0.5, -8)
    dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255); dot.BorderSizePixel = 0
    dot.Parent = box
    local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1, 0); dc.Parent = dot

    if getter() then dot.Position = UDim2.new(1, -18, 0.5, -8) end

    btn.MouseButton1Click:Connect(function()
        setter(not getter())
        local active = getter()
        TweenService:Create(box, TweenInfo.new(0.15), {BackgroundColor3 = active and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(50, 50, 55)}):Play()
        TweenService:Create(dot, TweenInfo.new(0.15), {Position = active and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)}):Play()
    end)
end

local function makeSlider(text, min, max, getter, setter)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 46)
    frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    frame.BorderSizePixel = 0; frame.Parent = Scroll
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = frame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 0, 20); lbl.Position = UDim2.new(0, 10, 0, 4)
    lbl.BackgroundTransparency = 1; lbl.Text = text .. ": " .. math.floor(getter())
    lbl.TextColor3 = Color3.fromRGB(230, 230, 235); lbl.TextSize = 12
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -20, 0, 6); bar.Position = UDim2.new(0, 10, 0, 30)
    bar.BackgroundColor3 = Color3.fromRGB(50, 50, 55); bar.BorderSizePixel = 0; bar.Parent = frame
    local barc = Instance.new("UICorner"); barc.CornerRadius = UDim.new(1, 0); barc.Parent = bar

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((getter() - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(0, 200, 100); fill.BorderSizePixel = 0; fill.Parent = bar
    local fillc = Instance.new("UICorner"); fillc.CornerRadius = UDim.new(1, 0); fillc.Parent = fill

    local drag = false
    local function upd(mx)
        local rel = math.clamp((mx - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local val = min + rel * (max - min)
        setter(val); fill.Size = UDim2.new(rel, 0, 1, 0)
        lbl.Text = text .. ": " .. math.floor(val)
    end
    bar.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            drag = true; upd(inp.Position.X)
        end
    end)
    local conn = UserInputService.InputChanged:Connect(function(inp)
        if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then upd(inp.Position.X) end
    end)
    table.insert(connections, conn)
    local conn2 = UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then drag = false end
    end)
    table.insert(connections, conn2)
end

local function makeColorPicker(text, getter, setter)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    btn.Text = ""; btn.BorderSizePixel = 0; btn.AutoButtonColor = false
    btn.Parent = Scroll
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = btn

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0); lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 235); lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = btn

    local preview = Instance.new("Frame")
    preview.Size = UDim2.new(0, 24, 0, 24); preview.Position = UDim2.new(1, -34, 0.5, -12)
    preview.BackgroundColor3 = getter(); preview.BorderSizePixel = 0; preview.Parent = btn
    local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 4); pc.Parent = preview

    local popup = Instance.new("Frame")
    popup.Size = UDim2.new(0, 220, 0, 200); popup.Position = UDim2.new(0.5, -110, 0.5, -100)
    popup.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
    popup.BorderSizePixel = 0; popup.Visible = false; popup.Active = true
    popup.Parent = Menu
    local ppc = Instance.new("UICorner"); ppc.CornerRadius = UDim.new(0, 8); ppc.Parent = popup
    local pps = Instance.new("UIStroke"); pps.Color = Color3.fromRGB(0, 255, 120); pps.Thickness = 1; pps.Transparency = 0.4; pps.Parent = popup

    local plbl = Instance.new("TextLabel")
    plbl.Size = UDim2.new(1, -20, 0, 20); plbl.Position = UDim2.new(0, 10, 0, 6)
    plbl.BackgroundTransparency = 1; plbl.Text = text
    plbl.TextColor3 = Color3.fromRGB(0, 255, 120); plbl.TextSize = 12
    plbl.Font = Enum.Font.GothamBold; plbl.TextXAlignment = Enum.TextXAlignment.Left
    plbl.Parent = popup

    local closeP = Instance.new("TextButton")
    closeP.Size = UDim2.new(0, 20, 0, 20); closeP.Position = UDim2.new(1, -26, 0, 6)
    closeP.BackgroundTransparency = 1; closeP.Text = "×"
    closeP.TextColor3 = Color3.fromRGB(200, 200, 200); closeP.TextSize = 14
    closeP.Font = Enum.Font.GothamBold; closeP.Parent = popup
    closeP.MouseButton1Click:Connect(function() popup.Visible = false end)

    local r, g, b = getter().R, getter().G, getter().B
    local function apply()
        local col = Color3.new(r, g, b)
        setter(col); preview.BackgroundColor3 = col
    end

    local function slider(y, name, val, cb)
        local sl = Instance.new("Frame")
        sl.Size = UDim2.new(1, -20, 0, 30); sl.Position = UDim2.new(0, 10, 0, y)
        sl.BackgroundTransparency = 1; sl.Parent = popup

        local lb = Instance.new("TextLabel")
        lb.Size = UDim2.new(0, 20, 0, 30); lb.BackgroundTransparency = 1
        lb.Text = name; lb.TextColor3 = Color3.fromRGB(220, 220, 220)
        lb.TextSize = 12; lb.Font = Enum.Font.GothamBold; lb.Parent = sl

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, -30, 0, 6); bar.Position = UDim2.new(0, 24, 0.5, -3)
        bar.BackgroundColor3 = Color3.fromRGB(50, 50, 55); bar.BorderSizePixel = 0; bar.Parent = sl
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bar

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(val, 0, 1, 0); fill.BackgroundColor3 = Color3.fromRGB(0, 200, 100)
        fill.BorderSizePixel = 0; fill.Parent = bar
        local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

        local drag = false
        local function upd(mx)
            local rel = math.clamp((mx - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
            fill.Size = UDim2.new(rel, 0, 1, 0); cb(rel)
        end
        bar.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                drag = true; upd(inp.Position.X)
            end
        end)
        local c1 = UserInputService.InputChanged:Connect(function(inp)
            if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then upd(inp.Position.X) end
        end)
        table.insert(connections, c1)
        local c2 = UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then drag = false end
        end)
        table.insert(connections, c2)
    end

    slider(40, "R", r, function(v) r = v; apply() end)
    slider(80, "G", g, function(v) g = v; apply() end)
    slider(120, "B", b, function(v) b = v; apply() end)

    btn.MouseButton1Click:Connect(function() popup.Visible = not popup.Visible end)
end

makeLabel("VISUALS")
makeToggle("ESP Enabled", function() return CFG.Enabled end, function(v) CFG.Enabled = v end)
makeToggle("Show Box", function() return CFG.ShowBox end, function(v) CFG.ShowBox = v end)
makeToggle("Show Name", function() return CFG.ShowName end, function(v) CFG.ShowName = v end)
makeToggle("Show Health", function() return CFG.ShowHealth end, function(v) CFG.ShowHealth = v end)
makeToggle("Show Skeleton", function() return CFG.ShowSkeleton end, function(v) CFG.ShowSkeleton = v end)
makeToggle("Show Arrows", function() return CFG.ShowArrows end, function(v) CFG.ShowArrows = v end)

makeLabel("COLORS")
makeColorPicker("Box Color", function() return CFG.BoxColor end, function(c) CFG.BoxColor = c end)
makeColorPicker("Skeleton Color", function() return CFG.SkeletonColor end, function(c) CFG.SkeletonColor = c end)
makeColorPicker("Arrow Color", function() return CFG.ArrowColor end, function(c) CFG.ArrowColor = c end)
makeColorPicker("Name Color", function() return CFG.NameColor end, function(c) CFG.NameColor = c end)

makeLabel("SETTINGS")
makeSlider("Max Distance", 100, 5000, function() return CFG.MaxDistance end, function(v) CFG.MaxDistance = v end)

-- === UNLOAD BUTTON ===
local UnloadBtn = Instance.new("TextButton")
UnloadBtn.Size = UDim2.new(1, 0, 0, 36)
UnloadBtn.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
UnloadBtn.Text = "Unload Script"
UnloadBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
UnloadBtn.TextSize = 13
UnloadBtn.Font = Enum.Font.GothamBold
UnloadBtn.BorderSizePixel = 0
UnloadBtn.AutoButtonColor = false
UnloadBtn.Parent = Scroll
local UBC = Instance.new("UICorner"); UBC.CornerRadius = UDim.new(0, 6); UBC.Parent = UnloadBtn

UnloadBtn.MouseButton1Click:Connect(function()
    -- disconnect all
    for _, conn in ipairs(connections) do
        pcall(function() conn:Disconnect() end)
    end
    connections = {}
    -- remove all drawings
    for _, data in pairs(Drawings) do
        for _, obj in pairs(data) do
            if type(obj) == "table" then
                for _, line in pairs(obj) do pcall(function() line:Remove() end) end
            elseif obj.Remove then pcall(function() obj:Remove() end) end
        end
    end
    Drawings = {}
    -- remove GUI
    pcall(function() ScreenGui:Destroy() end)
    print("[spectral] unloaded.")
end)

local function makeDraggable(frame, handle)
    local dragging, dragStart, startPos = false, nil, nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dragStart = input.Position; startPos = frame.Position
        end
    end)
    local c1 = UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    table.insert(connections, c1)
    local c2 = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
    table.insert(connections, c2)
end

makeDraggable(Menu, Header)

Icon.MouseButton1Click:Connect(function() Menu.Visible = not Menu.Visible end)
CloseBtn.MouseButton1Click:Connect(function() Menu.Visible = false end)

print("[spectral] ESP loaded. Unload button in menu.")
