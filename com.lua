--============================================================
-- ComAxis — refactor + инерция от макроса + DESYNC GLITCH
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

    -- Десинк (скольжение на эмоциях)
    DESYNC_ENABLED = true,
    DESYNC_SPEED   = 55,

    -- Спид-глитч (Moonwalk)
    GLITCH_ENABLED   = true,
    GLITCH_SPEED     = 120,
    GLITCH_WALKSPEED = 60,
    GLITCH_TOOL_NAME = "gg",
    REQUIRE_TOOL     = false,

    -- Десинк для глитча
    GLITCH_DESYNC_ENABLED = true,
    GLITCH_DESYNC_OFFSET  = Vector3.new(0, 0, -8),
    GLITCH_DESYNC_SMOOTH  = 5,

    -- Инерция (набор от макроса)
    INERTIA_ENABLED     = true,
    INERTIA_PER_BOOST   = 6,
    INERTIA_MAX         = 250,
    INERTIA_DECAY_DELAY = 0.15,
    INERTIA_DECAY_RATE  = 140,
    BOOST_KEYS          = {},

    -- Распознавание эмоций
    EMOTE_NAMES = { Moonwalk = true, Shuffle = true, Floss = true },
    ANY_ACTION  = true,

    -- Поведение
    PASSIVE_EMOTES = true,

    -- GUI
    GUI_POSITION   = UDim2.fromOffset(10, 10),
    DRAG_THRESHOLD = 5,
    TOGGLE_KEY     = nil,
}

--==================== СОСТОЯНИЕ ====================
local char, root, humanoid, animator
local diedConn, animConn, removingConn
local enabled = false
local dragging = false
local moved = false
local dragStart, panelStart

local Emote = {}
local Axis = { model = nil, parts = {} }

-- Для десинка глитча
local phantom = nil
local desyncOffset = Vector3.new(0, 0, 0)
local desyncTarget = Vector3.new(0, 0, 0)
local desyncActive = false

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
panel.Position = CONFIG.GUI_POSITION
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
        if desyncActive then
            table.insert(parts, "DESYNC")
        end
    elseif Emote.active then
        table.insert(parts, "desync")
    end
    if Emote.active and Emote.speed then
        table.insert(parts, ("%d"):format(math.floor(Emote.speed)))
    end
    if CONFIG.REQUIRE_TOOL then
        table.insert(parts, Emote.hasTool() and ("tool: " .. CONFIG.GLITCH_TOOL_NAME) or "no tool")
    end
    status.Text = table.concat(parts, " | ")
end

-- Обновление индикатора инерции
local function updateInertiaBar()
    if Emote.active and CONFIG.INERTIA_ENABLED and Emote.speed > Emote.baseSpeed then
        local progress = (Emote.speed - Emote.baseSpeed) / (CONFIG.INERTIA_MAX - Emote.baseSpeed)
        inertiaBar.Size = UDim2.new(progress * 0.9, 0, 0, 4)
        inertiaBar.BackgroundColor3 = Color3.fromHSV(0.33 * (1 - progress), 1, 1)
    else
        inertiaBar.Size = UDim2.new(0, 0, 0, 4)
    end
end

--==================== ПЕРЕТАСКИВАНИЕ ====================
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
            if delta.Magnitude > CONFIG.DRAG_THRESHOLD then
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
function Axis.destroy()
    if Axis.model then
        Axis.model:Destroy()
    end
    Axis.model = nil
    Axis.parts = {}
end

function Axis.create()
    Axis.destroy()

    local model = Instance.new("Model")
    model.Name = "ComAxis"
    Axis.model = model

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
        p.Parent = model
        table.insert(Axis.parts, p)
    end

    makePart(Vector3.new(CONFIG.AXIS_LEN, CONFIG.AXIS_THICK, CONFIG.AXIS_THICK), Color3.fromRGB(255, 0, 0))
    makePart(Vector3.new(CONFIG.AXIS_THICK, CONFIG.AXIS_LEN, CONFIG.AXIS_THICK), Color3.fromRGB(0, 255, 0))
    makePart(Vector3.new(CONFIG.AXIS_THICK, CONFIG.AXIS_THICK, CONFIG.AXIS_LEN), Color3.fromRGB(0, 0, 255))

    model.Parent = workspace
end

function Axis.update()
    if not root or not root.Parent then return end
    local cf = CFrame.new(root.AssemblyCenterOfMass) * root.CFrame.Rotation
    for _, part in ipairs(Axis.parts) do
        part.CFrame = cf
    end
