local Players = game:GetService("Players")
local RunSvc = game:GetService("RunService")

local lp = Players.LocalPlayer
local hrp, hum, animCtrl
local showCross, glitchActive = false, false
local lockedPos = nil
local crossFolder, renderLoop, equipEvent, unequipEvent
local anchorPart, ropeLink

local screen = Instance.new("ScreenGui")
screen.Name = "SpencerComUi"
screen.ResetOnSpawn = false
screen.Parent = lp:WaitForChild("PlayerGui")

local function createBtn(label, yOffset)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 125, 0, 38)
	b.Position = UDim2.new(0, 10, 0, yOffset)
	b.Text = label
	b.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = screen
	return b
end

local btnCom = createBtn("COM OFF", 10)
local btnGlitch = createBtn("GLITCH: OFF", 54)

local function clearAnchor()
	lockedPos = nil
	if ropeLink then ropeLink:Destroy() ropeLink = nil end
	if anchorPart then anchorPart:Destroy() anchorPart = nil end
end

local function clearCross()
	if renderLoop then renderLoop:Disconnect() renderLoop = nil end
	if crossFolder then crossFolder:Destroy() crossFolder = nil end
end

local function lockAtCurrentPoint()
	clearAnchor()
	if not hrp or not hrp.Parent then return end

	lockedPos = hrp.AssemblyCenterOfMass

	-- Фиксированная точка в мире (остаётся стоять на месте, пока ты отходишь)
	local p = Instance.new("Part")
	p.Name = "ComWorldAnchor"
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.Position = lockedPos
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Parent = workspace

	anchorPart = p
end

local function onSpawn(char)
	hrp = char:WaitForChild("HumanoidRootPart")
	hum = char:WaitForChild("Humanoid")
	animCtrl = hum:WaitForChild("Animator")
	clearAnchor()

	if equipEvent then equipEvent:Disconnect() end
	if unequipEvent then unequipEvent:Disconnect() end

	-- Срабатывает сразу, когда достаёшь любой предмет при включённом GLITCH: ON
	equipEvent = char.ChildAdded:Connect(function(obj)
		if glitchActive and obj:IsA("Tool") and hrp then
			lockAtCurrentPoint()
		end
	end)

	-- Сбрасывает фиксацию, когда убираешь предмет
	unequipEvent = char.ChildRemoved:Connect(function(obj)
		if obj:IsA("Tool") then
			clearAnchor()
		end
	end)

	hum.Died:Connect(function()
		showCross = false
		btnCom.Text = "COM OFF"
		clearCross()
		clearAnchor()
	end)
end

lp.CharacterAdded:Connect(onSpawn)
if lp.Character then onSpawn(lp.Character) end

local function buildCross()
	clearCross()
	crossFolder = Instance.new("Model")
	crossFolder.Parent = workspace

	local function bar(sz, col)
		local p = Instance.new("Part")
		p.Size = sz
		p.Color = col
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.Parent = crossFolder
		return p
	end

	local bx = bar(Vector3.new(3, 0.3, 0.3), Color3.fromRGB(255, 0, 0))
	local by = bar(Vector3.new(0.3, 3, 0.3), Color3.fromRGB(0, 255, 0))
	local bz = bar(Vector3.new(0.3, 0.3, 3), Color3.fromRGB(0, 0, 255))

	renderLoop = RunSvc.RenderStepped:Connect(function()
		if not showCross or not hrp or not hrp.Parent then return end

		local targetPos = lockedPos or hrp.AssemblyCenterOfMass
		local cf = CFrame.new(targetPos) * hrp.CFrame.Rotation
		bx.CFrame = cf
		by.CFrame = cf
		bz.CFrame = cf
	end)
end

btnCom.MouseButton1Click:Connect(function()
	showCross = not showCross
	btnCom.Text = showCross and "ON" or "COM OFF"
	if showCross then buildCross() else clearCross() end
end)

btnGlitch.MouseButton1Click:Connect(function()
	glitchActive = not glitchActive
	btnGlitch.Text = glitchActive and "GLITCH: ON" or "GLITCH: OFF"
	if glitchActive then
		-- Если предмет уже в руках при нажатии кнопки — сразу фиксируем точку
		if hrp and hrp.Parent and hrp.Parent:FindFirstChildOfClass("Tool") then
			lockAtCurrentPoint()
		end
	else
		clearAnchor()
	end
end)
