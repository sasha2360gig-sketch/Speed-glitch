local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character, root, humanoid, animator
local comEnabled = true
local glitchFixEnabled = true

-- Настройки
local GLITCH_SPEED = 33        -- Скорость скольжения
local ACCEL_RATE = 0.4         -- Плавность разгона (0.1 - медленно, 0.9 - быстро)
local CROSS_FORWARD_OFFSET = 6 -- Смещение визуальной оси вперед
local EMOTE_HALF_POINT = 0.45  -- Точка активации десинка (45% анимации)

local axisModel, renderConn
local originalFriction = {}
local standardAnimIds = {}
local isDesynced = false
local wasSliding = false

-- Интерфейс
local gui = Instance.new("ScreenGui")
gui.Name = "MM2_V3_EmoteDesync_Fixed"
gui.ResetOnSpawn = false
-- Безопасное получение родительского объекта для GUI
local function getSafeParent()
	if gethui then return gethui() end
	if game:GetService("CoreGui"):FindFirstChild("RobloxGui") then
		return game:GetService("CoreGui")
	end
	return player:WaitForChild("PlayerGui")
end
gui.Parent = getSafeParent()

local function createButton(text, pos, color)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 175, 0, 36)
	btn.Position = pos
	btn.Text = text
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.SourceSansBold
	btn.TextSize = 15
	btn.Draggable = true
	btn.Active = true
	btn.Parent = gui
	return btn
end

local comButton = createButton("COM: ON", UDim2.new(0, 10, 0, 10), Color3.fromRGB(30, 110, 50))
local glitchButton = createButton("EMOTE DESYNC [Z]: ON", UDim2.new(0, 10, 0, 52), Color3.fromRGB(30, 110, 50))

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

-- Поиск активной нестандартной анимации (эмоции)
local function getActiveBoughtEmoteTrack()
	if not animator then return nil end
	
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if track.IsPlaying and track.Animation then
			local animId = track.Animation.AnimationId
			-- Пропускаем пустые ID и стандартные анимации
			if animId ~= "" and not standardAnimIds[animId] then
				local nameLower = track.Name:lower()
				-- Исключаем анимации оружия
				if not nameLower:find("tool") and not nameLower:find("knife") and not nameLower:find("gun") then
					return track
				end
			end
		end
	end
	return nil
end

local function hasEquippedTool()
	if not character then return false end
	-- Проверяем только непосредственных детей персонажа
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
				-- Сохраняем оригинальные свойства только если их еще нет
				if not originalFriction[part] then
					originalFriction[part] = part.CustomPhysicalProperties
				end
				-- Устанавливаем скользкие свойства
				part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 100)
			else
				-- Восстанавливаем оригинал
				if originalFriction[part] then
					part.CustomPhysicalProperties = originalFriction[part]
				end
			end
		end
	end
	
	if not state then
		table.clear(originalFriction)
	end
end

local function createAxis()
	cleanupAxis()
	if not comEnabled then return end
	
	axisModel = Instance.new("Model")
	axisModel.Name = "DebugAxis"
	axisModel.Parent = workspace

	local function makePart(size, color)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.Transparency = 0.3 -- Сделаем полупрозрачным для удобства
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
	root = char:WaitForChild("HumanoidRootPart", 5)
	humanoid = char:WaitForChild("Humanoid", 5)
	
	if not root or not humanoid then return end -- Защита от ошибок
	
	animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	
	table.clear(originalFriction)
	isDesynced = false
	wasSliding = false

	task.defer(function()
		cacheStandardAnimations(char)
	end)

	if comEnabled then
		createAxis()
	end

	-- Очистка при смерти
	local diedConn
	diedConn = humanoid.Died:Connect(function()
		isDesynced = false
		setSlippery(false)
		wasSliding = false
		cleanupAxis()
		diedConn:Disconnect()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

-- Основной цикл физики и логики десинка
RunService.Heartbeat:Connect(function()
	-- Быстрая проверка условий выхода
	if not glitchFixEnabled then return end
	if not (root and root.Parent and humanoid and humanoid.Health > 0) then return end

	local emoteTrack = getActiveBoughtEmoteTrack()
	local equipped = hasEquippedTool()

	-- Логика включения/выключения десинка
	if emoteTrack and equipped then
		local len = emoteTrack.Length
		local progress = (len > 0) and (emoteTrack.TimePosition / len) or 0.5

		if progress >= EMOTE_HALF_POINT then
			isDesynced = true
		end
	elseif not equipped then
		isDesynced = false
	end

	-- Применение физики скольжения
	local shouldSlide = (emoteTrack or isDesynced) and humanoid.MoveDirection.Magnitude > 0

	if shouldSlide then
		if not wasSliding then
			setSlippery(true)
			wasSliding = true
		end

		local currentVel = root.AssemblyLinearVelocity
		local targetDir = humanoid.MoveDirection.Unit
		local targetHorizontal = targetDir * GLITCH_SPEED

		-- Плавное изменение скорости (Lerp)
		local newX = currentVel.X + (targetHorizontal.X - currentVel.X) * ACCEL_RATE
		local newZ = currentVel.Z + (targetHorizontal.Z - currentVel.Z) * ACCEL_RATE
		
		-- Сохраняем Y-скорость (гравитация/прыжки)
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
		-- Сброс состояний при выключении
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
