-- ESP: бокс + HP | F1 вкл, F2 выкл
local P = game:GetService("Players")
local R = game:GetService("RunService")
local C = workspace.CurrentCamera
local LP = P.LocalPlayer
local on = false
local objs = {}

game:GetService("UserInputService").InputBegan:Connect(function(i, g)
    if g then return end
    if i.KeyCode == Enum.KeyCode.F1 then on = true end
    if i.KeyCode == Enum.KeyCode.F2 then on = false end
end)

R.RenderStepped:Connect(function()
    for _, pl in ipairs(P:GetPlayers()) do
        local d = objs[pl]
        if not d and pl ~= LP then
            local ok, b = pcall(function() return Drawing.new("Square") end)
            if ok then
                b.Thickness, b.Filled, b.Color = 1, false, Color3.fromRGB(0, 255, 120)
                local hb = Drawing.new("Square")
                hb.Thickness, hb.Filled, hb.Color = 0, true, Color3.fromRGB(30, 30, 30)
                local hf = Drawing.new("Square")
                hf.Thickness, hf.Filled, hf.Color = 0, true, Color3.fromRGB(255, 60, 60)
                d = objs[pl] = {box = b, bg = hb, fg = hf}
            end
        end
        if not d then continue end

        local ch = pl.Character
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if not on or not hrp or not hum or hum.Health <= 0 then
            d.box.Visible, d.bg.Visible, d.fg.Visible = false, false, false
            continue
        end

        local t, tO = C:WorldToViewportPoint(hrp.Position + Vector3.new(0, 2.5, 0))
        local b, bO = C:WorldToViewportPoint(hrp.Position - Vector3.new(0, 2.5, 0))
        if not tO or not bO then
            d.box.Visible, d.bg.Visible, d.fg.Visible = false, false, false
            continue
        end

        local h = math.abs(t.Y - b.Y)
        local w = h * 0.6
        local x, y = t.X - w / 2, t.Y

        d.box.Visible = true
        d.box.Size = Vector2.new(w, h)
        d.box.Position = Vector2.new(x, y)

        local r = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
        d.bg.Visible, d.fg.Visible = true, true
        d.bg.Size = Vector2.new(3, h)
        d.bg.Position = Vector2.new(x - 7, y)
        d.fg.Size = Vector2.new(3, h * r)
        d.fg.Position = Vector2.new(x - 7, y + h * (1 - r))
    end
end)