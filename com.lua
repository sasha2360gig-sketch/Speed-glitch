local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")

-- Переменные состояния
local character
local rootPart
local enabled = false
local axisModel -- Модель для осей

-- === GUI ===
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Name = "AxisGUI"
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.new(0, 120, 0, 40)
button.Position = UDim2.new(0, 10, 0, 10)
button.Text = "COM OFF"
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.TextColor3 = Color3.new(1, 1, 1)
button.Font = Enum.Font.GothamBold
button.TextSize = 16
button.Parent = gui

-- === Функции ===

-- Обновление переменных персонажа
local function updateCharacter(char)
    character = char
    if char then
        rootPart = char:WaitForChild("HumanoidRootPart")
        
        -- Если персонаж умер, выключаем оси
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.Died:Connect(function()
                enabled = false
                button.Text = "COM OFF"
                if axisModel then
                    axisModel.Enabled = false
                end
            end)
        end
    else
        rootPart = nil
    end
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
    updateCharacter(player.Character)
end

-- Создание модели осей (выполняется один раз)
local function createAxisModel()
    if axisModel then return end -- Уже создана
    
    axisModel = Instance.new("Model")
    axisModel.Name = "COM_Axes"
    axisModel.Parent = workspace
    
    local function makeAxis(size, color, name)
        local p = Instance.new("Part")
        p.Name = name
        p.Size = size
        p.Color = color
        p.Material = Enum.Material.Neon
        p.Anchored = true
        p.CanCollide = false
        p.CastShadow = false
        p.Parent = axisModel
        return p
    end

    -- Создаем три оси. Они будут позиционироваться относительно центра в RenderStepped
    -- X (Красный) - горизонтально
    makeAxis(Vector3.new(3, 0.2, 0.2), Color3.fromRGB(255, 0, 0), "X_Axis")
    -- Y (Зеленый) - вертикально  
    makeAxis(Vector3.new(0.2, 3, 0.2), Color3.fromRGB(0, 255, 0), "Y_Axis")
    -- Z (Синий) - глубина
    makeAxis(Vector3.new(0.2, 0.2, 3), Color3.fromRGB(0, 0, 255), "Z_Axis")
end

-- Основной цикл обновления
RunService.RenderStepped:Connect(function()
    if enabled and rootPart and axisModel then
        -- Получаем позицию центра масс и чистое вращение
        local pos = rootPart.AssemblyCenterOfMass
        local rot = rootPart.CFrame.Rotation 
        
        -- Базовый CFrame в центре персонажа с его поворотом
        local baseCFrame = CFrame.new(pos) * rot
        
        -- Применяем к каждой оси с небольшим смещением от центра, чтобы они образовали крест
        -- Смещение нужно, чтобы оси не перекрывали друг друга в центре
        local offset = 0.5 
        
        local xAxis = axisModel:FindFirstChild("X_Axis")
        local yAxis = axisModel:FindFirstChild("Y_Axis") 
        local zAxis = axisModel:FindFirstChild("Z_Axis")
        
        if xAxis and yAxis and zAxis then
            -- X ось: смещаем влево/вправо по локальной X
            xAxis.CFrame = baseCFrame * CFrame.new(offset, 0, 0)
            
            -- Y ось: смещаем вверх/вниз по локальной Y  
            yAxis.CFrame = baseCFrame * CFrame.new(0, offset, 0)
            
            -- Z ось: смещаем вперед/назад по локальной Z
            zAxis.CFrame = baseCFrame * CFrame.new(0, 0, offset)
        end
    end
end)

-- Обработчик кнопки
button.MouseButton1Click:Connect(function()
    enabled = not enabled
    
    if enabled then
        button.Text = "ON"
        createAxisModel() -- Создаем модель если её нет
        if axisModel then
            axisModel.Enabled = true
        end
    else
        button.Text = "COM OFF"
        if axisModel then
            axisModel.Enabled = false
        end
    end
end)
