local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer
local char, root, hum, anim
local comOn, sgOn = true, true
local speed, pulse = 24, 0
local lastLook = Vector3.new(0, 0, -1)
local stdAnims = {}
local axis, conn

local gui = Instance.new("ScreenGui")
gui.Name = "MM2_V2_Glitch"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function makeBtn(text, y, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 210, 0, 36)
	b.Position = UDim2.new(0, 10, 0, y)
	b.Text = text
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.SourceSansBold
	b.TextSize = 15
	b.Draggable = true
	b.Active = true
	b.Parent = gui
	return b
end

local comBtn = makeBtn("COM: ON", 10, Color3.fromRGB(30, 110, 50))
local sgBtn = makeBtn("V2 GLITCH [Z]: ON | 24", 52, Color3.fromRGB(30, 110, 50))

local function clearAxis()
	if conn then conn:Disconnect() conn = nil end
	if axis then axis:Destroy() axis = nil end
end

local function makeAxis()
	clearAxis()
	axis = Instance.new("Model", workspace)
	local function p(sz, col)
		local part = Instance.new("Part", axis)
		part.Size, part.Color = sz, col
		part.Material = Enum.Material.Neon
		part.Anchored, part.CanCollide = true, false
		return part
	end
	local x = p(Vector3.new(3, 0.3, 0.3), Color3.new(1, 0, 0))
	local y = p(Vector3.new(0.3, 3, 0.3), Color3.new(0, 1, 0))
	local z = p(Vector3.new(0.3, 0.3, 3), Color3.new(0, 0, 1))
	conn = RunService.RenderStepped:Connect(function()
		if comOn and root and root.Parent then
			local cf = CFrame.new(root.AssemblyCenterOfMass) * (root.CFrame - root.Position)
			x.CFrame, y.CFrame, z.CFrame = cf, cf, cf
		end
	end)
end

local function onChar(c)
	char = c
	root = c:WaitForChild("HumanoidRootPart")
	hum = c:WaitForChild("Humanoid")
	anim = hum:WaitForChild("Animator")
	table.clear(stdAnims)
	speed = 24
	task.wait(0.2)
	local an = c:FindFirstChild("Animate")
	if an then
		for _, ch in ipairs(an:GetDescendants()) do
			if ch:IsA("Animation") and ch.AnimationId ~= "" then stdAnims[ch.AnimationId] = true end
		end
	end
	if workspace.CurrentCamera then lastLook = workspace.CurrentCamera.CFrame.LookVector end
	if comOn then makeAxis() end
	hum.Died:Connect(function() speed = 24 clearAxis() end)
end

player.CharacterAdded:Connect(onChar)
if player.Character then onChar(player.Character) end

local function getEmote()
	if not anim then return nil end
	for _, t in ipairs(anim:GetPlayingAnimationTracks()) do
		if t.IsPlaying and t.Animation and t.Animation.AnimationId ~= "" and not stdAnims[t.Animation.AnimationId] then
			local n = t.Name:lower()
			if not n:find("tool") and not n:find("knife") and not n:find("gun") then return t end
		end
	end
	return nil
end

local function toggleSG()
	sgOn = not sgOn
	sgBtn.Text = sgOn and ("V2 GLITCH [Z]: ON | " .. math.floor(speed)) or "V2 GLITCH [Z]: OFF"
	sgBtn.BackgroundColor3 = sgOn and Color3.fromRGB(30, 110, 50) or Color3.fromRGB(40, 40, 40)
	if not sgOn then speed = 24 end
end

UIS.InputBegan:Connect(function(i, gp)
	if gp then return end
	if i.KeyCode == Enum.KeyCode.Z then toggleSG() return end
	pulse = math.min(pulse + 2, 8)
end)

UIS.InputChanged:Connect(function(i, gp)
	if not gp and i.UserInputType == Enum.UserInputType.MouseWheel then pulse = math.min(pulse + 2.5, 8) end
end)

RunService.Heartbeat:Connect(function()
	if not (root and root.Parent and hum and hum.Health > 0) then return end

	local em = sgOn and getEmote() or nil
	local inAir = (hum.FloorMaterial == Enum.Material.Air)

	local cam = workspace.CurrentCamera
	local look = cam and cam.CFrame.LookVector or root.CFrame.LookVector
	local ang = math.acos(math.clamp(lastLook:Dot(look), -1, 1))
	lastLook = look

	-- В V2 импульс срабатывает при активной эмоции В ВОЗДУХЕ (во время прыжка / бхопа)
	if sgOn and em and inAir then
		if ang > 0.08 or pulse > 0 then
			speed = math.min(speed + 2.8, 150)
			pulse = math.max(pulse - 0.6, 0)
		else
			speed = speed < 76 and math.min(speed + 1.2, 76) or math.max(76, speed * 0.96)
		end

		local md = hum.MoveDirection
		local vel = root.AssemblyLinearVelocity
		if md.Magnitude > 0 then
			local d = Vector3.new(md.X, 0, md.Z).Unit
			root.AssemblyLinearVelocity = Vector3.new(d.X * speed, vel.Y, d.Z * speed)
		else
			local d = Vector3.new(look.X, 0, look.Z).Unit
			root.AssemblyLinearVelocity = Vector3.new(d.X * speed, vel.Y, d.Z * speed)
		end

		sgBtn.Text = (speed > 77 and "V2 UNLOCKED: " or "V2 GLITCH [Z]: ") .. math.floor(speed)
		sgBtn.BackgroundColor3 = speed > 77 and Color3.fromRGB(160, 50, 30) or Color3.fromRGB(30, 110, 50)
	elseif not inAir then
		-- На земле обороты плавно затухают, позволяя сохранить скорость при быстром повторном прыжке (Bhop)
		speed = math.max(24, speed * 0.94)
		if sgOn then
			sgBtn.Text = "V2 GLITCH [Z]: ON | " .. math.floor(speed)
			sgBtn.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
		end
	end
end)

comBtn.MouseButton1Click:Connect(function()
	comOn = not comOn
	comBtn.Text = comOn and "COM: ON" or "COM: OFF"
	comBtn.BackgroundColor3 = comOn and Color3.fromRGB(30, 110, 50) or Color3.fromRGB(40, 40, 40)
	if comOn then makeAxis() else clearAxis() end
end)

sgBtn.MouseButton1Click:Connect(toggleSG)
