-- orlony ESP — simple build
-- Icon click opens menu. Header drags. Tabs work.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Camera = Workspace.CurrentCamera
local Player = Players.LocalPlayer

local CFG = {
    Enabled = true, ShowBox = true, ShowName = true, ShowHealth = true,
    ShowSkeleton = true, ShowArrows = true, MaxDistance = 1500,
    BoxColor = Color3.fromRGB(0, 255, 0),
    NameColor = Color3.fromRGB(255, 255, 255),
    SkeletonColor = Color3.fromRGB(255, 0, 0),
    ArrowColor = Color3.fromRGB(255, 200, 0),
    TeamCheck = false,
}

local Drawings = {}
local DrawingNew = Drawing.new
local connections = {}

local function newDrawing(c)
    local d = DrawingNew(c)
    d.Visible = false; d.Thickness = 1; d.Transparency = 1
    return d
end

local function hideData(data)
    for _, obj in pairs(data) do
        if type(obj) == "table" then
            for _, l in pairs(obj) do if l and l.Visible ~= nil then l.Visible = false end end
        elseif obj and obj.Visible ~= nil then obj.Visible = false end
    end
end

local function removeESP(plr)
    local data = Drawings[plr]
    if not data then return end
    for _, obj in pairs(data) do
        if type(obj) == "table" then
            for _, l in pairs(obj) do if l.Remove then l:Remove() end end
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
    {"Head","Torso"},{"Torso","Left Arm"},{"Left Arm","Left Leg"},
    {"Torso","Right Arm"},{"Right Arm","Right Leg"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
}

local function buildESP(plr)
    local data = {}
    if CFG.ShowBox then data.Box = newDrawing("Square") end
    if CFG.ShowName then data.Name = newDrawing("Text"); data.Name.Size = 14; data.Name.Center = true; data.Name.Outline = true end
    if CFG.ShowHealth then
        data.HealthBar = newDrawing("Square"); data.HealthBar.Thickness = 1; data.HealthBar.Transparency = 0.6
        data.HealthFill = newDrawing("Square"); data.HealthFill.Thickness = 1; data.HealthFill.Transparency = 0.6
    end
    if CFG.ShowSkeleton then
        data.Skeleton = {}
        for i = 1, 20 do data.Skeleton[i] = newDrawing("Line") end
    end
    if CFG.ShowArrows then
        data.Arrow = newDrawing("Triangle")
        data.ArrowDist = newDrawing("Text"); data.ArrowDist.Size = 12; data.ArrowDist.Center = true; data.ArrowDist.Outline = true
    end
    Drawings[plr] = data
end

local function screenSize() return Camera.ViewportSize end
local function isOnScreen(pos)
    local sp, onS = Camera:WorldToViewportPoint(pos)
    local vs = screenSize(); local m = 10
    return onS and sp.Z > 0 and sp.X > m and sp.X < vs.X - m and sp.Y > m and sp.Y < vs.Y - m
end
local function getArrowData(worldPos)
    local vs = screenSize()
    local center = Vector2.new(vs.X / 2, vs.Y / 2)
    local cs = Camera.CFrame:PointToObjectSpace(worldPos)
    local sd = Vector2.new(cs.X, -cs.Y)
    if sd.Magnitude < 0.001 then sd = Vector2.new(0, 1) else sd = sd.Unit end
    local angle = math.atan2(sd.Y, sd.X)
    local radius = math.min(vs.X, vs.Y) * 0.38
    return center + Vector2.new(math.cos(angle), math.sin(angle)) * radius, angle
