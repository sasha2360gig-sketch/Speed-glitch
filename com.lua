local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character, root, humanoid, animator
local comEnabled = true
local glitchFixEnabled = true

-- Настройки физики и реакции на макрос
local BASE_GLITCH_SPEED = 24   -- Базовая скорость при десинке без макроса
local MAX_MACRO_SPEED = 36     -- Максимальная скорость при активном спаме макросом (лимит под MM2)
local MACRO_GAIN = 2.8         -- Насколько сильно каждый тик макроса разгоняет игрока
local MACRO_DECAY = 0.92       -- Плавность затухания разгона, если отпустить макрос
local CROSS_FORWARD_OFFSET = 6 -- Смещение креста вперёд при десинке
local EMOTE_HALF_POINT = 0.45  -- Половина пути эмоции

local axisModel, renderConn
local originalFriction = {}
local standardAnimIds = {}
local isDesynced = false
local currentBoost = 0
local lastLookVector = Vector3.new(0, 0, -1)

-- Интерфейс
local gui = Instance.new("ScreenGui")
gui.Name = "MM2_V3_MacroPhysics"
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
glitchButton.Text = "MACRO BOOST [Z]: ON"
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

local function hasEquippedTool()
	if not character then return false end
	for _, item in ipairs(character:GetChildren()) do
		if item:IsA("Tool") then
			return true
		end
	end
	return false
end

local function setUnnaturalPhysics(state)
	if not character or not humanoid then return end
	-- Отключаем стандартный плавный поворот персонажа, чтобы движение выглядело как жёсткий физический глайд
	humanoid.AutoRotate = not state

	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			if state then
				if not originalFriction[part] then
					originalFriction[part] = part.CustomPhysicalProperties
				end
				-- Нулевое трение и высокая упругость для скольжения по поверхности
				part.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0, 0.2, 100, 100)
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

			-- Крест смещается вперёд только при активном десинке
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
	currentBoost = 0
	lastLookVector = root.CFrame.LookVector

	task.defer(function()
		cacheStandardAnimations(char)
	end)

	if comEnabled then
		createAxis()
	end

	humanoid.Died:Connect(function()
		isDesynced = false
		currentBoost = 0
		cleanupAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

-- Отслеживание тиков вашего макроса (резкие изменения угла поворота или спам ввода)
local macroInputPulse = 0
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Z then
		glitchFixEnabled = not glitchFixEnabled
		if glitchFixEnabled then
			glitchButton.Text = "MACRO BOOST [Z]: ON"
			glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
		else
			glitchButton.Text = "MACRO BOOST [Z]: OFF"
			glitchButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
			setUnnaturalPhysics(false)
			isDesynced = false
			currentBoost = 0
		end
		return
	end

	-- Реакция на быстрые нажатия клавиш макроса (A/D, Shift, Ctrl, стрелки)
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.D
		or input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift
		or input.KeyCode == Enum.KeyCode.LeftControl then
		macroInputPulse = math.min(macroInputPulse + 1, 5)
	end
end)

-- Основной цикл: детект макроса + неестественное скольжение
local wasSliding = false
RunService.Heartbeat:Connect(function()
	if not (root and root.Parent and humanoid and humanoid.Health > 0) then return end

	local emoteTrack = glitchFixEnabled and getActiveBoughtEmoteTrack() or nil
	local equipped = hasEquippedTool()

	-- 1. Активация десинка на половине эмоции при доставании предмета
	if emoteTrack and equipped then
		local len = emoteTrack.Length
		local progress = (len > 0) and (emoteTrack.TimePosition / len) or 0.5
		if progress >= EMOTE_HALF_POINT then
			isDesynced = true
		end
	elseif not equipped then
		isDesynced = false
	end

	-- 2. Измеряем резкость поворота корпуса (работа макроса на флики / шифт-лок)
	local currentLook = root.CFrame.LookVector
	local dot = math.clamp(lastLookVector:Dot(currentLook), -1, 1)
	local angleDelta = math.acos(dot) -- радианы за кадр
	lastLookVector = currentLook

	-- Если есть резкий поворот (> 0.12 рад/кадр) или быстрые нажатия от макроса
	if angleDelta > 0.12 or macroInputPulse > 0 then
		currentBoost = math.min(currentBoost + MACRO_GAIN, MAX_MACRO_SPEED - BASE_GLITCH_SPEED)
		macroInputPulse = math.max(macroInputPulse - 0.5, 0)
	else
		currentBoost = currentBoost * MACRO_DECAY
		if currentBoost < 0.1 then currentBoost = 0 end
	end

	-- 3. Применяем физику только когда активна эмоция или десинк
	if glitchFixEnabled and (emoteTrack or isDesynced) then
		if not wasSliding then
			setUnnaturalPhysics(true)
			wasSliding = true
		end

		-- Скорость растёт пропорционально работе вашего макроса
		local targetSpeed = BASE_GLITCH_SPEED + currentBoost
		local moveDir = humanoid.MoveDirection

		if moveDir.Magnitude > 0 then
			-- Толкаем по направлению движения с жёсткой фиксацией инерции (без анимации шага)
			local currentVel = root.AssemblyLinearVelocity
			local flatDir = Vector3.new(moveDir.X, 0, moveDir.Z).Unit
			root.AssemblyLinearVelocity = Vector3.new(
				flatDir.X * targetSpeed,
				currentVel.Y,
				flatDir.Z * targetSpeed
			)
		elseif currentBoost > 1 then
			-- Если макрос спамит даже без зажатого W, толкаем по вектору взгляда (как при флике)
			local currentVel = root.AssemblyLinearVelocity
			local flatLook = Vector3.new(currentLook.X, 0, currentLook.Z).Unit
			root.AssemblyLinearVelocity = Vector3.new(
				flatLook.X * targetSpeed,
				currentVel.Y,
				flatLook.Z * targetSpeed
			)
		end
	else
		if wasSliding then
			setUnnaturalPhysics(false)
			wasSliding = false
		end
		currentBoost = 0
	end
end)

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

glitchButton.MouseButton1Click:Connect(function()
	glitchFixEnabled = not glitchFixEnabled
	if glitchFixEnabled then
		glitchButton.Text = "MACRO BOOST [Z]: ON"
		glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
	else
		glitchButton.Text = "MACRO BOOST [Z]: OFF"
		glitchButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		setUnnaturalPhysics(false)
		isDesynced = false
		currentBoost = 0
		wasSliding = false
	end
end)
