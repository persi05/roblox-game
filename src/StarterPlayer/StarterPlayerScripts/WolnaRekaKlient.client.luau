-- Zgłasza serwerowi (WolnaRekaSerwer), co leży w slocie pod mieczem (wolna ręka),
-- żeby pokazał to w lewej ręce postaci.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local E = require(RS:WaitForChild("EkwipunekKlient"))
local ev = RS:WaitForChild("WolnaRekaZdarzenie")

local SLOT = "Shield"
local wyslany = false -- false = jeszcze nic nie wysłano (nil to poprawna wartość: pusty slot)

local function zglos(wymus)
	local t = E.armor[SLOT]
	if not wymus and t == wyslany then return end
	wyslany = t
	ev:FireServer(t)
end

E.Changed:Connect(function() zglos(false) end)
Players.LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.5)
	zglos(true)
end)
zglos(true)