end

--==================== ДЕСИНК ДЛЯ ГЛИТЧА ====================
local function createPhantom()
    if not char or not root then return end
    
    -- Клонируем персонажа
    phantom = char:Clone()
    phantom.Name = "ComAxis_Phantom"
    phantom.Parent = workspace
    
    -- Убираем физику у фантома
    for _, child in ipairs(phantom:GetDescendants()) do
        if child:IsA("BasePart") then
            child.Anchored = true
            child.CanCollide = false
            child.CanQuery = false
            child.CanTouch = false
            child.CastShadow = false
        end
        if child:IsA("Humanoid") then
            child:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
            child:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
            child:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        end
        if child:IsA("Tool") then
            child:Destroy() -- Убираем инструменты у фантома
        end
    end
    
    -- Синхронизируем позицию
    local phantomRoot = phantom:FindFirstChild("HumanoidRootPart")
    if phantomRoot then
        phantomRoot.CFrame = root.CFrame
    end
    
    desyncActive = true
    desyncTarget = CONFIG.GLITCH_DESYNC_OFFSET
end

local function destroyPhantom()
    if phantom then
        phantom:Destroy()
        phantom = nil
    end
    desyncActive = false
    desyncTarget = Vector3.new(0, 0, 0)
end

--==================== ЭМОЦИИ / ДЕСИНК / ГЛИТЧ ====================
Emote.active = false
Emote.glitch = false
Emote.track = nil
Emote.dir = Vector3.new(0, 0, -1)
Emote.savedWalkSpeed = nil
Emote.velocity = nil
Emote.stoppedConn = nil
Emote.baseSpeed = 0
Emote.speed = 0
Emote.lastBoost = 0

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

local function isMoonwalk(track)
    if not track or not track.Animation then return false end
    return string.find(string.lower(track.Animation.Name or ""), "moonwalk", 1, true) ~= nil
end

local function isEmote(track)
    if not track or not track.Animation then return false end
    if CONFIG.EMOTE_NAMES[track.Animation.Name] then return true end
    if isMoonwalk(track) then return true end
    if CONFIG.ANY_ACTION and track.Priority == Enum.AnimationPriority.Action then return true end
    return false
end

function Emote.boost()
    if not Emote.active then return end
    if not CONFIG.INERTIA_ENABLED then return end
    Emote.speed = math.min(Emote.speed + CONFIG.INERTIA_PER_BOOST, CONFIG.INERTIA_MAX)
    Emote.lastBoost = os.clock()
end

function Emote.stop()
    if not Emote.active then return end

    Emote.active = false
    Emote.glitch = false
    Emote.track = nil
    Emote.speed = 0
    Emote.baseSpeed = 0

    if Emote.stoppedConn then
        Emote.stoppedConn:Disconnect()
        Emote.stoppedConn = nil
    end

    if Emote.velocity then
        Emote.velocity:Destroy()
        Emote.velocity = nil
    end

    -- Убираем десинк
    destroyPhantom()
    desyncOffset = Vector3.new(0, 0, 0)

    if humanoid and humanoid.Parent then
        humanoid.PlatformStand = false
        humanoid.WalkSpeed = Emote.savedWalkSpeed or 16
    end
    Emote.savedWalkSpeed = nil

    if root and root.Parent then
        root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
    end

    refreshStatus()
    updateInertiaBar()
end

function Emote.start(track, wantGlitch)
    if Emote.active or not root or not root.Parent or not humanoid then return end
    if humanoid.Health <= 0 then return end

    local glitch = wantGlitch and CONFIG.GLITCH_ENABLED

    if glitch and CONFIG.REQUIRE_TOOL and not Emote.hasTool() then
        print(("[ComAxis] глитч заблокирован: нет предмета '%s'"):format(CONFIG.GLITCH_TOOL_NAME))
        glitch = false
    end

    Emote.active = true
    Emote.glitch = glitch
    Emote.track = track
    Emote.baseSpeed = glitch and CONFIG.GLITCH_SPEED or CONFIG.DESYNC_SPEED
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

    Emote.savedWalkSpeed = humanoid.WalkSpeed
    if glitch then
        humanoid.WalkSpeed = CONFIG.GLITCH_WALKSPEED
    end

    humanoid.PlatformStand = true

    Emote.velocity = Instance.new("BodyVelocity")
    Emote.velocity.MaxForce = Vector3.new(math.huge, 0, math.huge)
    Emote.velocity.Velocity = Emote.dir * Emote.speed
    Emote.velocity.P = 10000
    Emote.velocity.Parent = root

    -- Создаём десинк если это глитч
    if glitch and CONFIG.GLITCH_DESYNC_ENABLED then
        createPhantom()
    end

    Emote.stoppedConn = track.Stopped:Connect(function()
        if Emote.track == track then
            Emote.stop()
        end
    end)

    refreshStatus()
    updateInertiaBar()
