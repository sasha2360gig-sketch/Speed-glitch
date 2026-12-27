local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local character, root, humanoid

-- Состояния функций
local comEnabled = false
local glitchEnabled = false
local macroEnabled = false

local axisModel
local comConnection
local physicsConnection

-- ==========================================
-- НАСТРОЙКИ СКОРОСТИ И ОГРАНИЧЕНИЙ
-- ==========================================
local MAX_SPEED = 45
local ACCELERATION = 80
local GLITCH_SLIDE_SPEED = 32 -- Скорость скольжения во время эмоции

-- ==========================================
-- 1. СОЗДАНИЕ ПЕРЕТАСКИВАЕМОГО ИНТЕРФЕЙСА (GUI)
-- ==========================================
local gui = Instance.new("ScreenGui")
gui.Name = "PhysicsAndMacroGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 150, 0, 145)
mainFrame.Position = UDim2.new(0, 20, 0, 20)
mainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
mainFrame.BorderSizePixel = 0
mainFrame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = mainFrame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 25)
title.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
title.Text = "≡ PANEL (Drag)"
title.TextColor3 = Color3.fromRGB(200, 200, 200)
title.TextSize = 12
title.Font = Enum.Font.GothamBold
title.Parent = mainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 8)
titleCorner.Parent = title

local dragging, dragInput, dragStart, startPos
title.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

title.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input == dragInput and dragging then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end)

local function createButton(text, yPos)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.9, 0, 0, 32)
	btn.Position = UDim2.new(0.05, 0, 0, yPos)
	btn.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
	btn.Text = text
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.TextSize = 13
	btn.Font = Enum.Font.GothamSemibold
	btn.Parent = mainFrame
	
	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = btn
	return btn
end

local comBtn = createButton("COM: OFF", 32)
local glitchBtn = createButton("EMOTE GLITCH: OFF", 70)
local macroBtn = createButton("MACRO BOOST: OFF", 108)

-- ==========================================
-- 2. ЛОГИКА ЦЕНТРА МАСС (COM)
-- ==========================================
local function clearAxis()
	if comConnection then
		comConnection:Disconnect()
		comConnection = nil
	end
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
	end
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
		p.CanQuery = false
		p.Parent = axisModel
		return p
	end

	local x = makePart(Vector3.new(3, 0.2, 0.2), Color3.fromRGB(255, 0, 0))
	local y = makePart(Vector3.new(0.2, 3, 0.2), Color3.fromRGB(0, 255, 0))
	local z = makePart(Vector3.new(0.2, 0.2, 3), Color3.fromRGB(0, 0, 255))

	comConnection = RunService.RenderStepped:Connect(function()
		if comEnabled and root and root.Parent then
			local cf = CFrame.new(root.AssemblyCenterOfMass) * root.CFrame.Rotation
			x.CFrame = cf
			y.CFrame = cf
			z.CFrame = cf
		end
	end)
end

-- ==========================================
-- 3. УПРАВЛЕНИЕ ТРЕНИЕМ ДЛЯ СКОЛЬЖЕНИЯ
-- ==========================================
local function setSlippery(state)
	if not character then return end
	local props = state and PhysicalProperties.new(0.7, 0, 0, 100, 1) or nil
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CustomPhysicalProperties = props
		end
	end
end

-- ==========================================
-- 4. ЛОГИКА ФИЗИКИ, ПОВОРОТА И СКОЛЬЖЕНИЯ
-- ==========================================
local function setupPhysicsLoop()
	if physicsConnection then
		physicsConnection:Disconnect()
	end

	physicsConnection = RunService.Heartbeat:Connect(function(dt)
		if not character or not root or not humanoid or humanoid.Health <= 0 then return end

		local moveDir = humanoid.MoveDirection
		local currentVel = root.AssemblyLinearVelocity

		if glitchEnabled then
			humanoid.AutoRotate = false
			
			-- Поворачиваем персонажа по горизонтальному направлению камеры
			if camera then
				local camLook = camera.CFrame.LookVector
				local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
				if flatLook.Magnitude > 0.001 then
					root.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
				end
			end

			-- Принудительно толкаем персонажа в сторону нажатых клавиш, не сбивая эмоцию
			if moveDir.Magnitude > 0 then
				local targetVel = moveDir * GLITCH_SLIDE_SPEED
				root.AssemblyLinearVelocity = Vector3.new(targetVel.X, currentVel.Y, targetVel.Z)
			end
		else
			humanoid.AutoRotate = true
		end

		-- Плавный разгон при макросе
		if macroEnabled then
			local flatVel = Vector3.new(currentVel.X, 0, currentVel.Z)
			if moveDir.Magnitude > 0 then
				local newFlatVel = flatVel + (moveDir * ACCELERATION * dt)
				if newFlatVel.Magnitude > MAX_SPEED then
					newFlatVel = newFlatVel.Unit * MAX_SPEED
				end
				root.AssemblyLinearVelocity = Vector3.new(newFlatVel.X, currentVel.Y, newFlatVel.Z)
			end
		end

		-- Глобальный ограничитель скорости
		if macroEnabled or glitchEnabled then
			local vel = root.AssemblyLinearVelocity
			local horizontalVel = Vector3.new(vel.X, 0, vel.Z)
			if horizontalVel.Magnitude > MAX_SPEED then
				local clamped = horizontalVel.Unit * MAX_SPEED
				root.AssemblyLinearVelocity = Vector3.new(clamped.X, vel.Y, clamped.Z)
			end
		end
	end)
end

-- ==========================================
-- 5. ОТСЛЕЖИВАНИЕ ПЕРСОНАЖА И КНОПОК
-- ==========================================
local function updateCharacter(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	
	setupPhysicsLoop()

	humanoid.Died:Connect(function()
		comEnabled = false
		glitchEnabled = false
		macroEnabled = false
		
		comBtn.Text = "COM: OFF"
		comBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
		glitchBtn.Text = "EMOTE GLITCH: OFF"
		glitchBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
		macroBtn.Text = "MACRO BOOST: OFF"
		macroBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
		
		clearAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

comBtn.MouseButton1Click:Connect(function()
	comEnabled = not comEnabled
	comBtn.Text = comEnabled and "COM: ON" or "COM: OFF"
	comBtn.BackgroundColor3 = comEnabled and Color3.fromRGB(40, 140, 60) or Color3.fromRGB(45, 45, 45)
	if comEnabled then createAxis() else clearAxis() end
end)

glitchBtn.MouseButton1Click:Connect(function()
	glitchEnabled = not glitchEnabled
	glitchBtn.Text = glitchEnabled and "EMOTE GLITCH: ON" or "EMOTE GLITCH: OFF"
	glitchBtn.BackgroundColor3 = glitchEnabled and Color3.fromRGB(40, 140, 60) or Color3.fromRGB(45, 45, 45)
	setSlippery(glitchEnabled)
end)

macroBtn.MouseButton1Click:Connect(function()
	macroEnabled = not macroEnabled
	macroBtn.Text = macroEnabled and "MACRO BOOST: ON" or "MACRO BOOST: OFF"
	macroBtn.BackgroundColor3 = macroEnabled and Color3.fromRGB(40, 140, 60) or Color3.fromRGB(45, 45, 45)
end)