end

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
                        local bot = pos - Vector3.new(0, 3, 0)
                        local ts, tv = Camera:WorldToViewportPoint(top)
                        local bs, bv = Camera:WorldToViewportPoint(bot)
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
                                local joints = (hum.RigType == Enum.HumanoidRigType.R15) and R15 or R6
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
                            local sz = 10
                            local dV = Vector2.new(math.cos(angle), math.sin(angle))
                            local perp = Vector2.new(-dV.Y, dV.X)
                            data.Arrow.Visible = true
                            data.Arrow.Color = CFG.ArrowColor
                            data.Arrow.PointA = arrowPos + dV * sz
                            data.Arrow.PointB = arrowPos - dV * sz + perp * sz * 0.6
                            data.Arrow.PointC = arrowPos - dV * sz - perp * sz * 0.6
                            data.ArrowDist.Visible = true
                            data.ArrowDist.Text = math.floor(dist) .. "m"
                            data.ArrowDist.Position = arrowPos + dV * (sz + 14) - Vector2.new(0, 6)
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

-- === GUI (simple) ===
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "orlonyESP"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = Player:WaitForChild("PlayerGui")

-- Simple round button icon
local Icon = Instance.new("TextButton")
Icon.Size = UDim2.new(0, 50, 0, 50)
Icon.Position = UDim2.new(0, 20, 0, 120)
Icon.BackgroundColor3 = Color3.fromRGB(30, 25, 45)
Icon.BorderSizePixel = 0
Icon.Text = "◈"
Icon.TextColor3 = Color3.fromRGB(180, 130, 255)
Icon.TextSize = 28
Icon.Font = Enum.Font.GothamBold
Icon.AutoButtonColor = false
Icon.Parent = ScreenGui
local IC = Instance.new("UICorner"); IC.CornerRadius = UDim.new(1, 0); IC.Parent = Icon
local IS = Instance.new("UIStroke"); IS.Color = Color3.fromRGB(180, 130, 255); IS.Thickness = 2; IS.Parent = Icon

-- Menu
local Menu = Instance.new("Frame")
Menu.Size = UDim2.new(0, 360, 0, 440)
Menu.Position = UDim2.new(0, 90, 0, 120)
Menu.BackgroundColor3 = Color3.fromRGB(16, 14, 22)
Menu.BorderSizePixel = 0
Menu.Visible = false
Menu.Active = true
Menu.Parent = ScreenGui
local MC = Instance.new("UICorner"); MC.CornerRadius = UDim.new(0, 12); MC.Parent = Menu
local MS = Instance.new("UIStroke"); MS.Color = Color3.fromRGB(180, 130, 255); MS.Thickness = 1; MS.Transparency = 0.4; MS.Parent = Menu

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 44)
Header.BackgroundColor3 = Color3.fromRGB(24, 20, 34)
Header.BorderSizePixel = 0
Header.Parent = Menu
local HC = Instance.new("UICorner"); HC.CornerRadius = UDim.new(0, 12); HC.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -60, 1, 0)
Title.Position = UDim2.new(0, 16, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "orlony"
Title.TextColor3 = Color3.fromRGB(180, 130, 255)
Title.TextSize = 20
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30)
CloseBtn.Position = UDim2.new(1, -38, 0, 7)
CloseBtn.BackgroundColor3 = Color3.fromRGB(60, 25, 35)
CloseBtn.Text = "×"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.TextSize = 18
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.BorderSizePixel = 0
CloseBtn.Parent = Header
local CBC = Instance.new("UICorner"); CBC.CornerRadius = UDim.new(0, 8); CBC.Parent = CloseBtn

-- Tabs
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 36)
TabBar.Position = UDim2.new(0, 10, 0, 52)
TabBar.BackgroundColor3 = Color3.fromRGB(22, 19, 30)
TabBar.BorderSizePixel = 0
TabBar.Parent = Menu
local TBC = Instance.new("UICorner"); TBC.CornerRadius = UDim.new(0, 8); TBC.Parent = TabBar

local TabLayout = Instance.new("UIListLayout")
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 4)
TabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabLayout.Parent = TabBar

