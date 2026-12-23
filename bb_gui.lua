local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

local lp = Players.LocalPlayer
local Camera = workspace.CurrentCamera
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if workspace.CurrentCamera then Camera = workspace.CurrentCamera end
end)

-- ================= CONFIG =================
local CONFIG = {
    aimbot      = true,
    esp         = true,
    fov         = 300,
    color       = Color3.fromRGB(180, 80, 255),
    colorIndex  = 1,
    aimSpeed    = 0.55,
    partSmooth  = 0.25,
    aimSwitch   = 0.45,
    transition  = 0.15,
    prediction  = 1.0,
    bulletSpeed = 2500,
    teamCheck   = true,
    maxLockDist = 1200,
    keepTarget  = true,
    keyAimBot   = Enum.UserInputType.MouseButton2,
}
_G.BB_Config = CONFIG

-- состояние (должно быть объявлено до событий)
local aiming = false
local lockedModel = nil
local currentAimIndex = 1
local lastSwitch = 0
local lastTargetModel = nil
local partSwitchTime = 0
local lastPartIndex = 0
local espLastFrame = 0
local fovCircle = nil

-- ================= THEMES =================
local themes = {
    {name = "Purple",  text = Color3.fromRGB(180, 80, 255),  stroke = Color3.fromRGB(130, 30, 200)},
    {name = "Red",     text = Color3.fromRGB(255, 50, 50),   stroke = Color3.fromRGB(200, 0, 0)},
    {name = "Blue",    text = Color3.fromRGB(50, 150, 255),  stroke = Color3.fromRGB(0, 100, 200)},
    {name = "Green",   text = Color3.fromRGB(50, 255, 50),   stroke = Color3.fromRGB(0, 200, 0)},
    {name = "Orange",  text = Color3.fromRGB(255, 150, 50),  stroke = Color3.fromRGB(200, 100, 0)},
    {name = "Yellow",  text = Color3.fromRGB(255, 255, 50),  stroke = Color3.fromRGB(200, 200, 0)},
    {name = "Cyan",    text = Color3.fromRGB(50, 255, 255),  stroke = Color3.fromRGB(0, 200, 200)},
    {name = "Pink",    text = Color3.fromRGB(255, 100, 200), stroke = Color3.fromRGB(200, 50, 150)},
    {name = "Rainbow", text = nil, stroke = nil},
}

local currentTheme = CONFIG.colorIndex
local currentTextColor = themes[currentTheme].text or themes[1].text
local currentStrokeColor = themes[currentTheme].stroke or themes[1].stroke
local rainbowActive = false

-- ================= ВЕРХНИЙ СЛОЙ GUI =================
local function getSafeParent()
    local okH, hui = pcall(function()
        if typeof(gethui) == "function" then return gethui() end
        return nil
    end)
    if okH and typeof(hui) == "Instance" then
        return hui
    end

    local canCore = false
    pcall(function()
        if syn and typeof(syn.protect_gui) == "function" then canCore = true end
        if typeof(protect_gui) == "function" then canCore = true end
    end)
    if canCore then
        local okC, cg = pcall(function() return CoreGui end)
        if okC and typeof(cg) == "Instance" then
            return cg
        end
    end

    return lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui")
end

local parentGui = getSafeParent()
local pg = lp:FindFirstChildOfClass("PlayerGui")
if pg and pg:FindFirstChild("BBMenu") then pcall(function() pg.BBMenu:Destroy() end) end
if parentGui and parentGui:FindFirstChild("BBMenu") then pcall(function() parentGui.BBMenu:Destroy() end) end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BBMenu"
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 2147483647
screenGui.IgnoreGuiInset = true

if typeof(protect_gui) == "function" then
    pcall(protect_gui, screenGui)
elseif syn and typeof(syn.protect_gui) == "function" then
    pcall(syn.protect_gui, screenGui)
end

local okParent = pcall(function() screenGui.Parent = parentGui end)
if not okParent or not screenGui.Parent then
    screenGui.Parent = lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui")
end

-- ================= ОСНОВНОЕ ОКНО =================
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 297, 0, 222)
mainFrame.Position = UDim2.new(0.6, 0, 0.25, 0)
mainFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
mainFrame.BackgroundTransparency = 0.25
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Parent = screenGui
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 20)

