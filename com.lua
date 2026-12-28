local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local enabled = false
local root = nil
local axisModel = nil
local xPart, yPart, zPart = nil, nil, nil

-- Создание GUI
local gui = Instance.new("ScreenGui")
gui.Name = "COMGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.new(0, 120, 0, 40)
button.Position = UDim2.new(0, 10, 0, 10)
button.Text = "COM OFF"
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.TextColor3 = Color3.new(1, 1, 1)
button.BorderSizePixel = 0
button.Draggable = true
button.Active = true
button.Parent = gui

local function destroyAxis()
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
		xPart, yPart, zPart = nil, nil, nil
	end
end

local function createAxis()
	destroyAxis()

	axisModel = Instance.new("Model")
	axisModel.Name = "COMAxis"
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
		return p
	end

	xPart = makePart(Vector3.new(3, 0.25, 0.25), Color3.fromRGB(255, 0, 0))
	yPart = makePart(Vector3.new(0.25, 3, 0.25), Color3.fromRGB(0, 255, 0))
	zPart = makePart(Vector3.new(0.25, 0.25, 3), Color3.fromRGB(0, 0, 255))
end

-- Отслеживание персонажа
local function updateCharacter(char)
	root = char:WaitForChild("HumanoidRootPart")
	local humanoid = char:WaitForChild("Humanoid")

	humanoid.Died:Connect(function()
		enabled = false
		button.Text = "COM OFF"
		destroyAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

-- Единый цикл обновления позиции (без утечек памяти)
RunService.RenderStepped:Connect(function()
	if enabled and root and root.Parent and axisModel then
		local pos = root.AssemblyCenterOfMass
		local cf = CFrame.new(pos) * root.CFrame.Rotation
		xPart.CFrame = cf
		yPart.CFrame = cf
		zPart.CFrame = cf
	end
end)

-- Переключение кнопкой
button.MouseButton1Click:Connect(function()
	enabled = not enabled
	if enabled then
		button.Text = "COM ON"
		createAxis()
	else
		button.Text = "COM OFF"
		destroyAxis()
	end
end)
