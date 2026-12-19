-- Bieganie: przytrzymaj Shift (pad: wciśnij lewą gałkę).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local WALK_SPEED = 16
local RUN_SPEED = 39 -- było 30, +30%

local player = Players.LocalPlayer
local action = RS:WaitForChild("RuchInput"):WaitForChild("Bieg")
local running = false

local function apply()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = running and RUN_SPEED or WALK_SPEED
	end
end

action.Pressed:Connect(function()
	running = true
	apply()
end)
action.Released:Connect(function()
	running = false
	apply()
end)

player.CharacterAdded:Connect(function(ch)
	ch:WaitForChild("Humanoid")
	running = false
	apply()
end)
if player.Character then apply() end