local mainStroke = Instance.new("UIStroke")
mainStroke.Thickness = 2
mainStroke.Color = currentStrokeColor
mainStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
mainStroke.Parent = mainFrame

local header = Instance.new("TextLabel")
header.Size = UDim2.new(0, 297, 0, 46)
header.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
header.BackgroundTransparency = 0.65
header.BorderSizePixel = 0
header.Font = Enum.Font.LuckiestGuy
header.TextSize = 24
header.TextColor3 = currentTextColor
header.Text = "Bad Business GUI"
header.Parent = mainFrame
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 20)

local headerStroke = Instance.new("UIStroke")
headerStroke.Thickness = 2
headerStroke.Color = currentStrokeColor
headerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
headerStroke.Parent = header

local themeTexts, themeStrokes = {}, {}
local function regText(o) table.insert(themeTexts, o) end
local function regStroke(o) table.insert(themeStrokes, o) end
regText(header); regStroke(headerStroke); regStroke(mainStroke)

local TI_HOVER = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TI_PRESS = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function createButton(name, text, position)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.new(0, 137, 0, 37)
    b.Position = position
    b.Text = text
    b.TextSize = 18
    b.TextColor3 = currentTextColor
    b.Font = Enum.Font.PermanentMarker
    b.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.Parent = mainFrame
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 15)

    local s = Instance.new("UIStroke")
    s.Color = currentTextColor
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = b
    regText(b); regStroke(s)

    local hovered = false
    b.MouseEnter:Connect(function()
        hovered = true
        TweenService:Create(s, TI_HOVER, {Thickness = 3.5}):Play()
        TweenService:Create(b, TI_HOVER, {BackgroundColor3 = Color3.fromRGB(25, 5, 40)}):Play()
    end)
    b.MouseLeave:Connect(function()
        hovered = false
        TweenService:Create(s, TI_HOVER, {Thickness = 2}):Play()
        TweenService:Create(b, TI_HOVER, {BackgroundColor3 = Color3.fromRGB(0, 0, 0)}):Play()
    end)
    b.MouseButton1Down:Connect(function()
        TweenService:Create(s, TI_PRESS, {Thickness = 4.5}):Play()
        TweenService:Create(b, TI_PRESS, {BackgroundColor3 = Color3.fromRGB(55, 15, 85)}):Play()
    end)
    b.MouseButton1Up:Connect(function()
        if hovered then
            TweenService:Create(s, TI_HOVER, {Thickness = 3.5}):Play()
            TweenService:Create(b, TI_HOVER, {BackgroundColor3 = Color3.fromRGB(25, 5, 40)}):Play()
        else
            TweenService:Create(s, TI_HOVER, {Thickness = 2}):Play()
            TweenService:Create(b, TI_HOVER, {BackgroundColor3 = Color3.fromRGB(0, 0, 0)}):Play()
        end
    end)
    return b
end

-- ================= КНОПКИ =================
local aimbotBtn = createButton("Aimbot", "AIMBOT", UDim2.new(0, 5, 0, 52))
local aimColorBtn = createButton("AimColor", "AIM COLOR", UDim2.new(0, 155, 0, 52))

local sliderFrame = Instance.new("Frame")
sliderFrame.Size = UDim2.new(0, 287, 0, 28)
sliderFrame.Position = UDim2.new(0, 5, 0, 96)
sliderFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
sliderFrame.BackgroundTransparency = 0.25
sliderFrame.BorderSizePixel = 0
sliderFrame.ClipsDescendants = true
sliderFrame.Parent = mainFrame
Instance.new("UICorner", sliderFrame).CornerRadius = UDim.new(0, 14)

local sliderStroke = Instance.new("UIStroke")
sliderStroke.Color = currentTextColor
sliderStroke.Thickness = 2
sliderStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
sliderStroke.Parent = sliderFrame
regStroke(sliderStroke)

local fill = Instance.new("Frame")
fill.Size = UDim2.new(0, 110, 1, 0)
fill.BackgroundColor3 = currentTextColor
fill.BackgroundTransparency = 0.45
fill.BorderSizePixel = 0
fill.ZIndex = 2
fill.Parent = sliderFrame
Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 14)

