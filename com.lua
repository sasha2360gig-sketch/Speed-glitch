local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character, root, humanoid, animator
local comEnabled = true
local glitchFixEnabled = true

-- Настройки
local GLITCH_SPEED = 33        -- Безопасная скорость под MM2
local ACCEL_RATE = 0.4         -- Плавность набора скорости
local CROSS_FORWARD_OFFSET = 6 -- Насколько студов крест смещается вперёд при десинке
local EMOTE_HALF_POINT = 0.45  -- Половина пути эмоции (0.45 = 45%)

local axisModel, renderConn
local originalFriction = {}
local standardAnimIds = {}
local isDesynced = false

-- Интерфейс
local gui = Instance.new("ScreenGui")
gui.Name = "MM2_V3_EmoteDesync"
gui.ResetOnSpawn = false
gui.Parent = gethui and gethui() or game:GetService("CoreGui") or player:WaitForChild("PlayerGui")

local comButton = Instance.new("TextButton")
comButton.Size = UDim2.new(0, 175, 0, 36)
comButton.Position = UDim2.new(0, 10, 0, 10)
comButton.Text = "COM: ON"
comButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
comButton.TextColor3 = Color3.new(1, 1, 1)
comButton.Font = Enum.Font.SourceSansBold
comButton.TextSize = 15
comButton.Draggable = true
comButton.Active = true
comButton.Parent = gui

local glitchButton = Instance.new("TextButton")
glitchButton.Size = UDim2.new(0, 175, 0, 36)
glitchButton.Position = UDim2.new(0, 10, 0, 52)
glitchButton.Text = "EMOTE DESYNC [Z]: ON"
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

-- Кэш стандартных анимаций
local function cacheStandardAnimations(char)
	table.clear(standardAnimIds)
	local animateScript = char:FindFirstChild("Animate")
	if not animateScript then return end

	for _, child in ipairs(animateScript:GetDescendants()) do
		if child:IsA("Animation") and child.AnimationId ~= "" then
			standardAnimIds[child.AnimationId] = true
		end
	end
end

-- Возвращает активный трек купленной эмоции (Moonwalk и др.)
local function getActiveBoughtEmoteTrack()
	if not animator then return nil end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if track.IsPlaying and track.Animation then
			local animId = track.Animation.AnimationId
			local animName = track.Name:lower()

			if animId ~= "" and not standardAnimIds[animId] then
				if not animName:find("tool") and not animName:find("knife") and not animName:find("gun") then
					return track
				end
			end
		end
	end
	return nil
end

-- Проверка, держит ли персонаж предмет (Tool) в руках
local function hasEquippedTool()
	if not character then return false end
	for _, item in ipairs(character:GetChildren()) do
		if item:IsA("Tool") then
			return true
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

			-- Крест смещается вперёд ТОЛЬКО в момент активного десинка
			if isDesynced then
				cf = cf * CFrame.new(0, 0, -CROSS_FORWARD_OFFSET)
			end

			x.CFrame = cf
			y.CFrame = cf
			z.CFrame = cf
		end
	end)
end

local function updateCharacter(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	animator = humanoid:WaitForChild("Animator")
	table.clear(originalFriction)
	isDesynced = false

	task.defer(function()
		cacheStandardAnimations(char)
	end)

	if comEnabled then
		createAxis()
	end

	humanoid.Died:Connect(function()
		isDesynced = false
		cleanupAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

-- Основной цикл: проверка десинка и физика скольжения
local wasSliding = false
RunService.Heartbeat:Connect(function()
	if not (root and root.Parent and humanoid and humanoid.Health > 0) then return end

	local emoteTrack = glitchFixEnabled and getActiveBoughtEmoteTrack() or nil
	local equipped = hasEquippedTool()

	-- Десинк включается только когда на половине эмоции достаётся предмет
	if emoteTrack and equipped then
		local len = emoteTrack.Length
		local progress = (len > 0) and (emoteTrack.TimePosition / len) or 0.5

		if progress >= EMOTE_HALF_POINT then
			isDesynced = true
		end
	elseif not equipped then
		-- Когда предмет убран из рук — десинк отключается, крест возвращается в персонажа
		isDesynced = false
	end

	-- Физика скольжения (работает во время эмоции или активного десинка)
	if (emoteTrack or isDesynced) and humanoid.MoveDirection.Magnitude > 0 then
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
		glitchButton.Text = "EMOTE DESYNC [Z]: ON"
		glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
	else
		glitchButton.Text = "EMOTE DESYNC [Z]: OFF"
		glitchButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		setSlippery(false)
		isDesynced = false
		wasSliding = false
	end
end

comButton.MouseButton1Click:Connect(function()
	comEnabled = not comEnabled
	if comEnabled then
		comButton.Text = "COM: ON"
		comButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
		createAxis()
	else
		comButton.Text = "COM: OFF"
		comButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		cleanupAxis()
	end
end)

glitchButton.MouseButton1Click:Connect(toggleGlitch)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not gameProcessed and input.KeyCode == Enum.KeyCode.Z then
		toggleGlitch()
	end
end)