local Pages = {}
local function switchTab(name)
    for n, page in pairs(Pages) do page.Visible = (n == name) end
    for _, btn in pairs(TabBar:GetChildren()) do
        if btn:IsA("TextButton") then
            local active = btn.Name == name .. "Tab"
            btn.BackgroundColor3 = active and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(35, 30, 48)
            btn.TextColor3 = active and Color3.fromRGB(20, 18, 28) or Color3.fromRGB(200, 200, 210)
        end
    end
end

local function makeTab(name)
    local btn = Instance.new("TextButton")
    btn.Name = name .. "Tab"
    btn.Size = UDim2.new(0, 100, 0, 28)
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
end

-- Content
local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -20, 1, -150)
Content.Position = UDim2.new(0, 10, 0, 96)
Content.BackgroundTransparency = 1
Content.Parent = Menu

local function makePage(name)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundTransparency = 1
    frame.Visible = false
    frame.Parent = Content
    local sc = Instance.new("ScrollingFrame")
    sc.Size = UDim2.new(1, 0, 1, 0)
    sc.BackgroundTransparency = 1
    sc.BorderSizePixel = 0
    sc.ScrollBarThickness = 4
    sc.ScrollBarImageColor3 = Color3.fromRGB(180, 130, 255)
    sc.CanvasSize = UDim2.new(0, 0, 0, 0)
    sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sc.Parent = frame
    local lay = Instance.new("UIListLayout")
    lay.Padding = UDim.new(0, 6)
    lay.Parent = sc
    Pages[name] = frame
    return sc
end

local function makeLabel(text, parent)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 20)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(160, 150, 180)
    lbl.TextSize = 11
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = parent
end

local function makeToggle(text, getter, setter, parent)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 34)
    btn.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    btn.Text = ""
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = btn

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0)
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240)
    lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = btn

    local box = Instance.new("Frame")
    box.Size = UDim2.new(0, 38, 0, 20)
    box.Position = UDim2.new(1, -48, 0.5, -10)
    box.BackgroundColor3 = getter() and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(50, 45, 60)
    box.BorderSizePixel = 0
    box.Parent = btn
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = box

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 16, 0, 16)
    dot.Position = getter() and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    dot.BorderSizePixel = 0
    dot.Parent = box
    local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1, 0); dc.Parent = dot

    btn.MouseButton1Click:Connect(function()
        setter(not getter())
        local a = getter()
        box.BackgroundColor3 = a and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(50, 45, 60)
        dot.Position = a and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    end)
end