end

--==================== ПРИВЯЗКА К ПЕРСОНАЖУ ====================
local function unbindCharacter()
    if diedConn then diedConn:Disconnect() diedConn = nil end
    if animConn then animConn:Disconnect() animConn = nil end
    if removingConn then removingConn:Disconnect() removingConn = nil end
end

local function bindCharacter(newChar)
    unbindCharacter()
    Emote.stop()

    char = newChar
    root = newChar:WaitForChild("HumanoidRootPart")
    humanoid = newChar:WaitForChild("Humanoid")
    animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator")

    diedConn = humanoid.Died:Connect(function()
        Emote.stop()
        enabled = false
        button.Text = "COM OFF"
        Axis.destroy()
        refreshStatus()
    end)

    removingConn = newChar.AncestryChanged:Connect(function()
        if not newChar:IsDescendantOf(workspace) then
            Emote.stop()
        end
    end)

    animConn = animator.AnimationPlayed:Connect(function(track)
        if not CONFIG.DESYNC_ENABLED and not CONFIG.GLITCH_ENABLED then return end
        if not CONFIG.PASSIVE_EMOTES and not enabled then return end

        local moon = isMoonwalk(track)
        local emote = moon or isEmote(track)
        if not emote then return end

        if Emote.active then
            -- макрос ретриггерит ту же эмоцию → копим инерцию
            if Emote.glitch == moon then
                Emote.boost()
            end
            return
        end

        if moon then
            Emote.start(track, true)
        else
            Emote.start(track, false)
        end
    end)
end

LocalPlayer.CharacterAdded:Connect(bindCharacter)
if LocalPlayer.Character then
    task.spawn(bindCharacter, LocalPlayer.Character)
end

--==================== ЦИКЛ ====================
RunService.RenderStepped:Connect(function(dt)
    if enabled then
        Axis.update()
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
        
        -- Обновляем десинк
        if desyncActive and phantom then
            local phantomRoot = phantom:FindFirstChild("HumanoidRootPart")
            if phantomRoot then
                -- Плавно двигаем фантом к цели
                desyncOffset = desyncOffset:Lerp(desyncTarget, CONFIG.GLITCH_DESYNC_SMOOTH * dt)
                phantomRoot.CFrame = root.CFrame + desyncOffset
                
                -- Синхронизируем остальные части фантома
                local charParts = {}
                local phantomParts = {}
                
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") then
                        charParts[part.Name] = part
                    end
                end
                
                for _, part in ipairs(phantom:GetDescendants()) do
                    if part:IsA("BasePart") then
                        local original = charParts[part.Name]
                        if original then
                            part.CFrame = original.CFrame
                        end
                    end
                end
            end
        elseif desyncOffset.Magnitude > 0.1 then
            -- Возвращаемся обратно
            desyncOffset = desyncOffset:Lerp(Vector3.new(0, 0, 0), CONFIG.GLITCH_DESYNC_SMOOTH * dt)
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
        Axis.create()
    else
        enabled = false
        button.Text = "COM OFF"
        Axis.destroy()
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

if #CONFIG.BOOST_KEYS > 0 then
    local boostSet = {}
    for _, key in ipairs(CONFIG.BOOST_KEYS) do
        boostSet[key] = true
    end
    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if boostSet[input.KeyCode] then
            Emote.boost()
        end
    end)
end

--==================== ОЧИСТКА ====================
local function cleanup()
    Emote.stop()
    destroyPhantom()
    Axis.destroy()
    unbindCharacter()
    if gui then
        gui:Destroy()
    end
end

game:BindToClose(cleanup)
GLITCH_DESYNC_ENABLED = true,                    -- Вкл/выкл
GLITCH_DESYNC_OFFSET  = Vector3.new(0, 0, -8),  -- Смещение (X, Y, Z)
GLITCH_DESYNC_SMOOTH  = 5,                       -- Скорость интерполяции (1-10)
