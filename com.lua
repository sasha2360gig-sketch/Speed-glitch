--============================================================
-- SPEED GLITCH V2 (МАКРОС + ДЕСИНК)
--============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

-- НАСТРОЙКИ
local CONFIG = {
    BASE_SPEED = 120,
    WALKSPEED = 60,
    BOOST_PER_ANIM = 10,
    MAX_SPEED = 500,
    DECAY_DELAY = 0.2,
    DECAY_RATE = 50,
    TOGGLE_KEY = Enum.KeyCode.F,
    ANIM_LOOP = true,  -- Макрос повторяет анимацию
}

-- СОСТОЯНИЕ
local char, root, humanoid, animator
local enabled = false
local active = false
local speed = 0
local lastBoost = 0
local velocity = nil
local currentTrack = nil

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "SpeedGlitchV2"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(150, 30)
button.Position = UDim2.fromOffset(10, 10)
button.Text = "GLITCH OFF"
button.TextSize = 14
button.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
button.Parent = gui

local status = Instance.new("TextLabel")
status.Size = UDim2.fromOffset(150, 20)
status.Position = UDim2.fromOffset(10, 40)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(255, 255, 255)
status.Text = "speed: 0"
status.Parent = gui

-- ПРОВЕРКА ЧТО ПРЕДМЕТ ДОСТАТ
local function hasToolEquipped()
    if not char then return false end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then return true end
    end
    return false
end

-- НАЙТИ MOONWALK АНИМАЦИЮ
local function findMoonwalkAnimation()
    if not char then return nil end
    
    -- Ищем в Animate
    local animate = char:FindFirstChild("Animate")
    if animate then
        for _, child in ipairs(animate:GetDescendants()) do
            if child:IsA("Animation") and string.find(string.lower(child.Name), "moonwalk") then
                return child
            end
        end
    end
    
    -- Ищем в других местах
    for _, child in ipairs(char:GetDescendants()) do
        if child:IsA("Animation") and string.find(string.lower(child.Name), "moonwalk") then
            return child
        end
    end
    
    return nil
end

-- МАКРОС: АВТОМАТИЧЕСКИ ИГРАТЬ MOONWALK
local function playMoonwalk()
    if not animator then return end
    
    local anim = findMoonwalkAnimation()
    if not anim then
        print("[SpeedGlitch] Moonwalk анимация не найдена!")
        return
    end
    
    -- Останавливаем прошлую
    if currentTrack then
        currentTrack:Stop()
    end
    
    -- Играем заново
    currentTrack = animator:LoadAnimation(anim)
    currentTrack.Looped = CONFIG.ANIM_LOOP
    currentTrack:Play()
    
    -- Добавляем скорость (макрос)
    if active then
        speed = math.min(speed + CONFIG.BOOST_PER_ANIM, CONFIG.MAX_SPEED)
        lastBoost = os.clock()
        status.Text = "speed: " .. tostring(math.floor(speed))
    end
end

-- СТОП
local function stopGlitch()
    if not active then return end
    active = false
    speed = 0
    
    if currentTrack then
        currentTrack:Stop()
        currentTrack = nil
    end
    
    if velocity then
        velocity:Destroy()
        velocity = nil
    end
    
    if humanoid then
        humanoid.PlatformStand = false
        humanoid.WalkSpeed = 16
    end
    
    status.Text = "speed: 0"
end

-- СТАРТ
local function startGlitch()
    if active or not root or not humanoid then return end
    if humanoid.Health <= 0 then return end
    
    -- Проверяем что предмет достат (десинк)
    if not hasToolEquipped() then
        print("[SpeedGlitch] Сначала достань предмет!")
        return
    end
    
    active = true
    speed = CONFIG.BASE_SPEED
    lastBoost = os.clock()
    
    humanoid.WalkSpeed = CONFIG.WALKSPEED
    humanoid.PlatformStand = true
    
    velocity = Instance.new("BodyVelocity")
    velocity.MaxForce = Vector3.new(9e9, 0, 9e9)
    velocity.P = 10000
    velocity.Velocity = root.CFrame.LookVector * speed
    velocity.Parent = root
    
    -- Запускаем макрос
    playMoonwalk()
    
    status.Text = "speed: " .. tostring(math.floor(speed))
end

-- ПРИВЯЗКА К ПЕРСОНАЖУ
local function bindCharacter(newChar)
    char = newChar
    root = newChar:WaitForChild("HumanoidRootPart")
    humanoid = newChar:WaitForChild("Humanoid")
    animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator")
    
    humanoid.Died:Connect(function()
        stopGlitch()
        enabled = false
        button.Text = "GLITCH OFF"
    end)
end

LocalPlayer.CharacterAdded:Connect(bindCharacter)
if LocalPlayer.Character then
    coroutine.wrap(bindCharacter)(LocalPlayer.Character)
end

-- ЦИКЛ ОБНОВЛЕНИЯ
RunService.RenderStepped:Connect(function(dt)
    if active and root and root.Parent then
        -- Обновляем скорость
        if velocity then
            velocity.Velocity = root.CFrame.LookVector * speed
        end
        
        -- Замедление
        if speed > CONFIG.BASE_SPEED and os.clock() - lastBoost > CONFIG.DECAY_DELAY then
            speed = math.max(CONFIG.BASE_SPEED, speed - CONFIG.DECAY_RATE * dt)
            status.Text = "speed: " .. tostring(math.floor(speed))
        end
    end
end)

-- ПЕРЕКЛЮЧАТЕЛЬ
local function toggle()
    enabled = not enabled
    if enabled then
        button.Text = "GLITCH ON"
        button.BackgroundColor3 = Color3.fromRGB(0, 150, 0)
        startGlitch()
    else
        button.Text = "GLITCH OFF"
        button.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
        stopGlitch()
    end
end

button.MouseButton1Click:Connect(toggle)

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == CONFIG.TOGGLE_KEY then
        toggle()
    end
end)
