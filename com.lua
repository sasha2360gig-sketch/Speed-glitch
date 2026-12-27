local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character, root, humanoid, animator
local comEnabled = false
local glitchFixEnabled = true

-- Оптимальные настройки под античит MM2 (выше 35 возможны откаты сервером)
local GLITCH_SPEED = 33
local ACCEL_RATE = 0.35

local axisModel, renderConn
local originalFriction = {}

-- Список стандартных анимаций, которые НЕ являются эмоциями
local DEFAULT_ANIMS = {
	["walk"] = true, ["run"] = true, ["jump"] = true,
	["fall"] = true, ["idle"] = true, ["climb"] = true, ["swim"] = true
}

-- Создание интерфейса
local gui = Instance.new("ScreenGui")
gui.Name = "MM2_COM_EmoteGlitch"
gui.ResetOnSpawn = false
gui.Parent = gethui and gethui() or game:GetService("CoreGui") or player:WaitForChild("PlayerGui")

-- Кнопка центра масс
local comButton = Instance.new("TextButton")
comButton.Size = UDim2.new(0, 160, 0, 36)
comButton.Position = UDim2.new(0, 10, 0, 10)
comButton.Text = "COM: OFF"
comButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
comButton.TextColor3 = Color3.new(1, 1, 1)
comButton.Font = Enum.Font.SourceSansBold
comButton.TextSize = 15
comButton.Draggable = true
comButton.Active = true
comButton.Parent = gui

-- Кнопка спид глитча для MM2
local glitchButton = Instance.new("TextButton")
glitchButton.Size = UDim2.new(0, 160, 0, 36)
glitchButton.Position = UDim2.new(0, 10, 0, 52)
glitchButton.Text = "MM2 GLITCH [Z]: ON"
glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
glitchButton.TextColor3 = Color3.new(1, 1, 1)
glitchButton.Font = Enum.Font.SourceSansBold
glitchButton.TextSize = 15
glitchButton.Draggable = true
glitchButton.Active = true
glitchButton.Parent = gui

local function cleanupAxis()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
	end
end

-- Определение активной эмоции (включая кастомные эмоции из инвентаря MM2)
local function isPlayingEmote()
	if not animator then return false end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if track.IsPlaying then
			local name = track.Name:lower()
			-- Исключаем базовые движения и анимации держания ножа/пистолета
			if not DEFAULT_ANIMS[name] and not name:find("tool") and not name:find("hold") then
				if track.Priority == Enum.AnimationPriority.Action or track.Priority == Enum.AnimationPriority.Movement then
					return true
				end
			end
		end
	end
	return false
end

local function setSlippery(state)
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			if state then
				if not originalFriction[part] then
					originalFriction[part] = part.CustomPhysicalProperties
				end
				part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 100)
			else
				part.CustomPhysicalProperties = originalFriction[part]
			end
		end
	end
	if not state then
		table.clear(originalFriction)
	end
end

local function updateCharacter(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	animator = humanoid:WaitForChild("Animator")
	table.clear(originalFriction)

	humanoid.Died:Connect(function()
		comEnabled = false
		comButton.Text = "COM: OFF"
		cleanupAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

local function createAxis()
	cleanupAxis()
	axisModel = Instance.new("Model")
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

	renderConn = RunService.RenderStepped:Connect(function()
		if comEnabled and root and root.Parent then
			local pos = root.AssemblyCenterOfMass
			local rot = root.CFrame - root.Position
			local cf = CFrame.new(pos) * rot
			x.CFrame = cf
			y.CFrame = cf
			z.CFrame = cf
		end
	end)
end

-- Цикл физического скольжения под MM2
local wasSliding = false
RunService.Heartbeat:Connect(function()
	if not (root and root.Parent and humanoid and humanoid.Health > 0) then return end

	if glitchFixEnabled and isPlayingEmote() and humanoid.MoveDirection.Magnitude > 0 then
		if not wasSliding then
			setSlippery(true)
			wasSliding = true
		end

		local currentVel = root.AssemblyLinearVelocity
		local targetDir = humanoid.MoveDirection.Unit
		local targetHorizontal = targetDir * GLITCH_SPEED

		local newX = currentVel.X + (targetHorizontal.X - currentVel.X) * ACCEL_RATE
		local newZ = currentVel.Z + (targetHorizontal.Z - currentVel.Z) * ACCEL_RATE

		root.AssemblyLinearVelocity = Vector3.new(newX, currentVel.Y, newZ)
	else
		if wasSliding then
			setSlippery(false)
			wasSliding = false
		end
	end
end)

local function toggleGlitch()
	glitchFixEnabled = not glitchFixEnabled
	if glitchFixEnabled then
		glitchButton.Text = "MM2 GLITCH [Z]: ON"
		glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
	else
		glitchButton.Text = "MM2 GLITCH [Z]: OFF"
		glitchButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		setSlippery(false)
		wasSliding = false
	end
end

comButton.MouseButton1Click:Connect(function()
	comEnabled = not comEnabled
	if comEnabled then
		comButton.Text = "COM: ON"
		createAxis()
	else
		comButton.Text = "COM: OFF"
		cleanupAxis()
	end
end)

glitchButton.MouseButton1Click:Connect(toggleGlitch)

-- Быстрое переключение на клавишу Z
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not gameProcessed and input.KeyCode == Enum.KeyCode.Z then
		toggleGlitch()
	end
end)