local function makeSlider(text, min, max, getter, setter, parent)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 48)
    frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    frame.BorderSizePixel = 0
    frame.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = frame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 0, 22)
    lbl.Position = UDim2.new(0, 12, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text = text .. ": " .. math.floor(getter())
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240)
    lbl.TextSize = 12
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame

    local bar = Instance.new("TextButton")
    bar.Size = UDim2.new(1, -24, 0, 8)
    bar.Position = UDim2.new(0, 12, 0, 32)
    bar.BackgroundColor3 = Color3.fromRGB(50, 45, 60)
    bar.BorderSizePixel = 0
    bar.Text = ""
    bar.AutoButtonColor = false
    bar.Parent = frame
    local barc = Instance.new("UICorner"); barc.CornerRadius = UDim.new(1, 0); barc.Parent = bar

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((getter() - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(180, 130, 255)
    fill.BorderSizePixel = 0
    fill.Parent = bar
    local fillc = Instance.new("UICorner"); fillc.CornerRadius = UDim.new(1, 0); fillc.Parent = fill

    local drag = false
    local function upd(mx)
        local rel = math.clamp((mx - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local val = min + rel * (max - min)
        setter(val)
        fill.Size = UDim2.new(rel, 0, 1, 0)
        lbl.Text = text .. ": " .. math.floor(val)
    end
    bar.MouseButton1Down:Connect(function()
        drag = true
        local mp = UserInputService:GetMouseLocation()
        upd(mp.X)
    end)
    local c1 = UserInputService.InputChanged:Connect(function(inp)
        if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local mp = UserInputService:GetMouseLocation()
            upd(mp.X)
        end
    end)
    table.insert(connections, c1)
    local c2 = UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            drag = false
        end
    end)
    table.insert(connections, c2)
end

local espScroll = makePage("ESP")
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

-- RGB page — simple preset buttons per color
local rgbScroll = makePage("RGB")

local function makeColorRow(text, getter, setter, parent)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 68)
    frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    frame.BorderSizePixel = 0
    frame.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = frame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 0, 24)
    lbl.Position = UDim2.new(0, 12, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240)
    lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame

    local preview = Instance.new("Frame")
    preview.Size = UDim2.new(0, 24, 0, 24)
    preview.Position = UDim2.new(1, -36, 0, 4)
    preview.BackgroundColor3 = getter()
    preview.BorderSizePixel = 0
    preview.Parent = frame
    local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 5); pc.Parent = preview

    -- preset color buttons row
    local presets = {
        {Color3.fromRGB(0, 255, 0), "G"},
        {Color3.fromRGB(255, 0, 0), "R"},
        {Color3.fromRGB(0, 150, 255), "B"},
        {Color3.fromRGB(255, 200, 0), "Y"},
        {Color3.fromRGB(255, 0, 255), "M"},
        {Color3.fromRGB(255, 255, 255), "W"},
        {Color3.fromRGB(0, 0, 0), "K"},
    }
    for i, p in ipairs(presets) do
        local pb = Instance.new("TextButton")
        pb.Size = UDim2.new(0, 32, 0, 32)
        pb.Position = UDim2.new(0, 12 + (i - 1) * 38, 0, 32)
        pb.BackgroundColor3 = p[1]
        pb.Text = ""
        pb.BorderSizePixel = 0
        pb.AutoButtonColor = false
        pb.Parent = frame
        local pbc = Instance.new("UICorner"); pbc.CornerRadius = UDim.new(0, 6); pbc.Parent = pb
        pb.MouseButton1Click:Connect(function()
            setter(p[1])
            preview.BackgroundColor3 = p[1]
        end)
    end
end

makeLabel("COLORS — click preset", rgbScroll)
makeColorRow("Box Color", function() return CFG.BoxColor end, function(c) CFG.BoxColor = c end, rgbScroll)
makeColorRow("Skeleton Color", function() return CFG.SkeletonColor end, function(c) CFG.SkeletonColor = c end, rgbScroll)
makeColorRow("Arrow Color", function() return CFG.ArrowColor end, function(c) CFG.ArrowColor = c end, rgbScroll)
makeColorRow("Name Color", function() return CFG.NameColor end, function(c) CFG.NameColor = c end, rgbScroll)

-- Preview page
local previewScroll = makePage("Preview")
local previewHolder = Instance.new("Frame")
previewHolder.Size = UDim2.new(1, -20, 0, 220)
previewHolder.Position = UDim2.new(0, 10, 0, 10)
previewHolder.BackgroundColor3 = Color3.fromRGB(10, 9, 14)
previewHolder.BorderSizePixel = 0
previewHolder.Parent = previewScroll
local phc = Instance.new("UICorner"); phc.CornerRadius = UDim.new(0, 10); phc.Parent = previewHolder

local vpf = Instance.new("ViewportFrame")
vpf.Size = UDim2.new(1, -20, 1, -20)
vpf.Position = UDim2.new(0, 10, 0, 10)
vpf.BackgroundTransparency = 1
vpf.Ambient = Color3.fromRGB(200, 200, 220)
vpf.LightColor = Color3.fromRGB(255, 255, 255)
vpf.Parent = previewHolder
local world = Instance.new("WorldModel"); world.Parent = vpf

local function makePart(name, size, pos, color)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.Position = pos
    p.Anchored = true
    p.CanCollide = false
    p.Color = color
    p.Material = Enum.Material.SmoothPlastic
    p.Parent = world
