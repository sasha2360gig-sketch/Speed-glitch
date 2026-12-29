--[[ 
    Объединённый скрипт:
    • Переключает спид‑глитч (масса + ускорение)
    • Включает/выключает визуализацию центра масс (оси X‑Y‑Z)
    • Работает в клиенте (LocalScript) и использует GUI‑кнопку.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

-- Переменные
local character, root, humanoid
local enabled = false               -- включён ли глитч/визуализация
local axisModel                     -- модель осей
local massOffset = 500              -- увеличение массы (можно менять)
local speedForce = Vector3.new(0,0,50) -- сила ускорения (можно менять)

-- ==================== GUI ====================
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.new(0, 120, 0, 40)
button.Position = UDim2.new(0, 10, 0, 10)
button.Text = "Глитч OFF"
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.TextColor3 = Color3.new(1, 1, 1)
button.Parent = gui
-- ==================== END GUI ====================

-- ---------- Инициализация персонажа ----------
local function initCharacter(char)
    character = char
    root = char:WaitForChild("HumanoidRootPart")
    humanoid = char:WaitForChild("Humanoid")

    humanoid.Died:Connect(function()
        enabled = false
        button.Text = "Глитч OFF"
        -- вернуть обычные физические свойства
        if root then
            root.CustomPhysicalProperties = PhysicalProperties.new()
        end
        -- удалить оси, если они есть
        if axisModel then
            axisModel:Destroy()
            axisModel = nil
        end
    end)
end

player.CharacterAdded:Connect(initCharacter)
if player.Character then initCharacter(player.Character) end

-- ---------- Создание модели осей (COM) ----------
local function createAxis()
    axisModel = Instance.new("Model")
    axisModel.Name = "COM_Axes"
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

    -- Обновление позиции каждый кадр
    RunService.RenderStepped:Connect(function()
        if enabled and root then
            local pos = root.AssemblyCenterOfMass
            local rot = root.CFrame - root.Position
            local cf = CFrame.new(pos) * rot
            x.CFrame = cf
            y.CFrame = cf
            z.CFrame = cf
        end
    end)
end

-- ---------- Основной цикл ускорения ----------
RunService.RenderStepped:Connect(function()
    if enabled and root then
        -- Направление взгляда персонажа
        local direction = root.CFrame.LookVector
        -- Добавляем ускорение
        root.AssemblyLinearVelocity = root.AssemblyLinearVelocity + direction * speedForce.Z * RunService.RenderStepped:Wait()
    end
end)

-- ---------- Обработчик кнопки ----------
button.MouseButton1Click:Connect(function()
    enabled = not enabled
    if enabled then
        button.Text = "Глитч ON"

        -- 1) Увеличиваем массу
        if root then
            root.CustomPhysicalProperties = PhysicalProperties.new(
                massOffset,   -- Density (масса)
                0.5,          -- Friction
                0.5,          -- Elasticity
                0.5,          -- FrictionWeight
                1             -- ElasticityWeight
            )
        end

        -- 2) Создаём оси, если их ещё нет
        if not axisModel then
            createAxis()
        end
    else
        button.Text = "Глитч OFF"

        -- Возврат к обычным физическим свойствам
        if root then
            root.CustomPhysicalProperties = PhysicalProperties.new()
        end

        -- Удаляем оси
        if axisModel then
            axisModel:Destroy()
            axisModel = nil
        end
    end
end)

gui.ResetOnSpawn = false
