local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Настройки
local SETTINGS = {
	BoostPower = 10,
	Sensitivity = 0.05,
	MinSwipe = 0.5,
	AxisLength = 3,
	AxisThickness = 0.3
}

-- Состояние
local comEnabled = false
local boostEnabled = false
local character, root, humanoid
local axisModel = nil
local renderConn = nil
local lastTouchPos = nil

-- Создание интерфейса
local gui = Instance.new("ScreenGui")
gui.Name = "DebugPhysicsPanel"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 160, 0, 110)
mainFrame.Position = UDim2.new(0, 15, 0, 15)
mainFrame.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = mainFrame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 26)
title.BackgroundTransparency = 1
title.Text = "Physics Debug"
title.TextColor3 = Color3.fromRGB(200, 200, 210)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.Parent = mainFrame

local function createToggleButton(text, posY)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -16, 0, 34)
	btn.Position = UDim2.new(0, 8, 0, posY)
	btn.Text = text
	btn.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 13
	btn.Parent = mainFrame

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = btn

	return btn
end

local comButton = createToggleButton("COM: OFF", 30)
local boostButton = createToggleButton("Boost: OFF", 70)

-- Логика визуализатора центра масс (COM)
local function destroyAxis()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
	end
end

local function createAxis()
	destroyAxis()
	axisModel = Instance.new("Model")
	axisModel.Name = "CenterOfMassAxis"
	axisModel.Parent = workspace

	local function makePart(size, color)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Parent = axisModel
		return p
	end

	local len, thick = SETTINGS.AxisLength, SETTINGS.AxisThickness
	local x = makePart(Vector3.new(len, thick, thick), Color3.fromRGB(255, 60, 60))
	local y = makePart(Vector3.new(thick, len, thick), Color3.fromRGB(60, 255, 60))
	local z = makePart(Vector3.new(thick, thick, len), Color3.fromRGB(60, 120, 255))

	renderConn = RunService.RenderStepped:Connect(function()
		if comEnabled and root and root.Parent then
			local pos = root.AssemblyCenterOfMass
			local cf = CFrame.new(pos) * root.CFrame.Rotation
			x.CFrame = cf
			y.CFrame = cf
			z.CFrame = cf
		end
	end)
end

-- Отслеживание персонажа
local function onCharacterAdded(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")

	humanoid.Died:Connect(function()
		comEnabled = false
		comButton.Text = "COM: OFF"
		comButton.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
		destroyAxis()
	end)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

-- Обработчики кнопок
comButton.MouseButton1Click:Connect(function()
	comEnabled = not comEnabled
	if comEnabled then
		comButton.Text = "COM: ON"
		comButton.BackgroundColor3 = Color3.fromRGB(45, 140, 75)
		createAxis()
	else
		comButton.Text = "COM: OFF"
		comButton.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
		destroyAxis()
	end
end)

boostButton.MouseButton1Click:Connect(function()
	boostEnabled = not boostEnabled
	if boostEnabled then
		boostButton.Text = "Boost: ON"
		boostButton.BackgroundColor3 = Color3.fromRGB(45, 110, 180)
	else
		boostButton.Text = "Boost: OFF"
		boostButton.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
		lastTouchPos = nil
	end
end)

-- Логика плавного импульса при свайпе (из вашего второго фрагмента)
UserInputService.TouchMoved:Connect(function(input, gameProcessed)
	if gameProcessed or not boostEnabled or not root or not humanoid then
		return
	end

	if not lastTouchPos then
		lastTouchPos = input.Position
		return
	end

	local deltaX = input.Position.X - lastTouchPos.X
	lastTouchPos = input.Position

	if math.abs(deltaX) < SETTINGS.MinSwipe then
		return
	end

	if humanoid.MoveDirection.Magnitude < 0.1 then
		return
	end

	local rightVec = camera.CFrame.RightVector
	local flatDir = Vector3.new(rightVec.X, 0, rightVec.Z).Unit
	local impulse = -flatDir * deltaX * SETTINGS.Sensitivity * SETTINGS.BoostPower

	root.AssemblyLinearVelocity = root.AssemblyLinearVelocity + impulse
end)

UserInputService.TouchEnded:Connect(function()
	lastTouchPos = nil
end)
