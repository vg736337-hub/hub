-- orlony ESP — HP, Name, Box, Skeleton, Arrows, Preview, RGB tabs
-- Draggable icon, horizontal tabs, live preview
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
    d.Visible = false; d.Thickness = 1; d.Transparency = 1
    return d
end

local function hideData(data)
    for _, obj in pairs(data) do
        if type(obj) == "table" then
            for _, line in pairs(obj) do if line and line.Visible ~= nil then line.Visible = false end end
        elseif obj and obj.Visible ~= nil then obj.Visible = false end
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
        data.Name = newDrawing("Text"); data.Name.Size = 14; data.Name.Center = true; data.Name.Outline = true
    end
    if CFG.ShowHealth then
        data.HealthBar = newDrawing("Square"); data.HealthBar.Thickness = 1; data.HealthBar.Transparency = 0.6
        data.HealthFill = newDrawing("Square"); data.HealthFill.Thickness = 1; data.HealthFill.Transparency = 0.6
    end
    if CFG.ShowSkeleton then
        local j = {}; for i = 1, 20 do j[i] = newDrawing("Line") end; data.Skeleton = j
    end
    if CFG.ShowArrows then
        data.Arrow = newDrawing("Triangle")
        data.ArrowDist = newDrawing("Text"); data.ArrowDist.Size = 12; data.ArrowDist.Center = true; data.ArrowDist.Outline = true
    end
    Drawings[plr] = data
end

local function screenSize() return Camera.ViewportSize end
local function isOnScreen(pos)
    local sp, onScreen = Camera:WorldToViewportPoint(pos)
    local vs = screenSize(); local m = 10
    return onScreen and sp.Z > 0 and sp.X > m and sp.X < vs.X - m and sp.Y > m and sp.Y < vs.Y - m
end
local function getArrowData(worldPos)
    local vs = screenSize()
    local center = Vector2.new(vs.X / 2, vs.Y / 2)
    local camSpace = Camera.CFrame:PointToObjectSpace(worldPos)
    local sd = Vector2.new(camSpace.X, -camSpace.Y)
    if sd.Magnitude < 0.001 then sd = Vector2.new(0, 1) else sd = sd.Unit end
    local angle = math.atan2(sd.Y, sd.X)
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
                            local dV = Vector2.new(math.cos(angle), math.sin(angle))
                            local perp = Vector2.new(-dV.Y, dV.X)
                            data.Arrow.Visible = true
                            data.Arrow.Color = CFG.ArrowColor
                            data.Arrow.PointA = arrowPos + dV * size
                            data.Arrow.PointB = arrowPos - dV * size + perp * size * 0.6
                            data.Arrow.PointC = arrowPos - dV * size - perp * size * 0.6
                            data.ArrowDist.Visible = true
                            data.ArrowDist.Text = math.floor(dist) .. "m"
                            data.ArrowDist.Position = arrowPos + dV * (size + 14) - Vector2.new(0, 6)
                            data.ArrowDist.Color = CFG.ArrowColor
                        end
                    end
                else
                    hideData(data)
                end
            else
                if Drawings[plr] then hideData(Drawings[plr]); removeESP(plr) end
            end
        end
    end
end))

table.insert(connections, Players.PlayerRemoving:Connect(removeESP))

-- === GUI ===
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "orlonyESP"; ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; ScreenGui.IgnoreGuiInset = true
pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ScreenGui.Parent then ScreenGui.Parent = Player:WaitForChild("PlayerGui") end

-- === ICON ===
local Icon = Instance.new("TextButton")
Icon.Size = UDim2.new(0, 50, 0, 50); Icon.Position = UDim2.new(0, 20, 0, 120)
Icon.BackgroundColor3 = Color3.fromRGB(20, 18, 28); Icon.BorderSizePixel = 0
Icon.Text = "◈"; Icon.TextColor3 = Color3.fromRGB(180, 130, 255)
Icon.TextSize = 30; Icon.Font = Enum.Font.GothamBold
Icon.AutoButtonColor = false; Icon.Parent = ScreenGui
local IC = Instance.new("UICorner"); IC.CornerRadius = UDim.new(0, 14); IC.Parent = Icon
local IS = Instance.new("UIStroke"); IS.Color = Color3.fromRGB(180, 130, 255); IS.Thickness = 1.5; IS.Transparency = 0.2; IS.Parent = Icon

