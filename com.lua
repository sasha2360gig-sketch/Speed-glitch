local Players = game:GetService("Players")
local RunSvc = game:GetService("RunService")

local lp = Players.LocalPlayer
local hrp, hum, animCtrl
local showCross, glitchActive = false, false
local crossFolder, renderLoop, equipEvent, unequipEvent
local anchorWeight, weldLink

local skipAnims = {
	animation = true, idle = true, walkanim = true, runanim = true,
	jumpanim = true, fallanim = true, climbanim = true, swim = true,
	swimidle = true, sit = true
}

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

local function clearWeight()
	if weldLink then weldLink:Destroy() weldLink = nil end
	if anchorWeight then anchorWeight:Destroy() anchorWeight = nil end
end

local function clearCross()
	if renderLoop then renderLoop:Disconnect() renderLoop = nil end
	if crossFolder then crossFolder:Destroy() crossFolder = nil end
end

local function checkEmote()
	if not animCtrl then return false end
	for _, tr in ipairs(animCtrl:GetPlayingAnimationTracks()) do
		if tr.IsPlaying then
			local n = tr.Name:lower()
			if not skipAnims[n] or tr.Priority.Value >= Enum.AnimationPriority.Action.Value then
				return true
			end
		end
	end
	return false
end

-- Десинк: сдвиг центра масс через якорную точку с большим весом
local function shiftCenterOfMass(worldPos)
	clearWeight()
	if not hrp or not hrp.Parent then return end

	local w = Instance.new("Part")
	w.Name = "ComAnchorPart"
	w.Size = Vector3.new(1, 1, 1)
	w.CFrame = CFrame.new(worldPos)
	w.Transparency = 1
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.Massless = false
	w.CustomPhysicalProperties = PhysicalProperties.new(100, 0, 0, 0, 0)
	w.Parent = hrp.Parent

	local link = Instance.new("WeldConstraint")
	link.Part0 = hrp
	link.Part1 = w
	link.Parent = w

	anchorWeight = w
	weldLink = link
end

-- Десинк по скорости: при глитче скорость рвётся выше серверной
local desyncConnection
local function startDesync()
	if desyncConnection then return end
	desyncConnection = RunSvc.Heartbeat:Connect(function()
		if not glitchActive or not hrp or not hum then return end
		if not checkEmote() then
			clearWeight()
			return
		end
		hum.WalkSpeed = 200
		if hrp.AssemblyLinearVelocity.Magnitude > 0 then
			hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity * 1.2
		end
	end)
end

local function stopDesync()
	if desyncConnection then
		desyncConnection:Disconnect()
		desyncConnection = nil
	end
	clearWeight()
	if hum then hum.WalkSpeed = 16 end
end

local function onSpawn(char)
	hrp = char:WaitForChild("HumanoidRootPart")
	hum = char:WaitForChild("Humanoid")
	animCtrl = hum:WaitForChild("Animator")
	clearWeight()

	if equipEvent then equipEvent:Disconnect() end
	if unequipEvent then unequipEvent:Disconnect() end

	equipEvent = char.ChildAdded:Connect(function(obj)
		if glitchActive and obj:IsA("Tool") and checkEmote() and hrp then
			shiftCenterOfMass(hrp.Position)
		end
	end)

	unequipEvent = char.ChildRemoved:Connect(function(obj)
		if obj:IsA("Tool") then
			clearWeight()
		end
	end)

	hum.Died:Connect(function()
		showCross = false
		btnCom.Text = "COM OFF"
		clearCross()
		clearWeight()
		stopDesync()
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
		if anchorWeight and not checkEmote() then
			clearWeight()
		end
		local cf = CFrame.new(hrp.AssemblyCenterOfMass) * hrp.CFrame.Rotation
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
		startDesync()
	else
		stopDesync()
	end
end)
