local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local rootPart
local enabled = false
local axisModel
local xAxis, yAxis, zAxis

-- === Настройки ===
local LENGTH = 3    -- длина лучей
local THICK = 0.2   -- толщина

-- === GUI ===
local gui = Instance.new("ScreenGui")
gui.Name = "COM_Axes_GUI"
gui.ResetOnSpawn = false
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

-- === Видимость (у Model нет Enabled, прячем через Parent) ===
local function setVisible(v)
    if axisModel then
        axisModel.Parent = v and workspace or nil
    end
end

-- === Персонаж ===
local function updateCharacter(char)
    rootPart = char:WaitForChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.Died:Connect(function()
            enabled = false
            button.Text = "COM OFF"
            setVisible(false)
        end)
    end
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
    updateCharacter(player.Character)
end

-- === Создание осей (один раз) ===
local function createAxes()
    if axisModel then return end

    axisModel = Instance.new("Model")
    axisModel.Name = "COM_Axes"

    local function makePart(name, size, color)
        local p = Instance.new("Part")
        p.Name = name
        p.Size = size
        p.Color = color
        p.Material = Enum.Material.Neon
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false   -- чтобы не мешать raycast'ам игры
        p.CanTouch = false
        p.CastShadow = false
        p.Parent = axisModel
        return p
    end

    -- Цвета и направления как на видео:
    -- зелёный — вправо, красный — вниз, синий — вперёд
    xAxis = makePart("X_Axis", Vector3.new(LENGTH, THICK, THICK), Color3.fromRGB(0, 255, 0))
    yAxis = makePart("Y_Axis", Vector3.new(THICK, LENGTH, THICK), Color3.fromRGB(255, 0, 0))
    zAxis = makePart("Z_Axis", Vector3.new(THICK, THICK, LENGTH), Color3.fromRGB(0, 0, 255))
end

-- === Обновление каждый кадр ===
RunService.RenderStepped:Connect(function()
    if not enabled or not rootPart or not rootPart.Parent or not axisModel then return end

    -- Центр масс + поворот персонажа
    local base = CFrame.new(rootPart.AssemblyCenterOfMass) * rootPart.CFrame.Rotation
    local h = LENGTH / 2  -- луч начинается ровно в центре масс

    xAxis.CFrame = base * CFrame.new(h, 0, 0)   -- вправо
    yAxis.CFrame = base * CFrame.new(0, -h, 0)  -- вниз
    zAxis.CFrame = base * CFrame.new(0, 0, -h)  -- вперёд
end)

-- === Кнопка ===
button.MouseButton1Click:Connect(function()
    enabled = not enabled
    button.Text = enabled and "COM ON" or "COM OFF"
    if enabled then
        createAxes()
    end
    setVisible(enabled)
end)