local knob = Instance.new("Frame")
knob.Size = UDim2.new(0, 18, 0, 18)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.new(0, 110, 0.5, 0)
knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
knob.BorderSizePixel = 0
knob.ZIndex = 3
knob.Parent = sliderFrame
Instance.new("UICorner", knob).CornerRadius = UDim.new(0, 9)

local knobStroke = Instance.new("UIStroke")
knobStroke.Color = currentTextColor
knobStroke.Thickness = 2
knobStroke.Parent = knob
regStroke(knobStroke)

local sliderLabel = Instance.new("TextLabel")
sliderLabel.Size = UDim2.new(1, 0, 1, 0)
sliderLabel.BackgroundTransparency = 1
sliderLabel.Text = "FOV: " .. CONFIG.fov
sliderLabel.Font = Enum.Font.PermanentMarker
sliderLabel.TextSize = 16
sliderLabel.TextColor3 = currentTextColor
sliderLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
sliderLabel.TextStrokeTransparency = 0.4
sliderLabel.ZIndex = 4
sliderLabel.Parent = sliderFrame
regText(sliderLabel)

local colorBtn = createButton("ThemeColor", "COLOR", UDim2.new(0, 5, 0, 132))
local espBtn = createButton("ESP", "ESP", UDim2.new(0, 155, 0, 132))
local deleteBtn = createButton("DeleteGui", "DELETE GUI", UDim2.new(0, 5, 0, 175))
local hideBtn = createButton("HideGui", "HIDE GUI", UDim2.new(0, 155, 0, 175))

local function refreshAimbot()
    aimbotBtn.Text = "AIMBOT: " .. (CONFIG.aimbot and "ON" or "OFF")
end
local function refreshEsp()
    espBtn.Text = "ESP: " .. (CONFIG.esp and "ON" or "OFF")
end
aimbotBtn.MouseButton1Click:Connect(function()
    CONFIG.aimbot = not CONFIG.aimbot
    refreshAimbot()
end)
espBtn.MouseButton1Click:Connect(function()
    CONFIG.esp = not CONFIG.esp
    refreshEsp()
end)
refreshAimbot(); refreshEsp()

-- FOV slider
local sliderDragging = false
local function updateSlider(v)
    v = math.clamp(math.floor(v + 0.5), 10, 360)
    CONFIG.fov = v
    local frac = (v - 10) / 350
    local w = sliderFrame.AbsoluteSize.X
    if w < 10 then w = 287 end
    local padded = w - 18
    local x = 9 + frac * padded
    fill.Size = UDim2.new(0, x, 1, 0)
    knob.Position = UDim2.new(0, x, 0.5, 0)
    sliderLabel.Text = "FOV: " .. v
end
local function sliderFromMouse(mp)
    local ap = sliderFrame.AbsolutePosition
    local w = sliderFrame.AbsoluteSize.X
    if w < 10 then w = 287 end
    local rel = math.clamp((mp.X - ap.X - 9) / math.max(1, w - 18), 0, 1)
    updateSlider(10 + rel * 350)
end
sliderFrame.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = true
        sliderFromMouse(i.Position)
    end
end)
knob.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = true
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if sliderDragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        sliderFromMouse(i.Position)
    end
end)
UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = false
    end
end)
updateSlider(CONFIG.fov)

-- Drag
local dragging, dragStart, startPos = false, nil, nil
header.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true; dragStart = i.Position; startPos = mainFrame.Position
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
        local d = i.Position - dragStart
        mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)

-- Themes
local function applyThemeColors(tc, sc)
    currentTextColor = tc
    currentStrokeColor = sc
    for i = 1, #themeTexts do
        local o = themeTexts[i]
        if o and o.Parent then
            if o.Name == "HexInput" then o.TextColor3 = Color3.fromRGB(255, 255, 255)
            else o.TextColor3 = tc end
        end
    end
    for i = 1, #themeStrokes do
        local o = themeStrokes[i]
        if o and o.Parent then o.Color = sc end
    end
    fill.BackgroundColor3 = tc
    sliderLabel.TextColor3 = tc
end

