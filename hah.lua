-- orlony ESP — HP, Name, Box, Skeleton, Arrows, Preview, RGB tabs
-- Fixed build: R6 pairs, arrow behind-camera, skeleton clear, team gate, Menu guard, CloseBtn drag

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

-- R15: 14 pairs, correct
local R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},
    {"LeftLowerLeg","LeftFoot"},{"LowerTorso","RightUpperLeg"},
    {"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},
    {"LeftLowerArm","LeftHand"},{"UpperTorso","RightUpperArm"},
    {"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
}
-- R6: 5 pairs, anatomically correct (arm does not connect to leg)
local R6 = {
    {"Head","Torso"},
    {"Torso","Left Arm"},{"Torso","Right Arm"},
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
    -- behind camera: negate so arrow points to actual world direction
    if cs.Z > 0 then sd = -sd end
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
                                -- gate name by enemy too, consistent with box/health
                                data.Name.Visible = isEnemy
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
                                -- clear all first, then draw — prevents stale lines
                                for _, line in ipairs(data.Skeleton) do line.Visible = false end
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

-- === GUI ===
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "orlonyESP"; ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; ScreenGui.IgnoreGuiInset = true
pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ScreenGui.Parent then ScreenGui.Parent = Player:WaitForChild("PlayerGui") end

-- === ICON ===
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

local iconDragging = false
local iconStartMouse = nil
local iconStartPos = nil
local iconTotalMoved = 0

Icon.MouseButton1Down:Connect(function()
    iconDragging = true
    iconStartMouse = UserInputService:GetMouseLocation()
    iconStartPos = Icon.Position
    iconTotalMoved = 0
end)

local iconMoveConn = UserInputService.InputChanged:Connect(function(input)
    if iconDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local cur = UserInputService:GetMouseLocation()
        local delta = cur - iconStartMouse
        iconTotalMoved = delta.Magnitude
        Icon.Position = UDim2.new(
            iconStartPos.X.Scale, iconStartPos.X.Offset + delta.X,
            iconStartPos.Y.Scale, iconStartPos.Y.Offset + delta.Y
        )
    end
end)
table.insert(connections, iconMoveConn)

-- Menu declared BEFORE the handler that references it
local Menu = Instance.new("Frame")
Menu.Size = UDim2.new(0, 380, 0, 460)
Menu.Position = UDim2.new(0, 90, 0, 120)
Menu.BackgroundColor3 = Color3.fromRGB(16, 14, 22)
Menu.BorderSizePixel = 0; Menu.Visible = false; Menu.Active = true
Menu.Parent = ScreenGui
local MC = Instance.new("UICorner"); MC.CornerRadius = UDim.new(0, 14); MC.Parent = Menu
local MS = Instance.new("UIStroke"); MS.Color = Color3.fromRGB(180, 130, 255); MS.Thickness = 1; MS.Transparency = 0.4; MS.Parent = Menu

local iconUpConn = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if iconDragging and iconTotalMoved < 5 then
            if Menu then Menu.Visible = not Menu.Visible end
        end
        iconDragging = false
    end
end)
table.insert(connections, iconUpConn)

-- === MENU CHILDREN ===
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
    btn.Size = UDim2.new(0, 110, 0, 28)
    btn.BackgroundColor3 = Color3.fromRGB(35, 30, 48)
    btn.Text = name
    btn.TextColor3 = Color3.fromRGB(200, 200, 210)
    btn.TextSize = 13; btn.Font = Enum.Font.GothamBold
    btn.BorderSizePixel = 0; btn.AutoButtonColor = false
    btn.Parent = TabBar
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = btn
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
end

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -20, 1, -150)
Content.Position = UDim2.new(0, 10, 0, 96)
Content.BackgroundTransparency = 1; Content.Parent = Menu

local function makePage(name)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundTransparency = 1; frame.Visible = false
    frame.Parent = Content
    local sc = Instance.new("ScrollingFrame")
    sc.Size = UDim2.new(1, 0, 1, 0); sc.BackgroundTransparency = 1
    sc.BorderSizePixel = 0; sc.ScrollBarThickness = 4
    sc.ScrollBarImageColor3 = Color3.fromRGB(180, 130, 255)
    sc.CanvasSize = UDim2.new(0, 0, 0, 0)
    sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sc.Parent = frame
    local lay = Instance.new("UIListLayout"); lay.Padding = UDim.new(0, 6)
    lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Parent = sc
    Pages[name] = frame
    return sc
end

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
        local a = getter()
        TweenService:Create(box, TweenInfo.new(0.15), {BackgroundColor3 = a and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(50, 45, 60)}):Play()
        TweenService:Create(dot, TweenInfo.new(0.15), {Position = a and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)}):Play()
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

local rgbScroll = makePage("RGB")
local previewBoxFrame, previewSkelFrame, previewArrowFrame, previewNameFrame