-- === MENU ===
local Menu = Instance.new("Frame")
Menu.Size = UDim2.new(0, 380, 0, 460)
Menu.Position = UDim2.new(0, 90, 0, 120)
Menu.BackgroundColor3 = Color3.fromRGB(16, 14, 22)
Menu.BorderSizePixel = 0; Menu.Visible = false; Menu.Active = true
Menu.Parent = ScreenGui
local MC = Instance.new("UICorner"); MC.CornerRadius = UDim.new(0, 14); MC.Parent = Menu
local MS = Instance.new("UIStroke"); MS.Color = Color3.fromRGB(180, 130, 255); MS.Thickness = 1; MS.Transparency = 0.4; MS.Parent = Menu

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 44)
Header.BackgroundColor3 = Color3.fromRGB(24, 20, 34)
Header.BorderSizePixel = 0; Header.Parent = Menu
local HC = Instance.new("UICorner"); HC.CornerRadius = UDim.new(0, 14); HC.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -60, 1, 0); Title.Position = UDim2.new(0, 16, 0, 0)
Title.BackgroundTransparency = 1; Title.Text = "orlony"
Title.TextColor3 = Color3.fromRGB(180, 130, 255); Title.TextSize = 20
Title.Font = Enum.Font.GothamBold; Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30); CloseBtn.Position = UDim2.new(1, -38, 0, 7)
CloseBtn.BackgroundColor3 = Color3.fromRGB(60, 25, 35); CloseBtn.Text = "×"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255); CloseBtn.TextSize = 18
CloseBtn.Font = Enum.Font.GothamBold; CloseBtn.BorderSizePixel = 0; CloseBtn.Parent = Header
local CBC = Instance.new("UICorner"); CBC.CornerRadius = UDim.new(0, 8); CBC.Parent = CloseBtn

-- === TABS ===
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 36); TabBar.Position = UDim2.new(0, 10, 0, 52)
TabBar.BackgroundColor3 = Color3.fromRGB(22, 19, 30); TabBar.BorderSizePixel = 0
TabBar.Parent = Menu
local TBC = Instance.new("UICorner"); TBC.CornerRadius = UDim.new(0, 8); TBC.Parent = TabBar

local TabLayout = Instance.new("UIListLayout")
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 4)
TabLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabLayout.Parent = TabBar

local Pages = {}
local currentPage = nil
local function switchTab(name)
    for n, page in pairs(Pages) do page.Visible = (n == name) end
    currentPage = name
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
    btn.Size = UDim2.new(0, 110, 0, 28)
    btn.BackgroundColor3 = Color3.fromRGB(35, 30, 48)
    btn.Text = name
    btn.TextColor3 = Color3.fromRGB(200, 200, 210)
    btn.TextSize = 13
    btn.Font = Enum.Font.GothamBold
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = TabBar
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = btn
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
    return btn
end

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -20, 1, -104); Content.Position = UDim2.new(0, 10, 0, 96)
Content.BackgroundTransparency = 1; Content.Parent = Menu

local function makePage(name)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundTransparency = 1
    frame.Visible = false
    frame.Parent = Content
    local sc = Instance.new("ScrollingFrame")
    sc.Size = UDim2.new(1, 0, 1, 0); sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0
    sc.ScrollBarThickness = 4; sc.ScrollBarImageColor3 = Color3.fromRGB(180, 130, 255)
    sc.CanvasSize = UDim2.new(0, 0, 0, 0)
    sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sc.Parent = frame
    local lay = Instance.new("UIListLayout"); lay.Padding = UDim.new(0, 6)
    lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Parent = sc
    Pages[name] = frame
    return sc
end

-- ========== ESP PAGE ==========
local espScroll = makePage("ESP")

local function makeLabel(text, parent)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 20); lbl.BackgroundTransparency = 1
    lbl.Text = text; lbl.TextColor3 = Color3.fromRGB(160, 150, 180)
    lbl.TextSize = 11; lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = parent
end