local function applyTheme(idx)
    local t = themes[idx]
    if not t then return end
    rainbowActive = false
    if t.text == nil then
        rainbowActive = true
        task.spawn(function()
            local hue = 0
            while rainbowActive and screenGui.Parent do
                hue = (hue + 0.015) % 1
                applyThemeColors(Color3.fromHSV(hue, 1, 1), Color3.fromHSV((hue + 0.5) % 1, 1, 0.7))
                task.wait(0.05)
            end
        end)
        return
    end
    applyThemeColors(t.text, t.stroke)
end

colorBtn.MouseButton1Click:Connect(function()
    CONFIG.colorIndex = (CONFIG.colorIndex % #themes) + 1
    applyTheme(CONFIG.colorIndex)
end)
applyTheme(CONFIG.colorIndex)

-- Aim Color panel
local aimColorPanel = Instance.new("Frame")
aimColorPanel.Size = UDim2.new(0, 250, 0, 280)
aimColorPanel.Position = UDim2.new(0, 305, 0, 0)
aimColorPanel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
aimColorPanel.BackgroundTransparency = 0.25
aimColorPanel.BorderSizePixel = 0
aimColorPanel.Visible = false
aimColorPanel.Active = true
aimColorPanel.Parent = mainFrame
Instance.new("UICorner", aimColorPanel).CornerRadius = UDim.new(0, 20)

local aimColorStroke = Instance.new("UIStroke")
aimColorStroke.Color = currentTextColor
aimColorStroke.Thickness = 2
aimColorStroke.Parent = aimColorPanel
regStroke(aimColorStroke)

local aimColorTitle = Instance.new("TextLabel")
aimColorTitle.Size = UDim2.new(1, 0, 0, 35)
aimColorTitle.BackgroundTransparency = 1
aimColorTitle.Text = "AIM COLOR"
aimColorTitle.Font = Enum.Font.LuckiestGuy
aimColorTitle.TextSize = 20
aimColorTitle.TextColor3 = currentTextColor
aimColorTitle.Parent = aimColorPanel
regText(aimColorTitle)

local wheelClip = Instance.new("Frame")
wheelClip.Size = UDim2.new(0, 160, 0, 160)
wheelClip.Position = UDim2.new(0.5, -80, 0, 38)
wheelClip.BackgroundTransparency = 1
wheelClip.ClipsDescendants = true
wheelClip.Active = true
wheelClip.Parent = aimColorPanel
Instance.new("UICorner", wheelClip).CornerRadius = UDim.new(1, 0)

local wheelBuilt, wheelBuilding = false, false
local function buildWheel()
    if wheelBuilt or wheelBuilding then return end
    wheelBuilding = true
    task.spawn(function()
        local size, cells = 160, 16
        local cellSize = size / cells
        local count = 0
        for iy = 0, cells - 1 do
            for ix = 0, cells - 1 do
                local dx = ((ix + 0.5) / cells * 2) - 1
                local dy = ((iy + 0.5) / cells * 2) - 1
                local dist = math.sqrt(dx * dx + dy * dy)
                if dist <= 1 then
                    local angle = math.atan2(dx, -dy)
                    local hue = (angle / (2 * math.pi)) % 1
                    local sat = math.clamp(dist, 0, 1)
                    local cell = Instance.new("Frame")
                    cell.BorderSizePixel = 0
                    cell.BackgroundColor3 = Color3.fromHSV(hue, sat, 1)
                    cell.Position = UDim2.new(0, ix * cellSize, 0, iy * cellSize)
                    cell.Size = UDim2.new(0, cellSize + 1, 0, cellSize + 1)
                    cell.ZIndex = 1
                    cell.Parent = wheelClip
                    count = count + 1
                    if count % 24 == 0 then task.wait() end
                end
            end
        end
        wheelBuilt = true
        wheelBuilding = false
    end)
end

local hexInput = Instance.new("TextBox")
hexInput.Name = "HexInput"
hexInput.Size = UDim2.new(0, 96, 0, 24)
hexInput.Position = UDim2.new(0.5, -48, 1, -56)
hexInput.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
hexInput.BackgroundTransparency = 0.3
hexInput.BorderSizePixel = 0
hexInput.Text = "#FF8080"
hexInput.PlaceholderText = "#RRGGBB"
hexInput.Font = Enum.Font.PermanentMarker
hexInput.TextSize = 15
hexInput.TextColor3 = Color3.fromRGB(255, 255, 255)
hexInput.ClearTextOnFocus = false
hexInput.TextEditable = true
hexInput.Parent = aimColorPanel
Instance.new("UICorner", hexInput).CornerRadius = UDim.new(0, 8)

local hexStroke = Instance.new("UIStroke")
hexStroke.Color = currentTextColor
hexStroke.Thickness = 1.5
hexStroke.Parent = hexInput
regStroke(hexStroke)

local previewBox = Instance.new("Frame")
previewBox.Size = UDim2.new(0, 46, 0, 16)
previewBox.Position = UDim2.new(0.5, -23, 1, -24)
previewBox.BackgroundColor3 = CONFIG.color
previewBox.BorderSizePixel = 0
previewBox.Parent = aimColorPanel
Instance.new("UICorner", previewBox).CornerRadius = UDim.new(0, 6)

local function colorToHex(c)
    return string.format("#%02X%02X%02X",
        math.floor(c.R * 255 + 0.5),
        math.floor(c.G * 255 + 0.5),
        math.floor(c.B * 255 + 0.5))
end

local function setAimColor(c, updateInput)
    CONFIG.color = c
    if updateInput ~= false and not hexInput:IsFocused() then
        hexInput.Text = colorToHex(c)
    end
    previewBox.BackgroundColor3 = c
    if fovCircle then fovCircle.Color = c end
end

setAimColor(CONFIG.color, true)

hexInput.FocusLost:Connect(function()
    local txt = hexInput.Text:gsub("#", ""):gsub("%s", "")
    if #txt == 6 and txt:match("^[0-9a-fA-F]+$") then
        local r = tonumber(txt:sub(1, 2), 16) / 255
        local g = tonumber(txt:sub(3, 4), 16) / 255
        local b = tonumber(txt:sub(5, 6), 16) / 255
        setAimColor(Color3.new(r, g, b), true)
    else
        hexInput.Text = colorToHex(CONFIG.color)
    end
end)

local wheelDragging = false
local function wheelColor(mp)
    local ap = wheelClip.AbsolutePosition
    local as = wheelClip.AbsoluteSize
    local cx, cy = ap.X + as.X / 2, ap.Y + as.Y / 2
    local radius = as.X / 2
    local dx, dy = mp.X - cx, mp.Y - cy
    local dist = math.sqrt(dx * dx + dy * dy)
    local sat = math.clamp(dist / radius, 0, 1)
    local angle = math.atan2(dx, -dy)
    local hue = (angle / (2 * math.pi)) % 1
    setAimColor(Color3.fromHSV(hue, sat, 1), true)
end
wheelClip.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        buildWheel()
        wheelDragging = true
        wheelColor(i.Position)
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if wheelDragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        wheelColor(i.Position)
    end
end)
UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        wheelDragging = false
    end
