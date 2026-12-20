-- Walka po stronie gracza: LPM = seria ciosów mieczem, Q = unik.
-- Animacje i ruch są tutaj (od razu, bez czekania na serwer); obrażenia liczy serwer (WalkaSerwer).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

local Walka = RS:WaitForChild("Walka")
local K = require(Walka:WaitForChild("Konfig"))
local atakEv = Walka:WaitForChild("AtakZdarzenie")
local unikEv = Walka:WaitForChild("UnikZdarzenie")
local input = Walka:WaitForChild("WalkaInput")
local akcjaAtak = input:WaitForChild("Atak")
local akcjaUnik = input:WaitForChild("Unik")
local kierunek = RS:WaitForChild("SterowanieInput"):WaitForChild("Kierunek")

local player = Players.LocalPlayer

---------------------------------------------------------------- animacje
local idAnimacji = {}
local function animacja(nazwa)
	if idAnimacji[nazwa] then return idAnimacji[nazwa] end
	local id = K.ANIMACJE[nazwa]
	if (not id or id == "") and RunService:IsStudio() then
		-- jeszcze nie wgrana na Roblox: w Studio graj lokalną wersję z folderu Animacje
		local kfs = Walka.Animacje:FindFirstChild(nazwa)
		if kfs then
			local ok, tymczasowe = pcall(KeyframeSequenceProvider.RegisterKeyframeSequence, KeyframeSequenceProvider, kfs)
			if ok then id = tymczasowe end
		end
	end
	if not id or id == "" then return nil end
	local a = Instance.new("Animation")
	a.AnimationId = id
	idAnimacji[nazwa] = a
	return a
end

local sciezki = {} -- [nazwa] = AnimationTrack (dla bieżącej postaci)
local function zagraj(nazwa, czas)
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then return end
	local tr = sciezki[nazwa]
	if not tr then
		local a = animacja(nazwa)
		if not a then return end
		tr = animator:LoadAnimation(a)
		tr.Priority = Enum.AnimationPriority.Action
		tr.Looped = false
		sciezki[nazwa] = tr
	end
	for n, inny in sciezki do
		if n ~= nazwa and inny.IsPlaying then inny:Stop(0.08) end
	end
	local predkosc = 1
	if czas and tr.Length > 0 then predkosc = tr.Length / czas end
	tr:Play(0.06, 1, predkosc)
end

---------------------------------------------------------------- pomocnicze
local function zywy()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and hum.RootPart then return ch, hum end
	return nil
end

local function maBron(ch)
	for _, t in ch:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("TypPrzedmiotu") == "Bron" then return true end
	end
	return false
end

-- kliknięcie w okno/przycisk interfejsu nie jest atakiem
local function nadInterfejsem()
	if UIS.PreferredInput == Enum.PreferredInput.Gamepad then return false end
	local m = UIS:GetMouseLocation() - GuiService:GetGuiInset()
	for _, g in player.PlayerGui:GetGuiObjectsAtPosition(m.X, m.Y) do
		if g.Visible and (g:IsA("GuiButton") or (g.Active and g.BackgroundTransparency < 0.95)) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- atak (seria ciosów)
local krok = 0
local koniecCiosu = 0
local kolejka = false
local unikDo = 0

