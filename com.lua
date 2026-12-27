--============================================================
-- ComAxis + Moonwalk Speed Glitch (FULL COMBINED)
-- Оси + Глитч назад + Десинк + Инерция + Огонь + GUI
--============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

--==================== НАСТРОЙКИ ====================
local CONFIG = {
    -- Оси
    AXIS_LEN   = 3,
    AXIS_THICK = 0.15,

    -- Moonwalk глитч
    GLITCH_ENABLED     = true,
    MOONWALK_SPEED     = 120,   -- Начальная скорость
    MAX_SPEED          = 700,   -- Максимум (как в видео 500-600+)
    ACCELERATION       = 150,   -- Скорость набора
    GLITCH_WALKSPEED   = 60,
    REQUIRE_TOOL       = true,  -- Нужен ЛЮБОЙ предмет
    
    -- Тайминг десинка
    DESYNC_AT_PROGRESS = 0.5,
    
    -- Десинк
    DESYNC_OFFSET      = Vector3.new(0, 0, -8),
    DESYNC_SMOOTH      = 5,
    
    -- Инерция
    INERTIA_ENABLED     = true,
    INERTIA_PER_BOOST   = 50,
    INERTIA_MAX         = 700,
    INERTIA_DECAY_DELAY = 0.15,
    INERTIA_DECAY_RATE  = 140,

    -- Огненный след
    FIRE_TRAIL_ENABLED  = true,
    FIRE_COLOR          = Color3.fromRGB(255, 120, 0),
    FIRE_SIZE           = 1.8,
    FIRE_RATE           = 80,

    -- Управление
    TOGGLE_KEY = Enum.KeyCode.F,
}

--==================== СОСТОЯНИЕ ====================
local char, root, humanoid, animator
local enabled = false
local axisModel
local axisParts = {}
local fireTrail = nil

local diedConn, ancestryConn, animPlayedConn

local Emote = {
    active = false,
    glitch = false,
    track = nil,
    velocity = nil,
    speed = 0,
    baseSpeed = 0,
    lastBoost = 0,
    desyncActive = false,
    desyncOffset = Vector3.new(0,0,0),
    desyncTarget = Vector3.new(0,0,0),
    dir = Vector3.new(0,0,-1),
}

--==================== GUI ====================
local gui = Instance.new("ScreenGui")
gui.Name = "ComAxisGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(180, 110)
panel.Position = UDim2.fromOffset(10, 10)
panel.BackgroundTransparency = 1
panel.Parent = gui

local button = Instance.new("TextButton")
button.Name = "Toggle"
button.Size = UDim2.new(1, 0, 0, 42)
button.Text = "COM OFF"
button.TextSize = 16
button.Font = Enum.Font.SourceSansBold
button.TextColor3 = Color3.new(1, 1, 1)
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.AutoButtonColor = false
button.Parent = panel

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = button

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, 0, 0, 20)
status.Position = UDim2.fromOffset(0, 46)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.TextScaled = true
status.Font = Enum.Font.SourceSans
status.Text = "axis: OFF"
status.Parent = panel

-- Счетчик скорости как в видео
local speedLabel = Instance.new("TextLabel")
speedLabel.Name = "SpeedLabel"
speedLabel.Size = UDim2.new(1, 0, 0, 24)
speedLabel.Position = UDim2.fromOffset(0, 68)
speedLabel.BackgroundTransparency = 1
speedLabel.Text = "Velocidad: 0"
speedLabel.TextSize = 20
speedLabel.Font = Enum.Font.SourceSansBold
speedLabel.TextColor3 = Color3.new(1, 1, 1)
speedLabel.TextStrokeTransparency = 0.5
speedLabel.Parent = panel

local inertiaBar = Instance.new("Frame")
inertiaBar.Name = "InertiaBar"
inertiaBar.Size = UDim2.new(0, 0, 0, 4)
inertiaBar.Position = UDim2.new(0.5, -90, 1, -8)
inertiaBar.AnchorPoint = Vector2.new(0.5, 1)
inertiaBar.BackgroundColor3 = Color3.fromRGB(0, 255, 100)
inertiaBar.BackgroundTransparency = 0.5
inertiaBar.BorderSizePixel = 0
inertiaBar.Parent = panel

local function refreshStatus()
    local parts = { enabled and "axis: ON" or "axis: OFF" }
    if Emote.glitch then
        table.insert(parts, "GLITCH")
        if Emote.desyncActive then table.insert(parts, "DESYNC") end
    elseif Emote.active then
        table.insert(parts, "desync")
    end
    if Emote.active and Emote.speed then
        table.insert(parts, ("%d"):format(math.floor(Emote.speed)))
    end
    status.Text = table.concat(parts, " | ")