end)

aimColorBtn.MouseButton1Click:Connect(function()
    aimColorPanel.Visible = not aimColorPanel.Visible
    if aimColorPanel.Visible then buildWheel() end
end)

-- Hide keybind (текст кнопки не меняется)
local isBinding = false
local toggleKey = nil
hideBtn.MouseButton1Click:Connect(function()
    isBinding = true
end)
UserInputService.InputBegan:Connect(function(i, gp)
    if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if isBinding then
        toggleKey = i.KeyCode
        isBinding = false
        return
    end
    if gp then return end
    if toggleKey and i.KeyCode == toggleKey then
        mainFrame.Visible = not mainFrame.Visible
    end
end)

deleteBtn.MouseButton1Click:Connect(function()
    rainbowActive = false
    if fovCircle then pcall(function() fovCircle:Remove() end) end
    screenGui:Destroy()
end)

-- ================= AIM KEYBIND =================
UserInputService.InputBegan:Connect(function(input, gp)
    if gp and input.UserInputType ~= Enum.UserInputType.MouseButton2 then return end
    if CONFIG.aimbot and input.UserInputType == CONFIG.keyAimBot then
        aiming = true
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == CONFIG.keyAimBot then
        aiming = false
        lockedModel = nil
    end
end)

-- ================= CHARACTERS CACHE =================
local charsList = {}
local charsFolder = nil
local partsCache = setmetatable({}, {__mode = "k"})

