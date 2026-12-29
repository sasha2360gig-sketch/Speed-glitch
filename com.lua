local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer

local character, root, humanoid, animator
local enabled = false
local axisModel, renderConn
local anchorWeight, weldLink
local desyncConn
local stack = 0
local lastToggle = 0
local macroWindow = 0.6
local active = false

local skipAnims = {
    animation = true, idle = true, walkanim = true, runanim = true,
    jumpanim = true, fallanim = true, climbanim = true, swim = true,
    swimidle = true, sit = true
}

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

local function clearWeight()
    if weldLink then weldLink:Destroy() weldLink = nil end
    if anchorWeight then anchorWeight:Destroy() anchorWeight = nil end
end

local function shiftCenterOfMass(worldPos)
    clearWeight()
    if not root or not root.Parent then return end

    local flatPos = Vector3.new(worldPos.X, root.Position.Y, worldPos.Z)
    local w = Instance.new("Part")
    w.Name = "ComAnchorPart"
    w.Size = Vector3.new(1, 1, 1)
    w.CFrame = CFrame.new(flatPos)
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

-- Ловим любую эмоцию, а не только moon
local function checkEmote()
    if not animator then return false end
    for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
        if tr.IsPlaying then
            local n = tr.Name:lower()
            if n:find("moon") or n:find("emote") or not skipAnims[n] then
                return true
            end
            if tr.Priority.Value >= Enum.AnimationPriority.Action.Value then
                return true
            end
        end
    end
    return false
end

local function startGlitch()
    if active then return end
    active = true
    shiftCenterOfMass(root.Position)
end

local function stopGlitch()
    if not active then return end
    active = false
    clearWeight()
    if humanoid then humanoid.WalkSpeed = 16 end
    stack = 0
end

local function registerToggle()
    local now = tick()
    if now - lastToggle <= macroWindow then
        stack = math.min(stack + 1, 12)
        if checkEmote() then
            startGlitch()
        end
    end
    lastToggle = now
end

local function startDesync()
    if desyncConn then return end
    desyncConn = RunService.Heartbeat:Connect(function(dt)
        if not root or not humanoid then return end
        stack = math.max(0, stack - 0.5 * dt)

        if active then
            if not checkEmote() then
                stopGlitch()
                return
            end

            local targetSpeed = 80 + stack * 30
            humanoid.WalkSpeed = math.clamp(targetSpeed, 16, 450)

            local vel = root.AssemblyLinearVelocity
            if vel.Magnitude > 0 then
                local boost = 1 + 0.15 + stack * 0.06
                root.AssemblyLinearVelocity = Vector3.new(
                    vel.X * boost,
                    math.min(vel.Y, 50),
                    vel.Z * boost
                )
            end

            -- Ключевой десинк: локальный сдвиг CFrame, сервер не успевает
            if root.Parent then
                local cf = root.CFrame
                root.CFrame = cf + cf.LookVector * 0.08
            end
        else
            if humanoid.WalkSpeed ~= 16 then humanoid.WalkSpeed = 16 end
        end
    end)
end

local function stopDesync()
    if desyncConn then
        desyncConn:Disconnect()
        desyncConn = nil
    end
    clearWeight()
    if humanoid then humanoid.WalkSpeed = 16 end
end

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

local function updateCharacter(char)
    stopDesync()
    stopGlitch()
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
        stopGlitch()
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