end

local function updateInertiaBar()
    if Emote.active and CONFIG.INERTIA_ENABLED and Emote.speed > Emote.baseSpeed then
        local progress = (Emote.speed - Emote.baseSpeed) / (CONFIG.INERTIA_MAX - Emote.baseSpeed)
        progress = math.clamp(progress, 0, 1)
        inertiaBar.Size = UDim2.new(progress * 0.9, 0, 0, 4)
        inertiaBar.BackgroundColor3 = Color3.fromHSV(0.33 * (1 - progress), 1, 1)
    else
        inertiaBar.Size = UDim2.new(0, 0, 0, 4)
    end
end

--==================== ПЕРЕТАСКИВАНИЕ GUI ====================
local dragging = false
local moved = false
local dragStart, panelStart

local function clampPanel()
    if not workspace.CurrentCamera then return end
    local vp = workspace.CurrentCamera.ViewportSize
    local x = math.clamp(panel.AbsolutePosition.X, 0, vp.X - panel.AbsoluteSize.X)
    local y = math.clamp(panel.AbsolutePosition.Y, 0, vp.Y - panel.AbsoluteSize.Y)
    panel.Position = UDim2.fromOffset(x, y)
end

local function makeDraggable(obj)
    obj.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        dragging = true
        moved = false
        dragStart = input.Position
        panelStart = panel.Position

        local moveConn, endConn
        moveConn = UserInputService.InputChanged:Connect(function(m)
            if m.UserInputType ~= Enum.UserInputType.MouseMovement
                and m.UserInputType ~= Enum.UserInputType.Touch then
                return
            end
            local delta = m.Position - dragStart
            if delta.Magnitude > 5 then moved = true end
            panel.Position = UDim2.new(
                panelStart.X.Scale, panelStart.X.Offset + delta.X,
                panelStart.Y.Scale, panelStart.Y.Offset + delta.Y
            )
        end)
        endConn = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                if moveConn then moveConn:Disconnect() end
                if endConn then endConn:Disconnect() end
                clampPanel()
            end
        end)
    end)
end

makeDraggable(button)
makeDraggable(status)
makeDraggable(panel)

--==================== ОГНЕННЫЙ СЛЕД ====================
local function createFireTrail()
    if not root or fireTrail then return end
    fireTrail = Instance.new("ParticleEmitter")
    fireTrail.Color = ColorSequence.new(CONFIG.FIRE_COLOR)
    fireTrail.Size = NumberSequence.new(CONFIG.FIRE_SIZE)
    fireTrail.Lifetime = NumberRange.new(0.4, 0.9)
    fireTrail.Rate = CONFIG.FIRE_RATE
    fireTrail.Speed = NumberRange.new(8, 20)
    fireTrail.SpreadAngle = Vector2.new(40, 40)
    fireTrail.RotSpeed = NumberRange.new(-180, 180)
    fireTrail.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    fireTrail.Parent = root
end

local function destroyFireTrail()
    if fireTrail then
        fireTrail:Destroy()
        fireTrail = nil
    end
end

--==================== ОСИ ====================
local function destroyAxis()
    if axisModel then axisModel:Destroy() end
    axisModel = nil
    axisParts = {}
end

local function createAxis()
    destroyAxis()
    axisModel = Instance.new("Model")
    axisModel.Name = "ComAxis"
    axisModel.Parent = workspace

    local function makePart(size, color)
        local p = Instance.new("Part")
        p.Size = size
        p.Color = color
        p.Material = Enum.Material.Neon
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.CanTouch = false
        p.CastShadow = false
        p.Parent = axisModel
        table.insert(axisParts, p)
    end

    makePart(Vector3.new(CONFIG.AXIS_LEN, CONFIG.AXIS_THICK, CONFIG.AXIS_THICK), Color3.fromRGB(255, 0, 0))
    makePart(Vector3.new(CONFIG.AXIS_THICK, CONFIG.AXIS_LEN, CONFIG.AXIS_THICK), Color3.fromRGB(0, 255, 0))
    makePart(Vector3.new(CONFIG.AXIS_THICK, CONFIG.AXIS_THICK, CONFIG.AXIS_LEN), Color3.fromRGB(0, 0, 255))
end

local function updateAxis()
    if not root or not root.Parent or #axisParts == 0 then return end
    local cf = CFrame.new(root.AssemblyCenterOfMass) * root.CFrame.Rotation
    for _, part in ipairs(axisParts) do
        part.CFrame = cf
    end
end