local function getModelParts(model)
    local p = partsCache[model]
    if p and p.head and p.head.Parent then return p end
    local body = model:FindFirstChild("Body")
    if not body then return nil end
    local head = body:FindFirstChild("Head")
    local chest = body:FindFirstChild("Chest") or body:FindFirstChild("Hips")
    local hips = body:FindFirstChild("Hips")
    local lfoot = body:FindFirstChild("LeftFoot")
    local rfoot = body:FindFirstChild("RightFoot")
    local health = model:FindFirstChild("Health")
    p = {body = body, head = head, chest = chest, hips = hips, lfoot = lfoot, rfoot = rfoot, health = health}
    partsCache[model] = p
    return p
end

local function hookFolder(f)
    charsFolder = f
    charsList = {}
    if not f then return end
    f.ChildAdded:Connect(function(c)
        if c and c.Parent == charsFolder then table.insert(charsList, c) end
    end)
    f.ChildRemoved:Connect(function(c)
        for i = #charsList, 1, -1 do
            if charsList[i] == c then table.remove(charsList, i); break end
        end
    end)
    for _, c in ipairs(f:GetChildren()) do table.insert(charsList, c) end
end
hookFolder(workspace:FindFirstChild("Characters"))
workspace.ChildAdded:Connect(function(ch)
    if ch.Name == "Characters" then hookFolder(ch) end
end)
workspace.ChildRemoved:Connect(function(ch)
    if ch.Name == "Characters" then hookFolder(workspace:FindFirstChild("Characters")) end
end)
local function getChars() return charsList end

-- ================= TEAM CHECK =================
local hasNameGui = {}
local lastGuiScan = 0
local guiScanRequested = true

local function charFromAdornee(ad)
    local cur = ad
    while cur do
        local p = cur.Parent
        if p and p.Name == "Characters" then return cur end
        cur = p
    end
    return nil
end

local function scanNameGuis()
    local map = {}
    local function scanRoot(root)
        if not root then return end
        local ok, desc = pcall(function() return root:GetDescendants() end)
        if ok and desc then
            for i = 1, #desc do
                local d = desc[i]
                if d:IsA("BillboardGui") and d.Name == "NameGui" and d.Adornee then
                    local char = charFromAdornee(d.Adornee)
                    if char then map[char] = true end
                end
            end
        end
    end
    scanRoot(lp:FindFirstChildOfClass("PlayerGui"))
    scanRoot(CoreGui)
    hasNameGui = map
    guiScanRequested = false
end

local function isTeammate(model)
    if not CONFIG.teamCheck then return false end
    return hasNameGui[model] == true
end

workspace.ChildAdded:Connect(function(ch)
    if ch.Name == "Characters" then guiScanRequested = true end
end)

-- ================= VISIBILITY =================
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true
do
    local list = {}
    local geom = workspace:FindFirstChild("Geometry")
    if geom then table.insert(list, geom) end
    if workspace.Terrain then table.insert(list, workspace.Terrain) end
    rayParams.FilterDescendantsInstances = list
end

local function isVisible(part)
    if not Camera or not part then return false end
    local origin = Camera.CFrame.Position
    local dir = part.Position - origin
    local dist = dir.Magnitude
    if dist < 0.1 then return true end
    local res = workspace:Raycast(origin, dir, rayParams)
    if res then return res.Distance >= dist - 0.35 end
    return true
end

-- ================= FOV CIRCLE =================
fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1.5
fovCircle.NumSides = 60
fovCircle.Filled = false
fovCircle.Color = CONFIG.color
fovCircle.Transparency = 1
fovCircle.Visible = false

-- ================= ESP =================
local espObjects = {}

local function ensureESP(model)
    local o = espObjects[model]
    if o then return o end
    local box = Drawing.new("Square")
    box.Thickness = 1
    box.Filled = false
    box.Color = Color3.fromRGB(255, 60, 60)
    box.Visible = false
    local hp = Drawing.new("Text")
    hp.Size = 13
    hp.Center = true
    hp.Outline = true
    hp.Color = Color3.fromRGB(0, 255, 0)
    hp.Visible = false
    o = {box = box, hp = hp}
    espObjects[model] = o
    return o