local function makeToggle(text, getter, setter, parent)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 34)
    btn.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    btn.Text = ""; btn.BorderSizePixel = 0; btn.AutoButtonColor = false
    btn.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = btn

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0); lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240); lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = btn

    local box = Instance.new("Frame")
    box.Size = UDim2.new(0, 38, 0, 20); box.Position = UDim2.new(1, -48, 0.5, -10)
    box.BackgroundColor3 = getter() and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(50, 45, 60)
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
        TweenService:Create(box, TweenInfo.new(0.15), {BackgroundColor3 = active and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(50, 45, 60)}):Play()
        TweenService:Create(dot, TweenInfo.new(0.15), {Position = active and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)}):Play()
    end)
end

local function makeSlider(text, min, max, getter, setter, parent)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 48)
    frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    frame.BorderSizePixel = 0; frame.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = frame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 0, 22); lbl.Position = UDim2.new(0, 12, 0, 4)
    lbl.BackgroundTransparency = 1; lbl.Text = text .. ": " .. math.floor(getter())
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
    local c1 = UserInputService.InputChanged:Connect(function(inp)
        if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then upd(inp.Position.X) end
    end)
    table.insert(connections, c1)
    local c2 = UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then drag = false end
    end)
    table.insert(connections, c2)
end

makeLabel("TOGGLES", espScroll)
makeToggle("ESP Enabled", function() return CFG.Enabled end, function(v) CFG.Enabled = v end, espScroll)
makeToggle("Show Box", function() return CFG.ShowBox end, function(v) CFG.ShowBox = v end, espScroll)
makeToggle("Show Name", function() return CFG.ShowName end, function(v) CFG.ShowName = v end, espScroll)
makeToggle("Show Health", function() return CFG.ShowHealth end, function(v) CFG.ShowHealth = v end, espScroll)
makeToggle("Show Skeleton", function() return CFG.ShowSkeleton end, function(v) CFG.ShowSkeleton = v end, espScroll)
makeToggle("Show Arrows", function() return CFG.ShowArrows end, function(v) CFG.ShowArrows = v end, espScroll)
makeToggle("Team Check", function() return CFG.TeamCheck end, function(v) CFG.TeamCheck = v end, espScroll)

makeLabel("SETTINGS", espScroll)
makeSlider("Max Distance", 100, 5000, function() return CFG.MaxDistance end, function(v) CFG.MaxDistance = v end, espScroll)

-- ========== RGB PAGE ==========
local rgbScroll = makePage("RGB")