end

makePart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 2.8, 0), Color3.fromRGB(255, 220, 170))
makePart("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 1, 0), Color3.fromRGB(60, 90, 180))
makePart("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 1, 0), Color3.fromRGB(255, 220, 170))
makePart("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 1, 0), Color3.fromRGB(255, 220, 170))
makePart("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -1, 0), Color3.fromRGB(40, 45, 60))
makePart("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, -1, 0), Color3.fromRGB(40, 45, 60))

local cam = Instance.new("Camera")
cam.FieldOfView = 40
cam.Parent = vpf
vpf.CurrentCamera = cam
cam.CFrame = CFrame.new(Vector3.new(0, 1, 7), Vector3.new(0, 1, 0))

local rot = 0
table.insert(connections, RunService.RenderStepped:Connect(function(dt)
    if not previewHolder.Visible then return end
    rot = rot + dt * 0.6
    cam.CFrame = CFrame.new(Vector3.new(math.sin(rot) * 7, 1.5, math.cos(rot) * 7), Vector3.new(0, 1, 0))
end))

local overlay = Instance.new("Frame")
overlay.Size = UDim2.new(1, 0, 1, 0)
overlay.BackgroundTransparency = 1
overlay.Parent = vpf

local previewBox = Instance.new("Frame")
previewBox.Size = UDim2.new(0, 120, 0, 180)
previewBox.Position = UDim2.new(0.5, -60, 0.5, -90)
previewBox.BackgroundTransparency = 0.85
previewBox.BackgroundColor3 = CFG.BoxColor
previewBox.BorderSizePixel = 0
previewBox.Parent = overlay
local pbfs = Instance.new("UIStroke"); pbfs.Color = CFG.BoxColor; pbfs.Thickness = 2; pbfs.Parent = previewBox

table.insert(connections, RunService.RenderStepped:Connect(function()
    previewBox.Visible = CFG.ShowBox
    previewBox.BackgroundColor3 = CFG.BoxColor
    pbfs.Color = CFG.BoxColor
end))

makeTab("ESP")
makeTab("RGB")
makeTab("Preview")
switchTab("ESP")

-- Unload
local UnloadBtn = Instance.new("TextButton")
UnloadBtn.Size = UDim2.new(1, -20, 0, 34)
UnloadBtn.Position = UDim2.new(0, 10, 1, -44)
UnloadBtn.BackgroundColor3 = Color3.fromRGB(120, 30, 50)
UnloadBtn.Text = "Unload Script"
UnloadBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
UnloadBtn.TextSize = 13
UnloadBtn.Font = Enum.Font.GothamBold
UnloadBtn.BorderSizePixel = 0
UnloadBtn.AutoButtonColor = false
UnloadBtn.Parent = Menu
local UBC = Instance.new("UICorner"); UBC.CornerRadius = UDim.new(0, 7); UBC.Parent = UnloadBtn

UnloadBtn.MouseButton1Click:Connect(function()
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    connections = {}
    for _, data in pairs(Drawings) do
        for _, obj in pairs(data) do
            if type(obj) == "table" then
                for _, l in pairs(obj) do pcall(function() l:Remove() end) end
            elseif obj.Remove then pcall(function() obj:Remove() end) end
        end
    end
    Drawings = {}
    pcall(function() ScreenGui:Destroy() end)
    print("[orlony] unloaded.")
end)

-- Simple open/close — pure TextButton click
Icon.MouseButton1Click:Connect(function()
    Menu.Visible = not Menu.Visible
end)

CloseBtn.MouseButton1Click:Connect(function()
    Menu.Visible = false
end)

-- Simple header drag (standard Roblox pattern)
local dragging = false
local dragStart, startPos
Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Menu.Position
    end
end)
local c1 = UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Menu.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
table.insert(connections, c1)
local c2 = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)
table.insert(connections, c2)

print("[orlony] loaded. Click icon to open.")