local function makeColorPicker(text, getter, setter, parent, previewRef)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 130)
    frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
    frame.BorderSizePixel = 0; frame.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = frame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 0, 30); lbl.Position = UDim2.new(0, 12, 0, 2)
    lbl.BackgroundTransparency = 1; lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(230, 230, 240); lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame

    local preview = Instance.new("Frame")
    preview.Size = UDim2.new(0, 28, 0, 28); preview.Position = UDim2.new(1, -40, 0, 2)
    preview.BackgroundColor3 = getter(); preview.BorderSizePixel = 0; preview.Parent = frame
    local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 5); pc.Parent = preview

    local r, g, b = getter().R, getter().G, getter().B
    local function apply()
        local col = Color3.new(r, g, b)
        setter(col); preview.BackgroundColor3 = col
        if previewRef then previewRef(col) end
    end

    local function row(y, name, val, cb)
        local rowF = Instance.new("Frame")
        rowF.Size = UDim2.new(1, -24, 0, 26); rowF.Position = UDim2.new(0, 12, 0, y)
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

    row(40, "R", r, function(v) r = v; apply() end)
    row(66, "G", g, function(v) g = v; apply() end)
    row(92, "B", b, function(v) b = v; apply() end)
end

makeLabel("COLORS", rgbScroll)
makeColorPicker("Box Color", function() return CFG.BoxColor end, function(c) CFG.BoxColor = c end, rgbScroll, function(c) if previewBoxFrame then previewBoxFrame.UIStroke.Color = c; previewBoxFrame.BackgroundColor3 = c end end)
makeColorPicker("Skeleton Color", function() return CFG.SkeletonColor end, function(c) CFG.SkeletonColor = c end, rgbScroll, function(c) if previewSkelFrame then previewSkelFrame.UIStroke.Color = c end end)
makeColorPicker("Arrow Color", function() return CFG.ArrowColor end, function(c) CFG.ArrowColor = c end, rgbScroll, function(c) if previewArrowFrame then previewArrowFrame.TextColor3 = c end end)
makeColorPicker("Name Color", function() return CFG.NameColor end, function(c) CFG.NameColor = c end, rgbScroll, function(c) if previewNameFrame then previewNameFrame.TextColor3 = c end end)

local previewScroll = makePage("Preview")
local previewHolder = Instance.new("Frame")
previewHolder.Size = UDim2.new(1, -20, 0, 250); previewHolder.Position = UDim2.new(0, 10, 0, 10)
previewHolder.BackgroundColor3 = Color3.fromRGB(10, 9, 14)
previewHolder.BorderSizePixel = 0; previewHolder.Parent = previewScroll
local phc = Instance.new("UICorner"); phc.CornerRadius = UDim.new(0, 10); phc.Parent = previewHolder

local vpf = Instance.new("ViewportFrame")
vpf.Size = UDim2.new(1, -20, 1, -20); vpf.Position = UDim2.new(0, 10, 0, 10)
vpf.BackgroundTransparency = 1; vpf.Ambient = Color3.fromRGB(200, 200, 220)
vpf.LightColor = Color3.fromRGB(255, 255, 255); vpf.Parent = previewHolder
local world = Instance.new("WorldModel"); world.Parent = vpf

local function makePart(name, size, pos, color)
    local p = Instance.new("Part")
    p.Name = name; p.Size = size; p.Position = pos
    p.Anchored = true; p.CanCollide = false
    p.Color = color or Color3.fromRGB(200, 200, 200)
    p.Material = Enum.Material.SmoothPlastic; p.Parent = world
    return p
end