local function ciach()
	local ch = zywy()
	if not ch or not maBron(ch) then return end
	local teraz = os.clock()
	if teraz < unikDo then return end
	if teraz < koniecCiosu then
		kolejka = true -- kliknięcie w trakcie ciosu: zagraj następny zaraz po nim
		return
	end
	krok = (teraz - koniecCiosu <= K.COMBO_OKNO) and (krok % #K.COMBO) + 1 or 1
	local dane = K.COMBO[krok]
	koniecCiosu = teraz + dane.czas
	kolejka = false
	-- w ruchu: wersja tylko na górę ciała, żeby nogi dalej biegły
	local hum = ch:FindFirstChildOfClass("Humanoid")
	local wRuchu = hum and hum.MoveDirection.Magnitude > 0.1
	zagraj(wRuchu and (dane.anim .. "G") or dane.anim, dane.czas)
	atakEv:FireServer(krok)
	-- smuga za mieczem od razu u siebie (serwer włącza ją wszystkim, patrz SmugaMiecza)
	local bron = ch:FindFirstChildOfClass("Tool")
	local smuga = bron and bron:FindFirstChild("Handle") and bron.Handle:FindFirstChild("SmugaCiosu")
	if smuga then
		smuga.Enabled = true
		task.delay(dane.czas * 0.85, function()
			-- gaś, chyba że w międzyczasie zaczął się następny cios (przerwanie przewrotem też gasi)
			if koniecCiosu <= teraz + dane.czas then smuga.Enabled = false end
		end)
	end
	ch:SetAttribute("MnoznikRuchu", K.SPOWOLNIENIE_ATAK)
	local moj = koniecCiosu
	task.delay(dane.czas, function()
		if koniecCiosu ~= moj then return end
		if ch.Parent then ch:SetAttribute("MnoznikRuchu", nil) end
		-- trzymany przycisk albo kliknięcie w trakcie = kolejny cios serii
		if kolejka or akcjaAtak:GetState() == true then
			kolejka = false
			ciach()
		end
	end)
end

akcjaAtak.Pressed:Connect(function()
	if nadInterfejsem() then return end
	ciach()
end)

---------------------------------------------------------------- unik
local unikGotowy = 0

-- przewrót tylko po płaskim: bez tego postać wjeżdżała z rozpędu na skały i wylatywała w górę
local promien = RaycastParams.new()
promien.FilterType = Enum.RaycastFilterType.Exclude
promien.IgnoreWater = true
local MIN_NORMALNA = math.cos(math.rad(K.UNIK_MAX_NACHYLENIE or 25))
local MAX_STOPIEN = K.UNIK_MAX_STOPIEN or 1
local MAX_SPADEK = K.UNIK_MAX_SPADEK or 2.5

-- czy da się turlać z miejsca, gdzie stoi postać, o `dalej` studów w kierunku `dir`
local function plasko(ch, hum, dir, dalej)
	local root = hum.RootPart
	promien.FilterDescendantsInstances = { ch }
	local pos = root.Position
	local doStop = hum.HipHeight + root.Size.Y / 2
	-- ściana / skała na wysokości tułowia
	local sciana = workspace:Raycast(pos, dir * (dalej + 1), promien)
	if sciana and sciana.Normal.Y < MIN_NORMALNA then return false end
	-- podłoże pod postacią
	-- (z zapasem, bo w trakcie przewrotu postać lekko podskakuje)
	local pod = workspace:Raycast(pos, Vector3.new(0, -(doStop + 3), 0), promien)
	if not pod or pod.Normal.Y < MIN_NORMALNA then return false end
	local stopy = pod.Position.Y
	-- podłoże przed postacią: nie wyżej niż stopień, nie niżej niż krawędź, nie stromo
	local start = Vector3.new(pos.X, stopy + MAX_STOPIEN + 1, pos.Z) + dir * dalej
	local przed = workspace:Raycast(start, Vector3.new(0, -(MAX_STOPIEN + 1 + MAX_SPADEK + 0.5), 0), promien)
	if not przed or przed.Normal.Y < MIN_NORMALNA then return false end
	local roznica = przed.Position.Y - stopy
	return roznica <= MAX_STOPIEN and roznica >= -MAX_SPADEK
end

local function unik()
	local ch, hum = zywy()
	if not ch then return end
	local teraz = os.clock()
	if teraz < unikGotowy or hum.Sit then return end
	if hum.FloorMaterial == Enum.Material.Air then return end -- nie w powietrzu

	local root = hum.RootPart
	-- kierunek: S = do tyłu, sam A/D = w bok, inaczej do przodu
	local s = kierunek:GetState()
	local cf = root.CFrame
	local przod = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
	local prawo = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z).Unit
	local dir = przod
	local anim = "Przewrot"
	if s.Y < -0.3 then dir = -przod; anim = "PrzewrotTyl"
	elseif math.abs(s.X) > 0.3 and math.abs(s.Y) < 0.3 then
		dir = prawo * math.sign(s.X)
		anim = s.X > 0 and "PrzewrotPrawo" or "PrzewrotLewo"
	end
	-- teren za stromy / skała tuż obok: przewrotu nie ma (i odnowienie się nie zużywa)
	if not plasko(ch, hum, dir, 3) then return end

	unikGotowy = teraz + K.UNIK_ODNOWIENIE
	player:SetAttribute("UnikGotowyO", unikGotowy) -- dla paska (lokalnie)
	unikDo = teraz + K.UNIK_CZAS
	koniecCiosu = 0
	kolejka = false
	ch:SetAttribute("MnoznikRuchu", nil)

	unikEv:FireServer()
	ch:SetAttribute("Unik", true)
	zagraj(anim, K.UNIK_CZAS + 0.07)

	local att = Instance.new("Attachment")
	att.Name = "UnikAtt"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.ForceLimitsEnabled = true
	lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	lv.MaxAxesForce = Vector3.new(1e6, 0, 1e6)
	local predkosc = K.UNIK_DYSTANS / K.UNIK_CZAS
	lv.VectorVelocity = dir * predkosc
	lv.Parent = root

	-- wyhamuj odskok i nie zostawiaj prędkości w górę (to ona wyrzucała postać w powietrze)
	local function wyhamuj()
		if root.Parent then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X * 0.2, math.min(v.Y, 0), v.Z * 0.2)
		end
	end

	-- w trakcie: przed skałą, stromizną albo krawędzią przewrót się urywa
	local pilnuj
	pilnuj = RunService.Heartbeat:Connect(function(dt)
		if not lv.Parent or not root.Parent then pilnuj:Disconnect() return end
		local v = root.AssemblyLinearVelocity
		if v.Y > 2 then root.AssemblyLinearVelocity = Vector3.new(v.X, 2, v.Z) end
		if not plasko(ch, hum, dir, predkosc * dt + 1.5) then
			pilnuj:Disconnect()
			lv:Destroy()
			wyhamuj()
		end
	end)

	task.delay(K.UNIK_CZAS, function()
		pilnuj:Disconnect()
		local jeszcze = lv.Parent ~= nil
		lv:Destroy()
		att:Destroy()
		if ch.Parent then ch:SetAttribute("Unik", nil) end
		if jeszcze then wyhamuj() end
	end)
end

akcjaUnik.Pressed:Connect(unik)

---------------------------------------------------------------- nowa postać
local function nowaPostac(ch)
	sciezki = {}
	krok, koniecCiosu, kolejka, unikDo = 0, 0, false, 0
	-- załaduj animacje od razu, żeby pierwszy cios nie miał opóźnienia
	local hum = ch:WaitForChild("Humanoid")
	hum:WaitForChild("Animator")
	for nazwa in K.ANIMACJE do
		local a = animacja(nazwa)
		if a then
			local tr = hum.Animator:LoadAnimation(a)
			tr.Priority = Enum.AnimationPriority.Action
			tr.Looped = false
			sciezki[nazwa] = tr
		end
	end
end
player.CharacterAdded:Connect(nowaPostac)
if player.Character then task.spawn(nowaPostac, player.Character) end
