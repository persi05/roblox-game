-- Szybkie teleporty: wejście w strefę (tag "Teleport", atrybut CelPozycja) przenosi postać do celu.
local CS = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ODNOWIENIE = 2
local ostatni = {}

local function podlacz(strefa)
	strefa.Touched:Connect(function(hit)
		local ch = hit.Parent
		local player = ch and Players:GetPlayerFromCharacter(ch)
		if not player then return end
		local hum = ch:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		local teraz = os.clock()
		if ostatni[player] and teraz - ostatni[player] < ODNOWIENIE then return end
		local cel = strefa:GetAttribute("CelPozycja")
		if typeof(cel) ~= "Vector3" then return end
		ostatni[player] = teraz
		-- przy StreamingEnabled: najpierw wczytaj okolicę celu, żeby postać nie spadła
		if workspace.StreamingEnabled then pcall(function() player:RequestStreamAroundAsync(cel, 5) end) end
		local obrot = ch:GetPivot().Rotation
		ch:PivotTo(CFrame.new(cel) * obrot)
	end)
end
for _, s in CS:GetTagged("Teleport") do podlacz(s) end
CS:GetInstanceAddedSignal("Teleport"):Connect(podlacz)
Players.PlayerRemoving:Connect(function(p) ostatni[p] = nil end)
