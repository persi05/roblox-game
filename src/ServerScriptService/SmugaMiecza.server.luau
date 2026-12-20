-- Smuga za ostrzem miecza przy ciosie.
-- Każde narzędzie z Handle w postaci gracza dostaje dwa Attachmenty (nasada ostrza i czubek) i Trail.
-- Czubek = koniec Handle po przeciwnej stronie niż chwyt (Tool.Grip), więc działa dla różnych mieczy.
-- Trail włącza się na czas ciosu po AtakZdarzenie (dla wszystkich graczy);
-- WalkaKlient włącza go też lokalnie od razu, żeby u atakującego nie było opóźnienia.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Walka = RS:WaitForChild("Walka")
local K = require(Walka:WaitForChild("Konfig"))
local atakEv = Walka:WaitForChild("AtakZdarzenie")

local function przygotuj(tool)
	local h = tool:FindFirstChild("Handle")
	if not (tool:IsA("Tool") and h and h:IsA("BasePart")) or h:FindFirstChild("SmugaCiosu") then return end
	local chwyt = tool.Grip.Position
	local kier = chwyt.Magnitude > 0.05 and -chwyt.Unit or Vector3.yAxis
	-- jak daleko od środka w kierunku `kier` sięga prostopadłościan Handle
	local t = math.huge
	for _, os in { "X", "Y", "Z" } do
		local d = math.abs(kier[os])
		if d > 1e-3 then t = math.min(t, h.Size[os] / 2 / d) end
	end
	local czubek = kier * t * 0.95
	local nasada = chwyt:Lerp(czubek, 0.3)
	local a0 = Instance.new("Attachment") a0.Name = "SmugaNasada" a0.Position = nasada a0.Parent = h
	local a1 = Instance.new("Attachment") a1.Name = "SmugaCzubek" a1.Position = czubek a1.Parent = h
	local tr = Instance.new("Trail")
	tr.Name = "SmugaCiosu"
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Enabled = false
	tr.Lifetime = 0.18
	tr.MinLength = 0.05
	tr.LightEmission = 0.6
	tr.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 220, 255))
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.3) })
	tr.Parent = h
end

local function postac(ch)
	for _, c in ch:GetChildren() do przygotuj(c) end
	ch.ChildAdded:Connect(przygotuj)
end
local function gracz(p)
	if p.Character then postac(p.Character) end
	p.CharacterAdded:Connect(postac)
	local bp = p:WaitForChild("Backpack", 10)
	if bp then
		for _, c in bp:GetChildren() do przygotuj(c) end
		bp.ChildAdded:Connect(przygotuj)
	end
end
for _, p in Players:GetPlayers() do task.spawn(gracz, p) end
Players.PlayerAdded:Connect(gracz)

local tokeny = {}
atakEv.OnServerEvent:Connect(function(player, krok)
	local dane = type(krok) == "number" and K.COMBO[krok]
	local ch = player.Character
	local tool = dane and ch and ch:FindFirstChildOfClass("Tool")
	local tr = tool and tool:FindFirstChild("Handle") and tool.Handle:FindFirstChild("SmugaCiosu")
	if not tr then return end
	tr.Enabled = true
	local moj = (tokeny[tr] or 0) + 1
	tokeny[tr] = moj
	task.delay(dane.czas * 0.85, function()
		if tokeny[tr] == moj then tr.Enabled = false tokeny[tr] = nil end
	end)
end)