makePart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 2.8, 0), Color3.fromRGB(255, 220, 170))
makePart("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 1, 0), Color3.fromRGB(60, 90, 180))
makePart("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 1, 0), Color3.fromRGB(255, 220, 170))
makePart("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 1, 0), Color3.fromRGB(255, 220, 170))
makePart("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -1, 0), Color3.fromRGB(40, 45, 60))
makePart("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, -1, 0), Color3.fromRGB(40, 45, 60))

local cam = Instance.new("Camera")
cam.FieldOfView = 40; cam.Parent = vpf; vpf.CurrentCamera = cam
cam.CFrame = CFrame.new(Vector3.new(0, 1, 7), Vector3.new(0, 1, 0))

local rot = 0
table.insert(connections, RunService.RenderStepped:Connect(function(dt)
    if not previewHolder.Visible then return end
    rot = rot + dt * 0.6
    cam.CFrame = CFrame.new(Vector3.new(math.sin(rot) * 7, 1.5, math.cos(rot) * 7), Vector3.new(0, 1, 0))
end))

local overlay = Instance.new("Frame")
overlay.Size = UDim2.new(1, 0, 1, 0); overlay.BackgroundTransparency = 1; overlay.Parent = vpf

previewBoxFrame = Instance.new("Frame")
previewBoxFrame.Size = UDim2.new(0, 120, 0, 180); previewBoxFrame.Position = UDim2.new(0.5, -60, 0.5, -90)
previewBoxFrame.BackgroundTransparency = 0.85; previewBoxFrame.BackgroundColor3 = CFG.BoxColor
previewBoxFrame.BorderSizePixel = 0; previewBoxFrame.Visible = CFG.ShowBox; previewBoxFrame.Parent = overlay
local pbfc = Instance.new("UICorner"); pbfc.CornerRadius = UDim.new(0, 4); pbfc.Parent = previewBoxFrame
local pbfs = Instance.new("UIStroke"); pbfs.Color = CFG.BoxColor; pbfs.Thickness = 2; pbfs.Parent = previewBoxFrame
previewBoxFrame.UIStroke = pbfs

previewNameFrame = Instance.new("TextLabel")
previewNameFrame.Size = UDim2.new(0, 200, 0, 20); previewNameFrame.Position = UDim2.new(0.5, -100, 0.5, -115)
previewNameFrame.BackgroundTransparency = 1; previewNameFrame.Text = "PreviewPlayer [42m]"
previewNameFrame.TextColor3 = CFG.NameColor; previewNameFrame.TextSize = 13
previewNameFrame.Font = Enum.Font.GothamBold; previewNameFrame.TextStrokeTransparency = 0
previewNameFrame.Visible = CFG.ShowName; previewNameFrame.Parent = overlay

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

local skelLines = {
    makeSkelLine(0, -45, 0, -18), makeSkelLine(0, -18, 0, 28),
    makeSkelLine(0, -18, -30, -5), makeSkelLine(-30, -5, -45, 35),
    makeSkelLine(0, -18, 30, -5), makeSkelLine(30, -5, 45, 35),
    makeSkelLine(0, 28, -22, 62), makeSkelLine(-22, 62, -22, 98),
    makeSkelLine(0, 28, 22, 62), makeSkelLine(22, 62, 22, 98),
}
for _, line in ipairs(skelLines) do line.Visible = CFG.ShowSkeleton end

previewArrowFrame = Instance.new("TextLabel")
previewArrowFrame.Size = UDim2.new(0, 40, 0, 40); previewArrowFrame.Position = UDim2.new(0.5, -20, 1, -55)
previewArrowFrame.BackgroundTransparency = 1; previewArrowFrame.Text = "▲"
previewArrowFrame.TextColor3 = CFG.ArrowColor; previewArrowFrame.TextSize = 32
previewArrowFrame.Font = Enum.Font.GothamBold; previewArrowFrame.Visible = CFG.ShowArrows
previewArrowFrame.Parent = overlay

table.insert(connections, RunService.RenderStepped:Connect(function()
    if previewBoxFrame then previewBoxFrame.Visible = CFG.ShowBox end
    if previewNameFrame then previewNameFrame.Visible = CFG.ShowName end
    for _, line in ipairs(skelLines) do
        line.Visible = CFG.ShowSkeleton; line.BackgroundColor3 = CFG.SkeletonColor
    end
    if previewArrowFrame then previewArrowFrame.Visible = CFG.ShowArrows; previewArrowFrame.TextColor3 = CFG.ArrowColor end
end))

makeTab("ESP")
makeTab("RGB")
makeTab("Preview")
switchTab("ESP")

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
                for _, l in pairs(obj) do pcall(function() l:Remove() end) end
            elseif obj.Remove then pcall(function() obj:Remove() end) end
        end
    end
    Drawings = {}
    pcall(function() ScreenGui:Destroy() end)
    print("[orlony] unloaded.")
end)

-- Drag: Header ignores clicks that land on CloseBtn
local menuDragging, menuDragStart, menuStartPos = false, nil, nil
Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        local mp = UserInputService:GetMouseLocation()
        local cb = CloseBtn.AbsolutePosition
        local cs = CloseBtn.AbsoluteSize
        if mp.X >= cb.X and mp.X <= cb.X + cs.X and mp.Y >= cb.Y and mp.Y <= cb.Y + cs.Y then
            return -- clicked close, do not drag
        end
        menuDragging = true; menuDragStart = input.Position; menuStartPos = Menu.Position
    end
end)
local mc1 = UserInputService.InputChanged:Connect(function(input)
    if menuDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - menuDragStart
        Menu.Position = UDim2.new(menuStartPos.X.Scale, menuStartPos.X.Offset + d.X, menuStartPos.Y.Scale, menuStartPos.Y.Offset + d.Y)
    end
end)
table.insert(connections, mc1)
local mc2 = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        menuDragging = false
    end
end)
table.insert(connections, mc2)

CloseBtn.MouseButton1Click:Connect(function() Menu.Visible = false end)

print("[orlony] loaded. Click ◈ to open menu.")