--==================== ПРЕДМЕТЫ ====================
local function hasAnyTool()
    if not char then return false end
    local containers = { char, LocalPlayer:FindFirstChild("Backpack") }
    for _, container in ipairs(containers) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") then return true end
            end
        end
    end
    return false
end

local function equipAnyTool()
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        for _, tool in ipairs(backpack:GetChildren()) do
            if tool:IsA("Tool") then
                tool.Parent = char
                return true
            end
        end
    end
    return false
end

--==================== ДЕСИНК ====================
local function triggerDesync()
    if not root or not root.Parent then return end
    equipAnyTool()
    Emote.desyncActive = true
    Emote.desyncTarget = CONFIG.DESYNC_OFFSET
    refreshStatus()
end

--==================== ГЛИТЧ ====================
local function shouldGlitch(track)
    if not track then return false end
    -- Работает на ЛЮБОЙ анимации. Для строгого moonwalk раскомментируй:
    -- return string.find(string.lower(track.Animation.Name or ""), "moonwalk", 1, true) ~= nil
    return true
end

local function stopGlitch()
    if not Emote.active then return end

    Emote.active = false
    Emote.glitch = false
    Emote.speed = 0
    Emote.baseSpeed = 0
    Emote.desyncActive = false
    Emote.desyncOffset = Vector3.new(0,0,0)
    Emote.desyncTarget = Vector3.new(0,0,0)

    if Emote.velocity then
        pcall(function() Emote.velocity:Destroy() end)
        Emote.velocity = nil
    end

    destroyFireTrail()

    if humanoid and humanoid.Parent then
        humanoid.PlatformStand = false
        humanoid.WalkSpeed = 16
        humanoid.JumpPower = 50
    end

    if root and root.Parent then
        root.Velocity = Vector3.new(0, root.Velocity.Y, 0)
    end

    speedLabel.Text = "Velocidad: 0"
    refreshStatus()
    updateInertiaBar()
end

local function startGlitch(track)
    if Emote.active or not root or not root.Parent or not humanoid then return end
    if humanoid.Health <= 0 then return end

    local glitch = CONFIG.GLITCH_ENABLED
    if glitch and CONFIG.REQUIRE_TOOL and not hasAnyTool() then
        print("[ComAxis] глитч заблокирован: нет предмета")
        glitch = false
    end

    Emote.active = true
    Emote.glitch = glitch
    Emote.track = track
    Emote.baseSpeed = glitch and CONFIG.MOONWALK_SPEED or 55
    Emote.speed = Emote.baseSpeed
    Emote.lastBoost = os.clock()

    -- НАПРАВЛЕНИЕ: moonwalk = ДВИЖЕНИЕ НАЗАД (против направления ввода)
    local look = root.CFrame.LookVector
    Emote.dir = Vector3.new(-look.X, 0, -look.Z).Unit

    if glitch then
        humanoid.WalkSpeed = CONFIG.GLITCH_WALKSPEED
        humanoid.JumpPower = 0
    end

    humanoid.PlatformStand = true

    if Emote.velocity then Emote.velocity:Destroy() end
    Emote.velocity = Instance.new("BodyVelocity")
    Emote.velocity.MaxForce = Vector3.new(40000, 0, 40000)
    Emote.velocity.Velocity = Emote.dir * Emote.speed
    Emote.velocity.P = 10000
    Emote.velocity.Parent = root

    -- Огненный след
    if CONFIG.FIRE_TRAIL_ENABLED then
        createFireTrail()
    end

    -- Десинк по таймеру
    if glitch and track then
        task.spawn(function()
            while Emote.active and Emote.track == track do
                if track.IsPlaying then
                    local progress = track.TimePosition / track.Length
                    if progress >= CONFIG.DESYNC_AT_PROGRESS and not Emote.desyncActive then
                        triggerDesync()
                    end
                end
                task.wait(0.05)
            end
        end)
    end

    local stopConn
    stopConn = track.Stopped:Connect(function()
        if Emote.track == track then
            stopGlitch()
            if stopConn then stopConn:Disconnect() end
        end
    end)

    refreshStatus()
    updateInertiaBar()
end

--==================== ПРИВЯЗКА К ПЕРСОНАЖУ ====================
local function unbindCharacter()
    if diedConn then diedConn:Disconnect(); diedConn = nil end
    if ancestryConn then ancestryConn:Disconnect(); ancestryConn = nil end
    if animPlayedConn then animPlayedConn:Disconnect(); animPlayedConn = nil end
    char = nil; root = nil; humanoid = nil; animator = nil
end

