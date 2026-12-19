-- Sterowanie względem postaci (nie kamery):
--   W / strzałka w górę  = idź przed siebie
--   S / strzałka w dół   = cofaj się tyłem, wolniej, bez biegu (postać dalej patrzy do przodu)
--   A / D / strzałki      = obrót postaci (kamera płynnie podąża, patrz KameraController)
--   prawy przycisk myszy  = przytrzymaj i ruszaj myszą, żeby rozejrzeć się samą kamerą
--                           (2× PPM = kamera wraca za plecy; obrót robi KameraController)
--   lewy Ctrl             = włącz/wyłącz TRYB WALKI: kursor na środku, mysz (bez trzymania)
--                           obraca postać razem z kamerą, A/D = krok w bok zamiast obrotu
-- Klawisze: ReplicatedStorage.SterowanieInput.Kierunek (Priority 2000 + Sink, więc
-- domyślne sterowanie Robloxa ich nie dostaje). Skok (Spacja) i bieg (Shift) bez zmian.
-- Na ekranie dotykowym zostaje domyślne sterowanie Robloxa.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

-- ================== USTAWIENIA ==================
local TURN_SPEED = math.rad(150) -- szybkość obrotu A/D (stopnie na sekundę)
local BACK_SPEED = 10            -- prędkość cofania (chodzenie = 16, bieg = 30)
local DEADZONE = 0.15            -- martwa strefa gałki pada
-- ================================================

local player = Players.LocalPlayer
local inputContext = ReplicatedStorage:WaitForChild("SterowanieInput")
local action = inputContext:WaitForChild("Kierunek")
local obrotMysza = inputContext:WaitForChild("ObrotMysza")
local trybAkcja = inputContext:WaitForChild("TrybWalki")

local function isTouch()
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- obracanie myszą z przytrzymanym prawym przyciskiem (nie startuje nad oknami interfejsu)
local obracanie = false
local function nadInterfejsem()
	local m = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	for _, g in player.PlayerGui:GetGuiObjectsAtPosition(m.X, m.Y) do
		if g.Visible and (g:IsA("GuiButton") or (g.Active and g.BackgroundTransparency < 0.95)) then
			return true
		end
	end
	return false
end
local function zakonczObracanie()
	if not obracanie then return end
	obracanie = false
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	player:SetAttribute("ObrotMysza", false)
end
obrotMysza.Pressed:Connect(function()
	if isTouch() or nadInterfejsem() or player:GetAttribute("TrybWalki") then return end
	obracanie = true
	player:SetAttribute("ObrotMysza", true)
end)
obrotMysza.Released:Connect(zakonczObracanie)

-- tryb walki (Ctrl): napis na ekranie, żeby było widać, że jest włączony
local napisGui = Instance.new("ScreenGui")
napisGui.Name = "TrybWalkiNapis"
napisGui.ResetOnSpawn = false
napisGui.Enabled = false
local napis = Instance.new("TextLabel")
napis.AnchorPoint = Vector2.new(0.5, 1)
napis.Position = UDim2.new(0.5, 0, 1, -146)
napis.Size = UDim2.fromOffset(260, 22)
napis.BackgroundTransparency = 1
napis.Text = "TRYB WALKI  (Ctrl)"
napis.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
napis.TextSize = 15
napis.TextColor3 = Color3.fromRGB(235, 80, 60)
local obrysNapisu = Instance.new("UIStroke")
obrysNapisu.Thickness = 1.5
obrysNapisu.Transparency = 0.2
obrysNapisu.Parent = napis
napis.Parent = napisGui
napisGui.Parent = player:WaitForChild("PlayerGui")

-- okna, przy których potrzebny jest kursor: tryb walki się wtedy wstrzymuje,
-- a po zamknięciu okna sam wraca. Nowe okno = dopisz tu "NazwaScreenGui" = "NazwaRamki".
local OKNA_Z_KURSOREM = {
	InventoryGui = "Window",
	ChestGui = "Window",
	SkrytkaGui = "Window",
	MapaGui = "Window",
}
local playerGui = player:WaitForChild("PlayerGui")
local function oknoOtwarte()
	for gui, ramka in OKNA_Z_KURSOREM do
		local g = playerGui:FindFirstChild(gui)
		local r = g and g:FindFirstChild(ramka)
		if g and g:IsA("ScreenGui") and g.Enabled and r and r:IsA("GuiObject") and r.Visible then
			return true
		end
	end
	return false
end

local chceWalki = true -- czy gracz włączył tryb walki (Ctrl); od wejścia do gry włączony
local function zastosujTrybWalki()
	local wl = chceWalki and not isTouch() and not oknoOtwarte()
	if (player:GetAttribute("TrybWalki") == true) == wl then return end
	if wl then zakonczObracanie() end
	player:SetAttribute("TrybWalki", wl)
	napisGui.Enabled = wl
	UserInputService.MouseIconEnabled = not wl -- w trybie walki kursor ukryty
	if not wl then UserInputService.MouseBehavior = Enum.MouseBehavior.Default end
