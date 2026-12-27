local Players = game:GetService("Players")
local RunSvc = game:GetService("RunService")

local lp = Players.LocalPlayer
local hrp, hum, animCtrl
local showCross = false

local desyncActive = false
local lockedPos = nil
local frozenToolHandle = nil
local originalMotor = nil

local crossFolder, renderLoop, stepLoop

local skipAnims = {
	animation = true, idle = true, walkanim = true, runanim = true,
	jumpanim = true, fallanim = true, climbanim = true, swim = true,
	swimidle = true, sit = true, toolnoneanim = true
}

-- GUI (только кнопка COM)
local screen = Instance.new("ScreenGui")
screen.Name = "ComTimingVisualizer"
screen.ResetOnSpawn = false
screen.Parent = lp:WaitForChild("PlayerGui")

local btnCom = Instance.new("TextButton")
btnCom.Size = UDim2.new(0, 120, 0, 40)
btnCom.Position = UDim2.new(0, 10, 0, 10)
btnCom.Text = "COM OFF"
btnCom.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
btnCom.TextColor3 = Color3.new(1, 1, 1)
btnCom.Parent = screen

local function isEmoting()
	if not animCtrl then return false end
	for _, tr in ipairs(animCtrl:GetPlayingAnimationTracks()) do
		if tr.IsPlaying then
			local n = tr.Name:lower()
			if n:find("moon") or not skipAnims[n] or tr.Priority.Value >= Enum.AnimationPriority.Action.Value then
				return true
			end
		end
	end
	return false
end

local function getEquippedTool()
	if not hrp or not hrp.Parent then return nil end
	return hrp.Parent:FindFirstChildOfClass("Tool")
end

local function resetDesync()
	desyncActive = false
	lockedPos = nil
	if originalMotor and originalMotor.Parent then
		originalMotor.Enabled = true
	end
	originalMotor = nil
	frozenToolHandle = nil
end

local function triggerDesync(tool)
	if desyncActive or not hrp or not hrp.Parent then return end
	desyncActive = true
	lockedPos = hrp.AssemblyCenterOfMass

	local handle = tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		frozenToolHandle = handle
		for _, desc in ipairs(hrp.Parent:GetDescendants()) do
			if desc:IsA("Motor6D") and desc.Name == "RightGrip" then
				originalMotor = desc
				desc.Enabled = false
				break
			elseif desc:IsA("Weld") and desc.Name == "RightGrip" then
				desc:Destroy()
				break
			end
		end
	end
end

local function clearCross()
	if renderLoop then renderLoop:Disconnect() renderLoop = nil end
	if crossFolder then crossFolder:Destroy() crossFolder = nil end
end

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
		local targetPos = (desyncActive and lockedPos) or hrp.AssemblyCenterOfMass
		local cf = CFrame.new(targetPos) * hrp.CFrame.Rotation
		bx.CFrame = cf
		by.CFrame = cf
		bz.CFrame = cf
	end)
end

local function onSpawn(char)
	hrp = char:WaitForChild("HumanoidRootPart")
	hum = char:WaitForChild("Humanoid")
	animCtrl = hum:WaitForChild("Animator")
	resetDesync()

	char.ChildRemoved:Connect(function(obj)
		if obj:IsA("Tool") then
			resetDesync()
		end
	end)

	hum.Died:Connect(function()
		showCross = false
		btnCom.Text = "COM OFF"
		clearCross()
		resetDesync()
	end)
end

lp.CharacterAdded:Connect(onSpawn)
if lp.Character then onSpawn(lp.Character) end

-- Отслеживание тайминга: Эмоция + Предмет в руке
stepLoop = RunSvc.Heartbeat:Connect(function()
	if not hrp or not hrp.Parent or not hum then return end

	local tool = getEquippedTool()
	local emoting = isEmoting()

	if tool and emoting then
		if not desyncActive then
			triggerDesync(tool)
		end

		if frozenToolHandle and frozenToolHandle.Parent and lockedPos then
			frozenToolHandle.AssemblyLinearVelocity = Vector3.zero
			frozenToolHandle.CFrame = CFrame.new(lockedPos)
		end
	else
		if desyncActive then
			resetDesync()
		end
	end
end)

btnCom.MouseButton1Click:Connect(function()
	showCross = not showCross
	btnCom.Text = showCross and "ON" or "COM OFF"
	if showCross then buildCross() else clearCross() end
end)