local function makeColorPicker(text, getter, setter, parent, previewRef)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 40)
    frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    frame.BorderSizePixel = 0; frame.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = frame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0); lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240); lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame

    local preview = Instance.new("Frame")
    preview.Size = UDim2.new(0, 28, 0, 28); preview.Position = UDim2.new(1, -40, 0.5, -14)
    preview.BackgroundColor3 = getter(); preview.BorderSizePixel = 0; preview.Parent = frame
    local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 5); pc.Parent = preview

    -- inline RGB rows
    local rRow = Instance.new("Frame")
    rRow.Size = UDim2.new(1, -24, 0, 20); rRow.Position = UDim2.new(0, 12, 0, 44)
    rRow.BackgroundTransparency = 1; rRow.Parent = frame
    frame.Size = UDim2.new(1, 0, 0, 120)

    local r, g, b = getter().R, getter().G, getter().B
    local function apply()
        local col = Color3.new(r, g, b)
        setter(col); preview.BackgroundColor3 = col
        if previewRef then previewRef(col) end
    end

    local function row(y, name, val, cb)
        local rowF = Instance.new("Frame")
        rowF.Size = UDim2.new(1, -24, 0, 20); rowF.Position = UDim2.new(0, 12, 0, y)
        rowF.BackgroundTransparency = 1; rowF.Parent = frame

        local lb = Instance.new("TextLabel")
        lb.Size = UDim2.new(0, 16, 1, 0); lb.BackgroundTransparency = 1
        lb.Text = name; lb.TextColor3 = Color3.fromRGB(180, 170, 200)
        lb.TextSize = 11; lb.Font = Enum.Font.GothamBold; lb.Parent = rowF

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, -60, 0, 6); bar.Position = UDim2.new(0, 20, 0.5, -3)
        bar.BackgroundColor3 = Color3.fromRGB(50, 45, 60); bar.BorderSizePixel = 0; bar.Parent = rowF
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bar

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(val, 0, 1, 0); fill.BackgroundColor3 = Color3.fromRGB(180, 130, 255)
        fill.BorderSizePixel = 0; fill.Parent = bar
        local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

        local vLbl = Instance.new("TextLabel")
        vLbl.Size = UDim2.new(0, 30, 1, 0); vLbl.Position = UDim2.new(1, -32, 0, 0)
        vLbl.BackgroundTransparency = 1; vLbl.Text = tostring(math.floor(val * 255))
        vLbl.TextColor3 = Color3.fromRGB(180, 170, 200); vLbl.TextSize = 11
        vLbl.Font = Enum.Font.GothamBold; vLbl.Parent = rowF

        local drag = false
        local function upd(mx)
            local rel = math.clamp((mx - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
            fill.Size = UDim2.new(rel, 0, 1, 0); vLbl.Text = tostring(math.floor(rel * 255))
            cb(rel)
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

    row(44, "R", r, function(v) r = v; apply() end)
    row(68, "G", g, function(v) g = v; apply() end)
    row(92, "B", b, function(v) b = v; apply() end)
end

-- Preview refs (updated by RGB page)
local previewBoxFrame = nil
local previewSkelFrame = nil
local previewArrowFrame = nil
local previewNameFrame = nil

makeLabel("COLORS — drag RGB sliders", rgbScroll)
makeColorPicker("Box Color", function() return CFG.BoxColor end, function(c) CFG.BoxColor = c end, rgbScroll, function(c) if previewBoxFrame then previewBoxFrame.UIStroke.Color = c; previewBoxFrame.BackgroundTransparency = 0.85; previewBoxFrame.BackgroundColor3 = c end end)
makeColorPicker("Skeleton Color", function() return CFG.SkeletonColor end, function(c) CFG.SkeletonColor = c end, rgbScroll, function(c) if previewSkelFrame then previewSkelFrame.UIStroke.Color = c end end)
makeColorPicker("Arrow Color", function() return CFG.ArrowColor end, function(c) CFG.ArrowColor = c end, rgbScroll, function(c) if previewArrowFrame then previewArrowFrame.UIStroke.Color = c; previewArrowFrame.TextColor3 = c end end)
makeColorPicker("Name Color", function() return CFG.NameColor end, function(c) CFG.NameColor = c end, rgbScroll, function(c) if previewNameFrame then previewNameFrame.TextColor3 = c end end)

-- ========== PREVIEW PAGE ==========
local previewScroll = makePage("Preview")

local previewHolder = Instance.new("Frame")
previewHolder.Size = UDim2.new(1, -20, 0, 280); previewHolder.Position = UDim2.new(0, 10, 0, 10)
previewHolder.BackgroundColor3 = Color3.fromRGB(10, 9, 14)
previewHolder.BorderSizePixel = 0; previewHolder.Parent = previewScroll
local phc = Instance.new("UICorner"); phc.CornerRadius = UDim.new(0, 10); phc.Parent = previewHolder

-- ViewportFrame with mannequin
local vpf = Instance.new("ViewportFrame")
vpf.Size = UDim2.new(1, -20, 1, -20); vpf.Position = UDim2.new(0, 10, 0, 10)
vpf.BackgroundTransparency = 1; vpf.Ambient = Color3.fromRGB(200, 200, 220)
vpf.LightColor = Color3.fromRGB(255, 255, 255); vpf.Parent = previewHolder

local world = Instance.new("WorldModel")
world.Parent = vpf

local function makePart(name, size, pos, color)
    local p = Instance.new("Part")
    p.Name = name; p.Size = size; p.Position = pos
    p.Anchored = true; p.CanCollide = false
    p.Color = color or Color3.fromRGB(200, 200, 200)
    p.Material = Enum.Material.SmoothPlastic
    p.Parent = world
    return p
end

-- R6 mannequin
local skin = Color3.fromRGB(255, 220, 170)
local shirt = Color3.fromRGB(60, 90, 180)
local pants = Color3.fromRGB(40, 45, 60)
local head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 2.8, 0), skin)
local torso = makePart("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 1, 0), shirt)
local lArm = makePart("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 1, 0), skin)
local rArm = makePart("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 1, 0), skin)
local lLeg = makePart("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -1, 0), pants)
local rLeg = makePart("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, -1, 0), pants)

local cam = Instance.new("Camera")
cam.FieldOfView = 40
cam.Parent = vpf
vpf.CurrentCamera = cam
cam.CFrame = CFrame.new(Vector3.new(0, 1, 7), Vector3.new(0, 1, 0))

-- Animate rotate
local rot = 0
table.insert(connections, RunService.RenderStepped:Connect(function(dt)
    if not previewHolder.Visible then return end
    rot = rot + dt * 0.6
    cam.CFrame = CFrame.new(Vector3.new(math.sin(rot) * 7, 1.5, math.cos(rot) * 7), Vector3.new(0, 1, 0))
end))

-- Preview overlay: box frame, name, skel lines (2D overlay on top of viewport)
local overlay = Instance.new("Frame")
overlay.Size = UDim2.new(1, 0, 1, 0); overlay.BackgroundTransparency = 1
overlay.Parent = vpf

-- box outline around mannequin (represented as a UIStroke on overlay)
previewBoxFrame = Instance.new("Frame")
previewBoxFrame.Size = UDim2.new(0, 140, 0, 200); previewBoxFrame.Position = UDim2.new(0.5, -70, 0.5, -100)
previewBoxFrame.BackgroundTransparency = 0.85; previewBoxFrame.BackgroundColor3 = CFG.BoxColor
previewBoxFrame.BorderSizePixel = 0; previewBoxFrame.Visible = CFG.ShowBox
previewBoxFrame.Parent = overlay
local pbfc = Instance.new("UICorner"); pbfc.CornerRadius = UDim.new(0, 4); pbfc.Parent = previewBoxFrame
local pbfs = Instance.new("UIStroke"); pbfs.Color = CFG.BoxColor; pbfs.Thickness = 2; pbfs.Parent = previewBoxFrame
previewBoxFrame.UIStroke = pbfs

-- name label
previewNameFrame = Instance.new("TextLabel")
previewNameFrame.Size = UDim2.new(0, 200, 0, 20); previewNameFrame.Position = UDim2.new(0.5, -100, 0.5, -125)
previewNameFrame.BackgroundTransparency = 1; previewNameFrame.Text = "PreviewPlayer [42m]"
previewNameFrame.TextColor3 = CFG.NameColor; previewNameFrame.TextSize = 13
previewNameFrame.Font = Enum.Font.GothamBold; previewNameFrame.TextStrokeTransparency = 0
previewNameFrame.Visible = CFG.ShowName; previewNameFrame.Parent = overlay

-- skeleton overlay (2D lines via Frame thin bars)
local skelContainer = Instance.new("Frame")
skelContainer.Size = UDim2.new(1, 0, 1, 0); skelContainer.BackgroundTransparency = 1
skelContainer.Parent = overlay
previewSkelFrame = Instance.new("Frame")
previewSkelFrame.Size = UDim2.new(0, 10, 0, 10); previewSkelFrame.BackgroundTransparency = 1
previewSkelFrame.Parent = skelContainer
local psks = Instance.new("UIStroke"); psks.Color = CFG.SkeletonColor; psks.Thickness = 2; psks.Parent = previewSkelFrame
previewSkelFrame.UIStroke = psks

local function makeSkelLine(x1, y1, x2, y2)
    local line = Instance.new("Frame")
    line.BackgroundColor3 = CFG.SkeletonColor
    line.BorderSizePixel = 0
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    line.Size = UDim2.new(0, len, 0, 2)
    line.Position = UDim2.new(0.5, (x1 + x2) / 2, 0.5, (y1 + y2) / 2)
    line.Rotation = math.deg(math.atan2(dy, dx))
    line.Parent = skelContainer
    return line
end

-- approximate skeleton coords in preview (overlay center-based offsets)
local skelLines = {
    makeSkelLine(0, -50, 0, -20),      -- head-neck
    makeSkelLine(0, -20, 0, 30),       -- spine
    makeSkelLine(0, -20, -35, -5),     -- L shoulder
    makeSkelLine(-35, -5, -50, 40),    -- L arm
    makeSkelLine(0, -20, 35, -5),      -- R shoulder
    makeSkelLine(35, -5, 50, 40),      -- R arm
    makeSkelLine(0, 30, -25, 70),      -- L hip
    makeSkelLine(-25, 70, -25, 110),   -- L leg
    makeSkelLine(0, 30, 25, 70),       -- R hip
    makeSkelLine(25, 70, 25, 110),     -- R leg
}
for _, line in ipairs(skelLines) do line.Visible = CFG.ShowSkeleton end

-- arrow preview (bottom of viewport)
previewArrowFrame = Instance.new("TextLabel")
previewArrowFrame.Size = UDim2.new(0, 40, 0, 40); previewArrowFrame.Position = UDim2.new(0.5, -20, 1, -60)
previewArrowFrame.BackgroundTransparency = 1; previewArrowFrame.Text = "▲"
previewArrowFrame.TextColor3 = CFG.ArrowColor; previewArrowFrame.TextSize = 32
previewArrowFrame.Font = Enum.Font.GothamBold; previewArrowFrame.Visible = CFG.ShowArrows
previewArrowFrame.Parent = overlay

-- bottom note
local noteLbl = Instance.new("TextLabel")
noteLbl.Size = UDim2.new(1, -20, 0, 60); noteLbl.Position = UDim2.new(0, 10, 0, 300)
noteLbl.BackgroundTransparency = 1
noteLbl.Text = "Preview reflects your current settings. Toggle options on ESP tab and colors on RGB tab to see changes live."
noteLbl.TextColor3 = Color3.fromRGB(150, 140, 170); noteLbl.TextSize = 11
noteLbl.Font = Enum.Font.Gotham; noteLbl.TextWrapped = true
noteLbl.TextXAlignment = Enum.TextXAlignment.Left; noteLbl.TextYAlignment = Enum.TextYAlignment.Top
noteLbl.Parent = previewScroll

-- Update preview visibility each frame
table.insert(connections, RunService.RenderStepped:Connect(function()
    if previewBoxFrame then previewBoxFrame.Visible = CFG.ShowBox end
    if previewNameFrame then previewNameFrame.Visible = CFG.ShowName end
    if previewSkelFrame and previewSkelFrame.Parent then
        for _, line in ipairs(skelLines) do
            line.Visible = CFG.ShowSkeleton
            line.BackgroundColor3 = CFG.SkeletonColor
        end
    end
    if previewArrowFrame then previewArrowFrame.Visible = CFG.ShowArrows; previewArrowFrame.TextColor3 = CFG.ArrowColor end
end))

-- Build tabs
makeTab("ESP")
makeTab("RGB")
makeTab("Preview")
switchTab("ESP")

-- === UNLOAD ===
local UnloadBtn = Instance.new("TextButton")
UnloadBtn.Size = UDim2.new(1, -20, 0, 34); UnloadBtn.Position = UDim2.new(0, 10, 1, -44)
UnloadBtn.BackgroundColor3 = Color3.fromRGB(120, 30, 50)
UnloadBtn.Text = "Unload Script"
UnloadBtn.TextColor3 = Color3.fromRGB(255, 255, 255); UnloadBtn.TextSize = 13
UnloadBtn.Font = Enum.Font.GothamBold; UnloadBtn.BorderSizePixel = 0
UnloadBtn.AutoButtonColor = false; UnloadBtn.Parent = Menu
local UBC = Instance.new("UICorner"); UBC.CornerRadius = UDim.new(0, 7); UBC.Parent = UnloadBtn

UnloadBtn.MouseButton1Click:Connect(function()
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    connections = {}
    for _, data in pairs(Drawings) do
        for _, obj in pairs(data) do
            if type(obj) == "table" then
                for _, line in pairs(obj) do pcall(function() line:Remove() end) end
            elseif obj.Remove then pcall(function() obj:Remove() end) end
        end
    end
    Drawings = {}
    pcall(function() ScreenGui:Destroy() end)
    print("[orlony] unloaded.")
end)

-- === DRAG ===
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
makeDraggable(Icon, Icon) -- icon draggable

-- icon click toggles menu (only if not dragged much)
local iconDragStart = nil
Icon.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        iconDragStart = input.Position
    end
end)
Icon.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if iconDragStart and (input.Position - iconDragStart).Magnitude < 6 then
            Menu.Visible = not Menu.Visible
        end
        iconDragStart = nil
    end
end)

CloseBtn.MouseButton1Click:Connect(function() Menu.Visible = false end)

print("[orlony] loaded. Drag icon. Tabs: ESP / RGB / Preview.")