end

local function removeESP(model)
    local o = espObjects[model]
    if not o then return end
    pcall(function() o.box:Remove(); o.hp:Remove() end)
    espObjects[model] = nil
end

local function alive(model)
    local h = model:FindFirstChild("Health")
    if not h then return false end
    local v = h.Value
    return typeof(v) == "number" and v > 0
end

local function isSelf(model, head)
    if lp.Character == model then return true end
    if not head or not Camera then return true end
    return (Camera.CFrame.Position - head.Position).Magnitude < 2.5
end

local function updateESP()
    for m in pairs(espObjects) do
        if not m.Parent then removeESP(m) end
    end
    if not CONFIG.esp then
        for _, o in pairs(espObjects) do
            o.box.Visible = false
            o.hp.Visible = false
        end
        return
    end
    if not Camera then return end
    local chars = getChars()
    for i = 1, #chars do
        local model = chars[i]
        local p = getModelParts(model)
        if p and p.head and p.chest and alive(model) and not isSelf(model, p.head) and not isTeammate(model) then
            local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
            local any = false
            local pts = {p.head, p.chest, p.hips, p.lfoot, p.rfoot}
            for j = 1, #pts do
                local part = pts[j]
                if part and part.Parent then
                    local sp = Camera:WorldToViewportPoint(part.Position)
                    if sp.Z > 0 then
                        any = true
                        if sp.X < minX then minX = sp.X end
                        if sp.Y < minY then minY = sp.Y end
                        if sp.X > maxX then maxX = sp.X end
                        if sp.Y > maxY then maxY = sp.Y end
                    end
                end
            end
            if any then
                local pad = 4
                minX = minX - pad; minY = minY - pad; maxX = maxX + pad; maxY = maxY + pad
                local o = ensureESP(model)
                o.box.Size = Vector2.new(maxX - minX, maxY - minY)
                o.box.Position = Vector2.new(minX, minY)
                o.box.Color = CONFIG.color
                o.box.Visible = true
                o.hp.Text = p.health and tostring(math.floor(p.health.Value)) or ""
                o.hp.Position = Vector2.new((minX + maxX) / 2, maxY + 2)
                o.hp.Visible = true
            else
                local o = espObjects[model]
                if o then o.box.Visible = false; o.hp.Visible = false end
            end
        else
            local o = espObjects[model]
            if o then o.box.Visible = false; o.hp.Visible = false end
        end
    end
end

-- ================= AIM =================
local aimPartNames = {"Head", "Neck", "Chest", "Abdomen", "Hips"}
local visNames = {"Head", "Chest", "Hips"}
local visCache = setmetatable({}, {__mode = "k"})
local visTime = setmetatable({}, {__mode = "k"})

local function getVisibleParts(model, force)
    local now = tick()
    local last = visTime[model] or 0
    if not force and now - last < 0.15 then return visCache[model] or {} end
    visTime[model] = now
    local p = getModelParts(model)
    if not p or not p.body then visCache[model] = {}; return {} end
    local body = p.body
    local anyVis = false
    local visMap = {}
    for _, n in ipairs(visNames) do
        local part = body:FindFirstChild(n)
        if part and part:IsA("BasePart") and isVisible(part) then
            anyVis = true; visMap[n] = true
        end
    end
    if not anyVis then visCache[model] = {}; return {} end
    local parts = {}
    for _, n in ipairs(aimPartNames) do
        local part = body:FindFirstChild(n)
        if part and part:IsA("BasePart") then
            if visMap[n] ~= nil then
                if visMap[n] then table.insert(parts, part) end
            else
                table.insert(parts, part)
            end
        end
    end
    visCache[model] = parts
    return parts
end

local function getTargetCenter(model)
    local p = getModelParts(model)
    if not p then return nil end
    if p.head and p.chest then return (p.head.Position + p.chest.Position) * 0.5
    elseif p.head then return p.head.Position
    elseif p.chest then return p.chest.Position end
    return nil
end

local function lockedTargetValid(model)
    if not model or not model.Parent then return false end
    local p = getModelParts(model)
    if not p or not p.head then return false end
    if not alive(model) then return false end
    if isSelf(model, p.head) then return false end
    if isTeammate(model) then return false end
    local center = getTargetCenter(model)
    if not center then return false end
    local dist = (Camera.CFrame.Position - center).Magnitude
    if dist > CONFIG.maxLockDist then return false end
    if #getVisibleParts(model) == 0 then return false end
    return true
