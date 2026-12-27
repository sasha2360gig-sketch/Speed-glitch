--============================================================
-- ComAxis + Moonwalk Speed Glitch (с десинком через предмет)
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
    GLITCH_SPEED       = 120,           -- Скорость глитча
    GLITCH_WALKSPEED   = 60,            -- WalkSpeed во время глитча
    GLITCH_TOOL_NAME   = "gg",          -- Название предмета для десинка
    REQUIRE_TOOL       = true,          -- Нужен ли предмет для активации
    
    -- Тайминг десинка (когда достать предмет)
    DESYNC_AT_PROGRESS = 0.5,           -- 50% анимации (середина)
    
    -- Десинк
    DESYNC_OFFSET      = Vector3.new(0, 0, -8),  -- Смещение при десинке
    DESYNC_SMOOTH      = 5,             -- Плавность десинка
    
    -- Инерция
    INERTIA_ENABLED     = true,
    INERTIA_PER_BOOST   = 6,
    INERTIA_MAX         = 250,
    INERTIA_DECAY_DELAY = 0.15,
    INERTIA_DECAY_RATE  = 140,

    -- GUI
    TOGGLE_KEY = Enum.KeyCode.F,        -- Клавиша вкл/выкл
}

--==================== СОСТОЯНИЕ ====================
local char, root, humanoid, animator
local enabled = false
local axisModel
local axisParts = {}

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
    toolEquipped = false,
}

--==================== GUI ====================
local gui = Instance.new("ScreenGui")
gui.Name = "ComAxisGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 10
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(150, 70)
panel.Position = UDim2.fromOffset(10, 10)
panel.BackgroundTransparency = 1
panel.Parent = gui

local button = Instance.new("TextButton")
button.Name = "Toggle"
button.Size = UDim2.new(1, 0, 0, 42)
button.Text = "COM OFF"
button.TextSize = 16
button.Font = Enum.Font.Code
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
status.Font = Enum.Font.Code
status.Text = "axis: OFF"
status.Parent = panel

-- Индикатор инерции
local inertiaBar = Instance.new("Frame")
inertiaBar.Name = "InertiaBar"
inertiaBar.Size = UDim2.new(0, 0, 0, 4)
inertiaBar.Position = UDim2.new(0.5, -75, 1, -8)
inertiaBar.AnchorPoint = Vector2.new(0.5, 1)
inertiaBar.BackgroundColor3 = Color3.fromRGB(0, 255, 100)
inertiaBar.BackgroundTransparency = 0.5
inertiaBar.BorderSizePixel = 0
inertiaBar.Parent = panel

local function refreshStatus()
    local parts = { enabled and "axis: ON" or "axis: OFF" }
    if Emote.glitch then
        table.insert(parts, "GLITCH")
        if Emote.desyncActive then
            table.insert(parts, "DESYNC")
        end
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
            if delta.Magnitude > 5 then
                moved = true
            end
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

--==================== ОСИ ====================
local function destroyAxis()
    if axisModel then
        axisModel:Destroy()
    end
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
    if not root or not root.Parent then return end
    local cf = CFrame.new(root.AssemblyCenterOfMass) * root.CFrame.Rotation
    for _, part in ipairs(axisParts) do
        part.CFrame = cf
    end
end

--==================== ПРОВЕРКА ПРЕДМЕТА ====================
function Emote.hasTool()
    local needle = string.lower(CONFIG.GLITCH_TOOL_NAME)
    local containers = { char, LocalPlayer:FindFirstChild("Backpack") }
    for _, container in ipairs(containers) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") and string.find(string.lower(tool.Name), needle, 1, true) then
                    return true
                end
            end
        end
    end
    return false
end

--==================== ДЕСИНК ====================
local function triggerDesync()
    if not root or not root.Parent then return end
    
    -- Достаём предмет (если ещё не достали)
    if CONFIG.REQUIRE_TOOL and not Emote.hasTool() then
        local backpack = LocalPlayer:FindFirstChild("Backpack")
        if backpack then
            for _, tool in ipairs(backpack:GetChildren()) do
                if tool:IsA("Tool") and string.find(string.lower(tool.Name), string.lower(CONFIG.GLITCH_TOOL_NAME), 1, true) then
                    tool.Parent = char
                    break
                end
            end
        end
    end
    
    -- Активируем десинк
    Emote.desyncActive = true
    Emote.desyncTarget = CONFIG.DESYNC_OFFSET
    
    -- Дополнительный импульс для глитча
    if root then
        local look = root.CFrame.LookVector
        root.AssemblyLinearVelocity = Vector3.new(look.X * 50, 0, look.Z * 50)
    end
    
    refreshStatus()
end

--==================== ЭМОЦИИ / ГЛИТЧ ====================
local function isMoonwalk(track)
    if not track or not track.Animation then return false end
    return string.find(string.lower(track.Animation.Name or ""), "moonwalk", 1, true) ~= nil
end

function Emote.stop()
    if not Emote.active then return end

    Emote.active = false
    Emote.glitch = false
    Emote.speed = 0
    Emote.baseSpeed = 0
    Emote.desyncActive = false
    Emote.desyncOffset = Vector3.new(0,0,0)
    Emote.desyncTarget = Vector3.new(0,0,0)

    if Emote.velocity then
        Emote.velocity:Destroy()
        Emote.velocity = nil
    end

    if humanoid and humanoid.Parent then
        humanoid.PlatformStand = false
        humanoid.WalkSpeed = 16
    end

    if root and root.Parent then
        root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
    end

    refreshStatus()
    updateInertiaBar()