local function bindCharacter(newChar)
    unbindCharacter()
    stopGlitch()
    char = newChar

    root = newChar:WaitForChild("HumanoidRootPart", 5)
    humanoid = newChar:WaitForChild("Humanoid", 5)
    if not root or not humanoid then
        warn("[ComAxis] Не удалось найти HumanoidRootPart/Humanoid")
        return
    end

    animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 5)

    diedConn = humanoid.Died:Connect(function()
        stopGlitch(); enabled = false
        button.Text = "COM OFF"; destroyAxis(); refreshStatus()
    end)

    ancestryConn = newChar.AncestryChanged:Connect(function()
        if not newChar:IsDescendantOf(workspace) then stopGlitch() end
    end)

    if animator then
        animPlayedConn = animator.AnimationPlayed:Connect(function(track)
            if not CONFIG.GLITCH_ENABLED then return end
            if not enabled then return end
            if not shouldGlitch(track) then return end

            if Emote.active then
                if Emote.glitch and CONFIG.INERTIA_ENABLED then
                    Emote.speed = math.min(Emote.speed + CONFIG.INERTIA_PER_BOOST, CONFIG.INERTIA_MAX)
                    Emote.lastBoost = os.clock()
                end
                return
            end
            startGlitch(track)
        end)
    end
end

LocalPlayer.CharacterAdded:Connect(bindCharacter)
if LocalPlayer.Character then
    task.defer(bindCharacter, LocalPlayer.Character)
end

--==================== ЦИКЛ ====================
RunService.RenderStepped:Connect(function(dt)
    if enabled then updateAxis() end

    if Emote.active and root and root.Parent and humanoid then
        -- Направление от ввода игрока (инвертируем = moonwalk назад)
        local md = humanoid.MoveDirection
        if md and md.Magnitude > 0.05 then
            Emote.dir = Vector3.new(-md.X, 0, -md.Z).Unit
        end

        -- Плавный набор скорости до MAX_SPEED
        if Emote.speed < CONFIG.MAX_SPEED then
            Emote.speed = math.min(Emote.speed + CONFIG.ACCELERATION * dt, CONFIG.MAX_SPEED)
        end

        -- Инерция: затухание после последнего буста
        if Emote.speed > Emote.baseSpeed
            and os.clock() - Emote.lastBoost > CONFIG.INERTIA_DECAY_DELAY then
            Emote.speed = math.max(Emote.baseSpeed, Emote.speed - CONFIG.INERTIA_DECAY_RATE * dt)
        end

        -- Применяем скорость
        if Emote.velocity and Emote.velocity.Parent then
            Emote.velocity.Velocity = Emote.dir * Emote.speed
        else
            root.Velocity = Vector3.new(
                Emote.dir.X * Emote.speed,
                root.Velocity.Y,
                Emote.dir.Z * Emote.speed
            )
        end

        -- Поворот спиной вперёд (как в moonwalk)
        local lookAt = root.Position - Emote.dir
        root.CFrame = CFrame.lookAt(root.Position, lookAt) + Emote.desyncOffset

        -- Десинк плавный
        if Emote.desyncActive then
            Emote.desyncOffset = Emote.desyncOffset:Lerp(Emote.desyncTarget, CONFIG.DESYNC_SMOOTH * dt)
        elseif Emote.desyncOffset.Magnitude > 0.1 then
            Emote.desyncOffset = Emote.desyncOffset:Lerp(Vector3.new(0,0,0), CONFIG.DESYNC_SMOOTH * dt)
        end

        -- Обновляем счетчик как в видео
        speedLabel.Text = ("Velocidad: %d"):format(math.floor(Emote.speed))

        updateInertiaBar()
    end
end)

--==================== ПЕРЕКЛЮЧАТЕЛЬ ====================
local function toggle()
    if not enabled then
        if not root or not root.Parent then
            warn("[ComAxis] персонаж ещё не загружен")
            return
        end
        enabled = true
        button.Text = "COM ON"
        createAxis()
    else
        enabled = false
        button.Text = "COM OFF"
        destroyAxis()
        stopGlitch()
    end
    refreshStatus()
end

button.MouseButton1Click:Connect(function()
    if moved then moved = false; return end
    toggle()
end)

if CONFIG.TOGGLE_KEY then
    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == CONFIG.TOGGLE_KEY then toggle() end
    end)
end

--==================== ОЧИСТКА ====================
local function cleanup()
    stopGlitch(); destroyAxis(); unbindCharacter()
    if gui then gui:Destroy() end
end
game:BindToClose(cleanup)

print("[ComAxis+Moonwalk] Нажми F для включения. Запусти любую анимацию — полетишь назад!")