end

local function getBestTarget()
    if not Camera then return nil, nil end
    if CONFIG.keepTarget and lockedModel then
        if lockedTargetValid(lockedModel) then
            local p = getModelParts(lockedModel)
            return lockedModel, p and p.head
        else
            lockedModel = nil
        end
    end
    local center = Camera.ViewportSize / 2
    local bestModel, bestHead, bestDist = nil, nil, CONFIG.fov
    local chars = getChars()
    for i = 1, #chars do
        local model = chars[i]
        local p = getModelParts(model)
        if p and p.head and alive(model) and not isSelf(model, p.head) and not isTeammate(model) then
            local tpos = getTargetCenter(model)
            if tpos then
                local sp = Camera:WorldToViewportPoint(tpos)
                if sp.Z > 0 then
                    local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if d < bestDist then
                        if #getVisibleParts(model, true) > 0 then
                            bestDist = d
                            bestModel = model
                            bestHead = p.head
                        end
                    end
                end
            end
        end
    end
    if CONFIG.keepTarget and bestModel then lockedModel = bestModel end
    return bestModel, bestHead
end

local function predictPos(part, camPos)
    local pos = part.Position
    if CONFIG.prediction <= 0 or CONFIG.bulletSpeed <= 0 then return pos end
    local vel = part.AssemblyLinearVelocity
    if vel.Magnitude < 1 then return pos end
    local dist = (pos - camPos).Magnitude
    local travel = dist / CONFIG.bulletSpeed
    return pos + vel * (travel * CONFIG.prediction)
end

-- ================= MAIN LOOP =================
RunService.RenderStepped:Connect(function()
    local now = tick()
    if now - lastGuiScan > 2.0 or guiScanRequested then
        lastGuiScan = now
        scanNameGuis()
    end
    if now - espLastFrame > 0.03 then
        espLastFrame = now
        updateESP()
    end

    if fovCircle and Camera then
        fovCircle.Position = Camera.ViewportSize / 2
        fovCircle.Radius = CONFIG.fov
        fovCircle.Color = CONFIG.color
        fovCircle.Visible = CONFIG.aimbot
    end
end)

RunService:BindToRenderStep("BB_Aim", 10000, function()
    if not Camera then return end
    if not (CONFIG.aimbot and aiming) then
        lastTargetModel = nil
        lockedModel = nil
        return
    end
    local model, head = getBestTarget()
    if model then
        local parts = getVisibleParts(model)
        if #parts > 0 then
            local isNew = model ~= lastTargetModel
            if isNew then
                lastTargetModel = model
                currentAimIndex = 1
                lastSwitch = tick()
                partSwitchTime = tick() - CONFIG.transition
                lastPartIndex = 1
            else
                if tick() - lastSwitch > CONFIG.aimSwitch then
                    currentAimIndex = currentAimIndex % #parts + 1
                    lastSwitch = tick()
                    if currentAimIndex ~= lastPartIndex then
                        partSwitchTime = tick()
                        lastPartIndex = currentAimIndex
                    end
                end
            end
            local part = parts[currentAimIndex] or parts[1]
            local camPos = Camera.CFrame.Position
            local aimPos = predictPos(part, camPos)
            local sp = Camera:WorldToViewportPoint(aimPos)
            if sp.Z > 0 then
                local center = Camera.ViewportSize / 2
                local dx = sp.X - center.X
                local dy = sp.Y - center.Y
                local dtSwitch = tick() - partSwitchTime
                local factor
                if dtSwitch < CONFIG.transition then
                    local t = dtSwitch / CONFIG.transition
                    factor = CONFIG.partSmooth + (CONFIG.aimSpeed - CONFIG.partSmooth) * t
                else
                    factor = CONFIG.aimSpeed
                end
                if math.abs(dx) > 0.05 or math.abs(dy) > 0.05 then
                    if mousemoverel then
                        mousemoverel(dx * factor, dy * factor)
                    end
                end
            end
        end
    else
        lastTargetModel = nil
    end
end)