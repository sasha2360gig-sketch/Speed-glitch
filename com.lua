-- Venice Speed Glitch (macro-friendly)
-- MODE = "toggle" — макрос жмёт клавишу один раз (вкл/выкл)
-- MODE = "hold"   — работает только пока клавиша зажата (макрос держит)

local MODE       = "toggle"
local KEY        = Enum.KeyCode.F6   -- ← эту клавишу должен посылать макрос
local SPEED      = 150               -- 100–200 стабильно, выше 300 кидает
local POWER      = 0.45              -- сила подброса, 0.3–0.7
local HOLD_GRACE = 0.40              -- сек: спам-макрос считается «зажатием»
local DEBOUNCE   = 0.25              -- сек: антидребезг для toggle

local UIS        = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LP         = game:GetService("Players").LocalPlayer

local latched, lastDown, lastToggle = false, 0, 0

local function hum()  local c = LP.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function root() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end

local function isActive()
    if MODE == "hold" then return (tick() - lastDown) <= HOLD_GRACE end
    return latched
end

UIS.InputBegan:Connect(function(i, gp)
    if gp or i.KeyCode ~= KEY then return end
    if UIS:GetFocusedTextBox() then return end
    lastDown = tick()
    if MODE == "toggle" and (tick() - lastToggle) > DEBOUNCE then
        lastToggle = tick()
        latched = not latched
    end
end)

-- индикатор состояния
local gui = Instance.new("ScreenGui")
gui.Name = "VeniceSpeedGlitch"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = (gethui and gethui()) or LP:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Size = UDim2.new(0, 150, 0, 26)
label.Position = UDim2.new(0, 16, 0, 16)
label.BackgroundColor3 = Color3.fromRGB(18, 19, 24)
label.BackgroundTransparency = 0.25
label.BorderSizePixel = 0
label.Font = Enum.Font.GothamBold
label.TextSize = 13
label.TextColor3 = Color3.fromRGB(160, 160, 170)
label.Text = "SPEED: OFF"
label.Parent = gui
Instance.new("UICorner", label).CornerRadius = UDim.new(0, 6)

task.spawn(function()
    while label.Parent do
        local a = isActive()
        label.Text = a and ("SPEED: ON " .. SPEED) or "SPEED: OFF"
        label.TextColor3 = a and Color3.fromRGB(140, 110, 255) or Color3.fromRGB(150, 150, 160)
        task.wait(0.15)
    end
end)

RunService.Heartbeat:Connect(function()
    local h, r = hum(), root()
    if not h or not r then return end

    if not isActive() then
        if h.WalkSpeed ~= 16 then h.WalkSpeed = 16 end
        return
    end

    h.WalkSpeed = SPEED
    if h.MoveDirection.Magnitude > 0 and h.FloorMaterial ~= Enum.Material.Air then
        h.Jump = true
        r.AssemblyLinearVelocity = r.AssemblyLinearVelocity + h.MoveDirection * (SPEED * POWER)
    end
end)

LP.CharacterAdded:Connect(function()
    latched = false
    task.wait(0.6)
    local h = hum() if h then h.WalkSpeed = 16 end
end)