end
trybAkcja.Pressed:Connect(function()
	chceWalki = not chceWalki
	if chceWalki and isTouch() then chceWalki = false end
	zastosujTrybWalki()
end)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	if isTouch() then chceWalki = false end
	zastosujTrybWalki()
end)
RunService.Heartbeat:Connect(zastosujTrybWalki) -- łapie otwarcie/zamknięcie okien

-- nie da się stać na potworach (tag "Wrog"): zsuwamy postać na bok,
-- żeby nie kręciła się razem z nimi jak na karuzeli
local CollectionService = game:GetService("CollectionService")
local ZSUWANIE_PREDKOSC = 22
local promienPodloga = RaycastParams.new()
promienPodloga.FilterType = Enum.RaycastFilterType.Exclude
local function wrogPodNogami(character, root, hum)
	promienPodloga.FilterDescendantsInstances = { character }
	local zasieg = hum.HipHeight + root.Size.Y / 2 + 1.5
	local wynik = workspace:Raycast(root.Position, Vector3.new(0, -zasieg, 0), promienPodloga)
	local czesc = wynik and wynik.Instance
	while czesc and czesc ~= workspace do
		if CollectionService:HasTag(czesc, "Wrog") then return czesc end
		czesc = czesc.Parent
	end
	return nil
end

RunService:BindToRenderStep("SterowanieRuchem", Enum.RenderPriority.Input.Value + 1, function(dt)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not (hum and root) or hum.Health <= 0 then return end

	if isTouch() then
		hum.AutoRotate = true
		return
	end
	hum.AutoRotate = false

	local wrog = wrogPodNogami(character, root, hum)
	if wrog then
		local srodek = wrog:IsA("Model") and wrog:GetPivot().Position or wrog.Position
		local od = Vector3.new(root.Position.X - srodek.X, 0, root.Position.Z - srodek.Z)
		if od.Magnitude < 0.1 then od = -root.CFrame.LookVector * Vector3.new(1, 0, 1) end
		local v = root.AssemblyLinearVelocity
		local zsun = od.Unit * ZSUWANIE_PREDKOSC
		root.AssemblyLinearVelocity = Vector3.new(zsun.X, math.min(v.Y, 0), zsun.Z)
		hum:Move(Vector3.zero, false)
		return
	end

	-- tryb walki: kursor na środku; PPM: kursor stoi w miejscu (obrót robi KameraController)
	local walka = player:GetAttribute("TrybWalki") == true
	if walka then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	elseif obracanie then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	end

	-- w trakcie uniku ruchem steruje WalkaKlient
	if character:GetAttribute("Unik") then
		hum:Move(Vector3.zero, false)
		return
	end
	-- w trakcie ciosu postać zwalnia (atrybut ustawia WalkaKlient)
	local mnoznik = character:GetAttribute("MnoznikRuchu") or 1

	local state = action:GetState()
	local turn = math.abs(state.X) > DEADZONE and state.X or 0
	local forward = math.abs(state.Y) > DEADZONE and state.Y or 0

	-- tryb walki: A/D = krok w bok (obraca mysz)
	if walka then
		local cf = root.CFrame
		local przod = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		local prawo = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
		if przod.Magnitude < 1e-3 or (turn == 0 and forward == 0) then
			hum:Move(Vector3.zero, false)
			return
		end
		przod, prawo = przod.Unit, prawo.Unit
		local skala = 1
		if forward < 0 then skala = math.min(1, BACK_SPEED / math.max(hum.WalkSpeed, 0.01)) end
		local ruch = przod * forward + prawo * turn
		if ruch.Magnitude > 1 then ruch = ruch.Unit end
		hum:Move(ruch * skala * mnoznik, false)
		return
	end

	-- obrót A/D
	if turn ~= 0 and not hum.Sit then
		root.CFrame = root.CFrame * CFrame.Angles(0, -turn * TURN_SPEED * math.max(mnoznik, 0.5) * dt, 0)
	end

	-- ruch przod/tył wzdłuż kierunku postaci
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if forward == 0 or flat.Magnitude < 1e-3 then
		hum:Move(Vector3.zero, false)
		return
	end
	flat = flat.Unit
	if forward > 0 then
		hum:Move(flat * forward * mnoznik, false)
	else
		-- długość wektora skaluje prędkość Humanoida: cofanie zawsze ok. BACK_SPEED,
		-- niezależnie od tego, czy wciśnięty jest Shift
		local scale = math.min(1, BACK_SPEED / math.max(hum.WalkSpeed, 0.01))
		hum:Move(flat * forward * scale * mnoznik, false)
	end
end)
