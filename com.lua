local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character, root, humanoid, animator
local rootJoint, defaultRootC0
local comEnabled = true
local glitchFixEnabled = true

-- Настройки скорости и разблокировки от макроса
local BASE_GLITCH_SPEED = 24     -- Стартовая скорость при входе в глитч
local NORMAL_ACCEL = 0.85        -- Набор оборотов без макроса до предела 76
local NORMAL_CAP = 76            -- Стандартный предел скорости без макроса

local UNLOCKED_MAX_SPEED = 150   -- Разблокированный предел скорости при работе вашего макроса
local MACRO_ACCEL = 2.4          -- Ускорение сверх 76 за каждый тик вашего макроса
local MACRO_DECAY = 0.95         -- Плавный возврат к 76, когда макрос выключен

local CROSS_FORWARD_OFFSET = 6   -- Смещение креста вперёд при десинке
local EMOTE_HALF_POINT = 0.45    -- Половина пути эмоции

local axisModel, renderConn
local originalFriction = {}
local standardAnimIds = {}
local isDesynced = false
local currentSpeed = BASE_GLITCH_SPEED
local lastCamLook = Vector3.new(0, 0, -1)

-- Интерфейс
local gui = Instance.new("ScreenGui")
gui.Name = "MM2_V3_SpeedUnlocker"
gui.ResetOnSpawn = false
gui.Parent = gethui and gethui() or game:GetService("CoreGui") or player:WaitForChild("PlayerGui")

local comButton = Instance.new("TextButton")
comButton.Size = UDim2.new(0, 210, 0, 36)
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
glitchButton.Size = UDim2.new(0, 210, 0, 36)
glitchButton.Position = UDim2.new(0, 10, 0, 52)
glitchButton.Text = "SG [Z]: ON | SPD: 24"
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

local function findRootJoint(char)
	local lowerTorso = char:FindFirstChild("LowerTorso")
	if lowerTorso and lowerTorso:FindFirstChild("Root") then
		return lowerTorso.Root
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:FindFirstChild("RootJoint") then
		return hrp.RootJoint
	end
	return nil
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

local function freezeWalkAnimations(freeze)
	if not animator then return end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		local name = track.Name:lower()
		if name:find("walk") or name:find("run") then
			if freeze then
				track:AdjustSpeed(0)
			else
				track:AdjustSpeed(1)
			end
		end
	end
end

local function setUnnaturalPhysics(state)
	if not character or not humanoid then return end
	humanoid.AutoRotate = true
	freezeWalkAnimations(state)

	if not state and rootJoint and defaultRootC0 then
		rootJoint.C0 = defaultRootC0
	end

	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			if state then
				if not originalFriction[part] then
					originalFriction[part] = part.CustomPhysicalProperties
				end
				part.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0, 0.3, 100, 100)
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
	currentSpeed = BASE_GLITCH_SPEED

	task.wait(0.2)
	rootJoint = findRootJoint(char)
	if rootJoint then
		defaultRootC0 = rootJoint.C0
	end
	cacheStandardAnimations(char)

	local cam = workspace.CurrentCamera
	if cam then
		lastCamLook = cam.CFrame.LookVector
	end

	if comEnabled then
		createAxis()
	end

	humanoid.Died:Connect(function()
		isDesynced = false
		currentSpeed = BASE_GLITCH_SPEED
		cleanupAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

-- Отслеживание тиков вашего внешнего макроса (без добавления самого макроса)
local macroInputPulse = 0

local function toggleGlitch()
	glitchFixEnabled = not glitchFixEnabled
	if glitchFixEnabled then
		glitchButton.Text = "SG [Z]: ON | SPD: " .. math.floor(currentSpeed)
		glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
	else
		glitchButton.Text = "SG [Z]: OFF"
		glitchButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		setUnnaturalPhysics(false)
		isDesynced = false
		currentSpeed = BASE_GLITCH_SPEED
	end
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Z then
		toggleGlitch()
		return
	end

	-- Детект работы вашего макроса (Shift, Ctrl, I/O, A/D, боковые кнопки мыши)
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.D
		or input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift
		or input.KeyCode == Enum.KeyCode.LeftControl
		or input.KeyCode == Enum.KeyCode.I or input.KeyCode == Enum.KeyCode.O
		or input.UserInputType == Enum.UserInputType.MouseButton4
		or input.UserInputType == Enum.UserInputType.MouseButton5 then
		macroInputPulse = math.min(macroInputPulse + 1.5, 6)
	end
end)

UserInputService.InputChanged:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	-- Детект макроса через колесо мыши (Scroll / Zoom)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		macroInputPulse = math.min(macroInputPulse + 2, 6)
	end
end)

-- Основной цикл: набор скорости до 76 -> разблокировка свыше 76 при работе вашего макроса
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

	-- 2. Проверка активности вашего макроса (резкие повороты камеры/Shift-Lock или ввод)
	local cam = workspace.CurrentCamera
	local currentLook = cam and cam.CFrame.LookVector or root.CFrame.LookVector
	local dot = math.clamp(lastCamLook:Dot(currentLook), -1, 1)
	local angleDelta = math.acos(dot)
	lastCamLook = currentLook

	local macroDetected = (angleDelta > 0.08) or (macroInputPulse > 0)

	if glitchFixEnabled and (emoteTrack or isDesynced) then
		if not wasSliding then
			setUnnaturalPhysics(true)
			wasSliding = true
		end

		freezeWalkAnimations(true)

		if macroDetected then
			-- Ваш макрос разблокирует лимит 76 и разгоняет игрока дальше (до 150)
			currentSpeed = math.min(currentSpeed + MACRO_ACCEL, UNLOCKED_MAX_SPEED)
			macroInputPulse = math.max(macroInputPulse - 0.6, 0)
		else
			if currentSpeed < NORMAL_CAP then
				-- Без макроса обороты сами растут и упираются в предел 76
				currentSpeed = math.min(currentSpeed + NORMAL_ACCEL, NORMAL_CAP)
			elseif currentSpeed > NORMAL_CAP then
				-- Если макрос отпущен, скорость плавно возвращается обратно к пределу 76
				currentSpeed = math.max(NORMAL_CAP, currentSpeed * MACRO_DECAY)
			end
		end

