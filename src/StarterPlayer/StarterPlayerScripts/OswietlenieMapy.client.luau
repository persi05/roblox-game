-- Oświetlenie zależne od mapy.
-- Każda mapa ma folder w ReplicatedStorage.Oswietlenie (np. "Plaskowyz", "Arena") z niebem, atmosferą, efektami
-- i atrybutami ustawień Lighting. Mapa gracza wybierana jest tak:
--   1) atrybut gracza "Mapa" (jeśli ustawiony, np. przez teleport),
--   2) strefa: folder z atrybutami StrefaSrodek (Vector3) i StrefaPromien – gracz w tym promieniu,
--   3) mapa domyślna (atrybut Domyslna folderu Oswietlenie).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer
local folder = RS:WaitForChild("Oswietlenie")

-- atrybuty Strefa* to nie ustawienia Lighting
local POMIN = { StrefaSrodek = true, StrefaPromien = true }

local current = nil
local function apply(name)
	local preset = folder:FindFirstChild(name or "") or folder:FindFirstChild(folder:GetAttribute("Domyslna") or "")
	if not preset or preset == current then return end
	current = preset
	for _, c in ipairs(Lighting:GetChildren()) do
		if c:IsA("Sky") or c:IsA("Atmosphere") or c:IsA("PostEffect") or c:IsA("Clouds") then c:Destroy() end
	end
	for _, c in ipairs(preset:GetChildren()) do c:Clone().Parent = Lighting end
	for prop, val in pairs(preset:GetAttributes()) do
		if not POMIN[prop] then pcall(function() Lighting[prop] = val end) end
	end
end

local function wybierz()
	local m = player:GetAttribute("Mapa")
	if m and folder:FindFirstChild(m) then return m end
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if root then
		for _, p in ipairs(folder:GetChildren()) do
			local s, r = p:GetAttribute("StrefaSrodek"), p:GetAttribute("StrefaPromien")
			if typeof(s) == "Vector3" and typeof(r) == "number" then
				local d = Vector3.new(root.Position.X - s.X, 0, root.Position.Z - s.Z).Magnitude
				if d <= r then return p.Name end
			end
		end
	end
	return nil
end

apply(wybierz())
player:GetAttributeChangedSignal("Mapa"):Connect(function() apply(wybierz()) end)
while true do
	task.wait(0.5)
	apply(wybierz())
end
