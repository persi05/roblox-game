-- Sakiewki: podpowiedź E u sakiewek z łupem widzi tylko właściciel (zabójca potwora).
-- Na komputerze sakiewkę otwiera się tylko klawiszem E (bez klikania myszką),
-- na telefonie/tablecie można dotknąć podpowiedzi (inaczej nie dałoby się jej otworzyć).
local Players = game:GetService("Players")
local CS = game:GetService("CollectionService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer

local sakiewki = {}

local function dotyk()
	return UIS.PreferredInput == Enum.PreferredInput.Touch
end

local function sprawdz(s)
	local wl = s:GetAttribute("WlascicielId")
	local moja = (wl == nil) or (wl == player.UserId)
	for _, p in s:GetDescendants() do
		if p:IsA("ProximityPrompt") then
			p.Enabled = moja
			p.ClickablePrompt = dotyk()
		end
	end
end

local function ustaw(s)
	if not s:IsA("Model") or sakiewki[s] then return end
	if s:GetAttribute("NazwaOkna") ~= "Sakiewka" then return end
	sakiewki[s] = true
	sprawdz(s)
	s.DescendantAdded:Connect(function(d) if d:IsA("ProximityPrompt") then sprawdz(s) end end)
	s:GetAttributeChangedSignal("WlascicielId"):Connect(function() sprawdz(s) end)
	s.AncestryChanged:Connect(function(_, parent) if not parent then sakiewki[s] = nil end end)
end

for _, s in CS:GetTagged("Skrzynia") do ustaw(s) end
CS:GetInstanceAddedSignal("Skrzynia"):Connect(ustaw)
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	for s in sakiewki do sprawdz(s) end
end)
