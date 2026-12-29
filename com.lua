local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer

local character
local root
local humanoid
local animator
local enabled = false
local axisModel
local renderConn

local anchorWeight, weldLink
local desyncConn
local stack = 0
local lastToggle = 0
local macroWindow = 0.35
local stackDecay = 0.5

local skipAnims = {
    animation = true, idle = true, walkanim = true, runanim = true,
    jumpanim = true, fallanim = true, climbanim = true, swim = true,
    swimidle = true, sit = true
}

-- GUI
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = lp:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.new(0, 120, 0, 40)
button.Position = UDim2.new(0, 10, 0, 10)
button.Text = "COM OFF"
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.TextColor3 = Color3.new(1, 1, 1)
button.Parent = gui

-- Очистка смещения массы
local function clearWeight()
    if weldLink then weldLink:Destroy() weldLink = nil end
    if anchorWeight then anchorWeight:Destroy() anchorWeight = nil end
end

-- Смещение центра масс (десинк)
local function shiftCenterOfMass(worldPos)
    clearWeight()
    if not root or not root.Parent then return end

    local w = Instance.new("Part")
    w.Name = "ComAnchorPart"
    w.Size = Vector3.new(1, 1, 1)
    w.CFrame = CFrame.new(worldPos)
    w.Transparency = 1
    w.CanCollide = false
    w.CanTouch = false
    w.CanQuery = false
    w.Massless = false
    w.CustomPhysicalProperties = PhysicalProperties.new(100, 0, 0, 0, 0)
    w.Parent = root.Parent

    local link = Instance.new("WeldConstraint")
    link.Part0 = root
    link.Part1 = w
    link.Parent = w

    anchorWeight = w
    weldLink = link
end

local function hasTool()
    if not root or not root.Parent then return false end
    for _, obj in ipairs(root.Parent:GetChildren()) do
        if obj:IsA("Tool") then return true end
    end
    return false
end

local function checkEmote()
    if not animator then return false end
    for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
        if tr.IsPlaying then
            local n = tr.Name:lower()
            if n:find("moon") or not skipAnims[n] or tr.Priority.Value >= Enum.AnimationPriority.Action.Value then
                return true
            end
        end
    end
    return false
end

-- Регистрация переключения Tool (накопление от макроса)
local function registerToggle()
    local now = tick()
    if now - lastToggle <= macroWindow then
        stack = math.min(stack + 1, 10)
    end
    lastToggle = now
    if checkEmote() then
        shiftCenterOfMass(root.Position)
    end
end

local function startDesync()
    if desyncConn then return end
    desyncConn = RunService.Heartbeat:Connect(function(dt)
        if not root or not humanoid then return end
        stack = math.max(0, stack - stackDecay * dt)

        local inGlitch = checkEmote() and hasTool()
        if not inGlitch then
            clearWeight()
            humanoid.WalkSpeed = 16
            return
        end

        local targetSpeed = 60 + stack * 25
        humanoid.WalkSpeed = math.clamp(targetSpeed, 16, 400)
        if root.AssemblyLinearVelocity.Magnitude > 0 then
            root.AssemblyLinearVelocity = root.AssemblyLinearVelocity * (1 + 0.1 + stack * 0.05)
        end
    end)
end

local function stopDesync()
    if desyncConn then
        desyncConn:Disconnect()
        desyncConn = nil
    end
    clearWeight()
    stack = 0
    if humanoid then humanoid.WalkSpeed = 16 end
end

-- Оси COM
local function clearAxis()
    if renderConn then renderConn:Disconnect() renderConn = nil end
    if axisModel then axisModel:Destroy() axisModel = nil end
end

local function createAxis()
    clearAxis()
    axisModel = Instance.new("Model")
    axisModel.Parent = workspace

    local function makePart(size, color)
        local p = Instance.new("Part")
        p.Size = size
        p.Color = color
        p.Material = Enum.Material.Neon
        p.Anchored = true
        p.CanCollide = false
        p.Parent = axisModel
        return p
    end

    local x = makePart(Vector3.new(3, 0.3, 0.3), Color3.fromRGB(255, 0, 0))
    local y = makePart(Vector3.new(0.3, 3, 0.3), Color3.fromRGB(0, 255, 0))
    local z = makePart(Vector3.new(0.3, 0.3, 3), Color3.fromRGB(0, 0, 255))

    renderConn = RunService.RenderStepped:Connect(function()
        if enabled and root and root.Parent then
            local pos = root.AssemblyCenterOfMass
            local rot = root.CFrame - root.Position
            local cf = CFrame.new(pos) * rot
            x.CFrame = cf
            y.CFrame = cf
            z.CFrame = cf
        end
    end)
end

-- Обновление персонажа
local function updateCharacter(char)
    stopDesync()
    clearAxis()
    character = char
    root = char:WaitForChild("HumanoidRootPart")
    humanoid = char:WaitForChild("Humanoid")
    animator = humanoid:WaitForChild("Animator")
    enabled = false
    button.Text = "COM OFF"
    stack = 0
    lastToggle = 0

    char.ChildAdded:Connect(function(obj)
        if obj:IsA("Tool") then registerToggle() end
    end)

    char.ChildRemoved:Connect(function(obj)
        if obj:IsA("Tool") then registerToggle() end
    end)

    humanoid.Died:Connect(function()
        enabled = false
        button.Text = "COM OFF"
        clearAxis()
        stopDesync()
    end)

    startDesync()
end

lp.CharacterAdded:Connect(updateCharacter)
if lp.Character then updateCharacter(lp.Character) end

button.MouseButton1Click:Connect(function()
    enabled = not enabled
    if enabled then
        button.Text = "ON"
        if not axisModel then createAxis() end
    else
        button.Text = "COM OFF"
        clearAxis()
    end
end)
