local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

--==================== НАСТРОЙКИ ====================
local AXIS_LEN   = 3
local AXIS_THICK = 0.15

-- Включить десинк (скольжение) для всех эмоций
local DESYNC_ENABLED = true   
local DESYNC_SPEED   = 55     -- скорость скольжения, studs/s

-- Включить спид-глитч для Moonwalk
local GLITCH_ENABLED   = true  
local GLITCH_TOOL_NAME = "gg"  -- часть имени предмета-таблички
local REQUIRE_TOOL     = false -- ИЗМЕНЕНО: поставьте true, если хотите требовать предмет "gg"
local GLITCH_SPEED     = 120   -- скорость глитча, studs/s
local GLITCH_WALKSPEED = 60    -- WalkSpeed на время глитча

-- Названия анимаций для точного определения
local EMOTE_NAMES  = { Moonwalk = true, Shuffle = true, Floss = true }
local ANY_ACTION   = true      -- Считать любые Action-анимации эмоциями

--==================== СОСТОЯНИЕ ====================
local character, root, humanoid, animator
local diedConn, animConn
local enabled = false
local axisModel
local axisParts = {}
local emoteActive = false
local glitchActive = false
local emoteTrack
local emoteDir = Vector3.new(0, 0, -1)
local savedWalkSpeed

--==================== GUI ====================
local gui = Instance.new("ScreenGui")
gui.Name = "ComAxisGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(140, 62)
panel.Position = UDim2.fromOffset(10, 10)
panel.BackgroundTransparency = 1
panel.Parent = gui

local button = Instance.new("TextButton")
button.Name = "Toggle"
button.Size = UDim2.new(1, 0, 0, 40)
button.Text = "COM OFF"
button.TextColor3 = Color3.new(1, 1, 1)
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.AutoButtonColor = false
button.Parent = panel

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, 0, 0, 20)
status.Position = UDim2.fromOffset(0, 42)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.TextScaled = true
status.Font = Enum.Font.Code
status.Text = "axis: OFF"
status.Parent = panel

local function refreshStatus()
	local parts = { enabled and "axis: ON" or "axis: OFF" }
	if glitchActive then
		table.insert(parts, "GLITCH")
	elseif emoteActive then
		table.insert(parts, "desync")
	end
	status.Text = table.concat(parts, " | ")
end

--==================== ПЕРЕТАСКИВАНИЕ GUI ====================
local dragging = false
local moved = false
local dragStart, panelStart

local function makeDraggable(obj)
	obj.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = input.Position
			panelStart = panel.Position
			local conn
			conn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					conn:Disconnect()
				end
			end)
		end
	end)
end

makeDraggable(button)
makeDraggable(status)
makeDraggable(panel)

UserInputService.InputChanged:Connect(function(input)
	if not dragging then return end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local delta = input.Position - dragStart
	if delta.Magnitude > 5 then moved = true end
	panel.Position = UDim2.new(
		panelStart.X.Scale, panelStart.X.Offset + delta.X,
		panelStart.Y.Scale, panelStart.Y.Offset + delta.Y
	)
end)

--==================== ОСИ ====================
local function destroyAxis()
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
		axisParts = {}
	end
end

local function createAxis()
	destroyAxis()
	local model = Instance.new("Model")
	model.Name = "ComAxis"
	axisModel = model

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
		p.Parent = model
		table.insert(axisParts, p)
		return p
	end

	makePart(Vector3.new(AXIS_LEN, AXIS_THICK, AXIS_THICK), Color3.fromRGB(255, 0, 0))
	makePart(Vector3.new(AXIS_THICK, AXIS_LEN, AXIS_THICK), Color3.fromRGB(0, 255, 0))
	makePart(Vector3.new(AXIS_THICK, AXIS_THICK, AXIS_LEN), Color3.fromRGB(0, 0, 255))
	model.Parent = workspace
end

local function updateAxis()
	if not root or not root.Parent then return end
	-- Используем AssemblyCenterOfMass для более точного позиционирования центра
	local cf = CFrame.new(root.AssemblyCenterOfMass) * root.CFrame.Rotation
	for _, part in ipairs(axisParts) do
		part.CFrame = cf
	end
end

--==================== ОПРЕДЕЛЕНИЕ ЭМОЦИЙ ====================
local function isMoonwalk(track)
	if not track or not track.Animation then return false end
	local name = string.lower(track.Animation.Name or "")
	-- Проверяем наличие слова "moonwalk" в имени анимации
	return string.find(name, "moonwalk", 1, true) ~= nil
end

local function isEmote(track)
	if not track or not track.Animation then return false end
	
	-- 1. Проверка по именам из списка
	if EMOTE_NAMES[track.Animation.Name] then 
		return true 
	end
	
	-- 2. Проверка на Moonwalk (отдельно, так как он особый)
	if isMoonwalk(track) then 
		return true 
	end

	-- 3. Проверка любого Action приоритета
	if ANY_ACTION and track.Priority == Enum.AnimationPriority.Action then 
		return true 
	end
	
	return false