end

function Emote.start(track)
    if Emote.active or not root or not root.Parent or not humanoid then return end
    if humanoid.Health <= 0 then return end

    local glitch = CONFIG.GLITCH_ENABLED

    if glitch and CONFIG.REQUIRE_TOOL and not Emote.hasTool() then
        print("[ComAxis] глитч заблокирован: нет предмета")
        glitch = false
    end

    Emote.active = true
    Emote.glitch = glitch
    Emote.track = track
    Emote.baseSpeed = glitch and CONFIG.GLITCH_SPEED or 55
    Emote.speed = Emote.baseSpeed
    Emote.lastBoost = os.clock()

    local v = root.AssemblyLinearVelocity
    local dir = Vector3.new(v.X, 0, v.Z)
    if dir.Magnitude < 1 then
        local look = root.CFrame.LookVector
        dir = Vector3.new(look.X, 0, look.Z)
    end
    if dir.Magnitude < 0.001 then
        dir = Vector3.new(0, 0, -1)
    end
    Emote.dir = dir.Unit

    if glitch then
        humanoid.WalkSpeed = CONFIG.GLITCH_WALKSPEED
    end

    humanoid.PlatformStand = true

    Emote.velocity = Instance.new("BodyVelocity")
    Emote.velocity.MaxForce = Vector3.new(math.huge, 0, math.huge)
    Emote.velocity.Velocity = Emote.dir * Emote.speed
    Emote.velocity.P = 10000
    Emote.velocity.Parent = root

    -- Следим за прогрессом анимации для десинка
    if glitch and track then
        task.spawn(function()
            while Emote.active and Emote.track == track do
                if track.IsPlaying then
                    local progress = track.TimePosition / track.Length
                    if progress >= CONFIG.DESYNC_AT_PROGRESS and not Emote.desyncActive then
                        triggerDesync()
                    end
                end
                task.wait(0.01)
            end
        end)
    end

    track.Stopped:Connect(function()
        if Emote.track == track then
            Emote.stop()
        end
    end)

    refreshStatus()
    updateInertiaBar()
end

--==================== ПРИВЯЗКА К ПЕРСОНАЖУ ====================
local function unbindCharacter()
    if char then
        char:FindFirstChild("Humanoid"):Died:Disconnect()
    end
end

local function bindCharacter(newChar)
    unbindCharacter()
    Emote.stop()

    char = newChar
    root = newChar:WaitForChild("HumanoidRootPart")
    humanoid = newChar:WaitForChild("Humanoid")
    animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator")

    humanoid.Died:Connect(function()
        Emote.stop()
        enabled = false
        button.Text = "COM OFF"
        destroyAxis()
        refreshStatus()
    end)

    newChar.AncestryChanged:Connect(function()
        if not newChar:IsDescendantOf(workspace) then
            Emote.stop()
        end
    end)

    animator.AnimationPlayed:Connect(function(track)
        if not CONFIG.GLITCH_ENABLED then return end
        if not enabled then return end

        local moon = isMoonwalk(track)
        if not moon then return end

        if Emote.active then
            -- Макрос ретриггерит → копим инерцию
            if Emote.glitch then
                Emote.speed = math.min(Emote.speed + CONFIG.INERTIA_PER_BOOST, CONFIG.INERTIA_MAX)
                Emote.lastBoost = os.clock()
            end
            return
        end

        Emote.start(track)
    end)
end

LocalPlayer.CharacterAdded:Connect(bindCharacter)
if LocalPlayer.Character then
    task.spawn(bindCharacter, LocalPlayer.Character)
end

--==================== ЦИКЛ ====================
RunService.RenderStepped:Connect(function(dt)
    if enabled then
        updateAxis()
    end

    if Emote.active and Emote.velocity and root and root.Parent then
        local md = humanoid and humanoid.MoveDirection
        if md and md.Magnitude > 0.05 then
            Emote.dir = Vector3.new(md.X, 0, md.Z).Unit
        end

        if Emote.speed > Emote.baseSpeed
            and os.clock() - Emote.lastBoost > CONFIG.INERTIA_DECAY_DELAY then
            Emote.speed = math.max(Emote.baseSpeed, Emote.speed - CONFIG.INERTIA_DECAY_RATE * dt)
        end

        Emote.velocity.Velocity = Emote.dir * Emote.speed
        root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
        
        -- Десинк
        if Emote.desyncActive then
            Emote.desyncOffset = Emote.desyncOffset:Lerp(Emote.desyncTarget, CONFIG.DESYNC_SMOOTH * dt)
            -- Визуально смещаем персонажа (только рендер)
            root.CFrame = root.CFrame + Emote.desyncOffset
        elseif Emote.desyncOffset.Magnitude > 0.1 then
            Emote.desyncOffset = Emote.desyncOffset:Lerp(Vector3.new(0,0,0), CONFIG.DESYNC_SMOOTH * dt)
            root.CFrame = root.CFrame + Emote.desyncOffset
        end
        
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
    end
    refreshStatus()
end

button.MouseButton1Click:Connect(function()
    if moved then
        moved = false
        return
    end
    toggle()
end)

if CONFIG.TOGGLE_KEY then
    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == CONFIG.TOGGLE_KEY then
            toggle()
        end
    end)
end

--==================== ОЧИСТКА ====================
local function cleanup()
    Emote.stop()
    destroyAxis()
    if gui then
        gui:Destroy()
    end
end

game:BindToClose(cleanup)