end

--==================== ПРЕДМЕТ "gg" ====================
local function hasGlitchTool()
	if not character then return false end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then return false end
	local n = string.lower(tool.Name)
	return string.find(n, string.lower(GLITCH_TOOL_NAME), 1, true) ~= nil
end

--==================== ЭМОЦИЯ / ДЕСИНК / ГЛИТЧ ====================
local stopEmote

local function startEmote(track, wantGlitch)
	if emoteActive or not root or not humanoid then return end
	
	emoteActive = true
	emoteTrack = track
	
	local glitch = wantGlitch and GLITCH_ENABLED
	
	-- Проверка наличия инструмента
	if glitch and REQUIRE_TOOL then
		if not hasGlitchTool() then
			print("[ComAxis] Glitch blocked: Tool '" .. GLITCH_TOOL_NAME .. "' not found in hand.")
			glitch = false
		else
			print("[ComAxis] Glitch activated with tool!")
		end
	else
		if glitch then print("[ComAxis] Glitch activated (no tool required).") end
	end
	
	glitchActive = glitch
	
	-- Определение начального направления
	local v = root.AssemblyLinearVelocity
	local dir = Vector3.new(v.X, 0, v.Z)
	
	-- Если персонаж стоит, используем направление взгляда
	if dir.Magnitude < 1 then
		local look = root.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	
	-- Защита от нулевого вектора
	if dir.Magnitude < 0.001 then 
		dir = Vector3.new(0, 0, -1) 
	end
	
	emoteDir = dir.Unit
	savedWalkSpeed = humanoid.WalkSpeed
	
	if glitchActive then
		humanoid.WalkSpeed = GLITCH_WALKSPEED
	end
	
	humanoid.PlatformStand = true
	refreshStatus()
	
	-- Подписка на остановку анимации
	track.Stopped:Connect(function()
		if emoteTrack == track then 
			stopEmote() 
		end
	end)
end

stopEmote = function()
	if not emoteActive then return end
	
	emoteActive = false
	glitchActive = false
	emoteTrack = nil
	
	if humanoid and humanoid.Parent then
		humanoid.PlatformStand = false
		humanoid.WalkSpeed = savedWalkSpeed or 16
	end
	
	if root and root.Parent then
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end
	
	refreshStatus()
end

--==================== ПРИВЯЗКА К ПЕРСОНАЖУ ====================
local function bindCharacter(char)
	if diedConn then diedConn:Disconnect() diedConn = nil end
	if animConn then animConn:Disconnect() animConn = nil end
	
	stopEmote()
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then animator = humanoid:WaitForChild("Animator") end
	
	diedConn = humanoid.Died:Connect(function()
		stopEmote()
		enabled = false
		button.Text = "COM OFF"
		destroyAxis()
		refreshStatus()
	end)
	
	animConn = animator.AnimationPlayed:Connect(function(track)
		if emoteActive then return end -- Игнорируем новые анимации, если уже идет эмоция
		
		if not DESYNC_ENABLED and not GLITCH_ENABLED then return end
		
		if isMoonwalk(track) then
			startEmote(track, true)          -- moonwalk -> глитч (если разрешено)
		elseif isEmote(track) then
			startEmote(track, false)         -- обычная эмоция -> только десинк
		end
	end)
end

LocalPlayer.CharacterAdded:Connect(bindCharacter)
if LocalPlayer.Character then
	task.spawn(bindCharacter, LocalPlayer.Character)
end

--==================== ОДИН ОБЩИЙ ЦИКЛ ====================
RunService.RenderStepped:Connect(function(dt)
	if enabled and root and root.Parent then
		updateAxis()
	end
	
	if emoteActive and root and root.Parent then
		-- Обновляем направление движения, если игрок пытается двигаться во время эмоции
		if humanoid then
			local md = humanoid.MoveDirection
			if md.Magnitude > 0.05 then
				emoteDir = Vector3.new(md.X, 0, md.Z).Unit
			end
		end
		
		local speed = glitchActive and GLITCH_SPEED or DESYNC_SPEED
		-- Применяем движение
		root.CFrame = root.CFrame + emoteDir * speed * dt
		-- Обнуляем физику, чтобы не было конфликтов
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end
end)

--==================== КНОПКА ====================
button.MouseButton1Click:Connect(function()
	if moved then
		moved = false
		return
	end
	
	if not enabled then
		if not root or not root.Parent then 
			warn("[ComAxis] Character not loaded yet.")
			return 
		end
		enabled = true
		button.Text = "ON"
		if not axisModel then createAxis() end
	else
		enabled = false
		button.Text = "COM OFF"
		destroyAxis()
	end
	refreshStatus()
end)
