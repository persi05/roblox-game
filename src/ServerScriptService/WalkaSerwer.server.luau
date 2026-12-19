-- Walka, poziomy i wrogowie (serwer decyduje o wszystkim: trafienia, obrażenia, doświadczenie)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")

local Walka = RS:WaitForChild("Walka")
local K = require(Walka:WaitForChild("Konfig"))
local atakEv = Walka:WaitForChild("AtakZdarzenie")
local unikEv = Walka:WaitForChild("UnikZdarzenie")
local efektEv = Walka:WaitForChild("EfektZdarzenie")

local WROG_TAG = "Wrog"

---------------------------------------------------------------- zapis postępu
local store = nil
do
	local ok, ds = pcall(function() return DataStoreService:GetDataStore("PostepGraczy_v1") end)
	if ok then store = ds end
end

local function klucz(player) return "gracz_" .. player.UserId end
local zaladowani = {} -- [player] = true gdy dane się wczytały (nie nadpisujemy zapisu pustymi danymi)

local function wczytaj(player)
	local dane = nil
	if store then
		local ok, wynik = pcall(function() return store:GetAsync(klucz(player)) end)
		if ok then
			dane = wynik
			zaladowani[player] = true
		else
			warn("Walka: nie wczytano postępu (" .. tostring(wynik) .. ")")
		end
	end
	dane = type(dane) == "table" and dane or {}
	player:SetAttribute("Poziom", math.clamp(tonumber(dane.Poziom) or 1, 1, K.MAX_POZIOM))
	player:SetAttribute("Doswiadczenie", math.max(0, tonumber(dane.Doswiadczenie) or 0))
end

local function zapisz(player)
	if not (store and zaladowani[player]) then return end
	local dane = {
		Poziom = player:GetAttribute("Poziom") or 1,
		Doswiadczenie = player:GetAttribute("Doswiadczenie") or 0,
	}
	local ok, err = pcall(function()
		store:UpdateAsync(klucz(player), function() return dane end)
	end)
	if not ok then warn("Walka: nie zapisano postępu (" .. tostring(err) .. ")") end
end

---------------------------------------------------------------- pomocnicze
local function zyjacyHumanoid(character)
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and hum.RootPart then return hum end
	return nil
end

local function bronGracza(character)
	for _, t in character:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("TypPrzedmiotu") == "Bron" then return t end
	end
	return nil
end

local function obrazeniaBroni(tool)
	if not tool then return 0 end
	local o = tool:GetAttribute("Obrazenia")
	if type(o) == "number" then return o end
	return K.OBRAZENIA_RZADKOSC[tool:GetAttribute("Rzadkosc")] or K.OBRAZENIA_RZADKOSC.Zwykly
end

-- obrona z założonej zbroi: atrybut "Obrona" na przedmiotach oznaczonych Zalozony = true.
-- UWAGA: ekwipunek (EkwipunekKlient) trzyma zbroję tylko po stronie gracza, więc dopóki
-- nie ustawia atrybutu Zalozony na serwerze, obrona wynosi 0.
local function obronaGracza(player)
	local suma = 0
	local function zbierz(kontener)
		if not kontener then return end
		for _, t in kontener:GetChildren() do
			if t:IsA("Tool") and t:GetAttribute("Zalozony") == true then
				suma += tonumber(t:GetAttribute("Obrona")) or 0
			end
		end
	end
	zbierz(player:FindFirstChildOfClass("Backpack"))
	zbierz(player.Character)
	return suma
end

local function ustawStatystyki(player, uleczyc)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local lvl = player:GetAttribute("Poziom") or 1
	local maxHP = K.maxHP(lvl)
	local proc = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 1
	hum.MaxHealth = maxHP
	hum.Health = uleczyc and maxHP or math.min(maxHP, maxHP * proc)
end

local function dodajXP(player, ile)
	local lvl = player:GetAttribute("Poziom") or 1
	local xp = (player:GetAttribute("Doswiadczenie") or 0) + ile
	local awans = false
	while lvl < K.MAX_POZIOM and xp >= K.xpNaPoziom(lvl) do
		xp -= K.xpNaPoziom(lvl)
		lvl += 1
		awans = true
	end
	if lvl >= K.MAX_POZIOM then xp = 0 end
	player:SetAttribute("Poziom", lvl)
	player:SetAttribute("Doswiadczenie", xp)
	if awans then
		ustawStatystyki(player, true)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		efektEv:FireAllClients({ typ = "awans", gracz = player, poziom = lvl, pozycja = root and root.Position })
	end
end

---------------------------------------------------------------- wrogowie
local wrogDane = {} -- [model] = { typ, ustawienia, przypisani = {[player]=obrażenia}, zapisanePrzezr = {} }

local function ustawienieWroga(model, nazwa)
	local a = model:GetAttribute(nazwa)
	if a ~= nil then return a end
	local d = wrogDane[model]
	return d and d.ustawienia[nazwa]
end

local function srodekWroga(model)
	return (model.PrimaryPart and model.PrimaryPart.Position) or model:GetPivot().Position
end

local function promienWroga(model)
	local s = model:GetExtentsSize()
	return math.min(math.max(s.X, s.Z) / 2, 8)
end

local function ukryjWroga(model, ukryj)
	local d = wrogDane[model]
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if ukryj then
				d.przezr[p] = { p.Transparency, p.CanCollide, p.CanQuery }
				p.Transparency = 1
				p.CanCollide = false
				p.CanQuery = false
			elseif d.przezr[p] then
				p.Transparency, p.CanCollide, p.CanQuery = table.unpack(d.przezr[p])
			end
		elseif p:IsA("BillboardGui") then
			p.Enabled = not ukryj
		end
	end
	if not ukryj then d.przezr = {} end
end

local function smiercWroga(model)
	local d = wrogDane[model]
	model:SetAttribute("Martwa", true)
	-- doświadczenie dla każdego, kto zadał obrażenia
	local xp = ustawienieWroga(model, "XP") or 0
	for player in d.przypisani do
		if player.Parent then dodajXP(player, xp) end
	end
	efektEv:FireAllClients({ typ = "smierc", model = model, xp = xp, pozycja = srodekWroga(model) })
	d.przypisani = {}
	task.delay(2.2, function()
		if model.Parent and model:GetAttribute("Martwa") then ukryjWroga(model, true) end
	end)
	task.delay(ustawienieWroga(model, "Odrodzenie") or 30, function()
		if not model.Parent then return end
		model:SetAttribute("HP", ustawienieWroga(model, "MaxHP"))
		ukryjWroga(model, false)
		model:SetAttribute("Martwa", false)
	end)
end

local function zranWroga(model, ile, krytyk, player)
	local d = wrogDane[model]
	if not d or model:GetAttribute("Martwa") then return end
	local hp = (model:GetAttribute("HP") or 0) - ile
	model:SetAttribute("HP", math.max(0, hp))
	d.przypisani[player] = true
	efektEv:FireAllClients({ typ = "trafienie", model = model, ile = ile, krytyk = krytyk,
		pozycja = srodekWroga(model) + Vector3.new(0, model:GetExtentsSize().Y * 0.6, 0) })
	if hp <= 0 and player then model:SetAttribute("Zabojca", player.UserId) end -- dla sakiewki z łupem
	if hp <= 0 then smiercWroga(model) end
end

-- atak wroga: czerwony wycinek koła przed potworem, po chwili obrażenia dla graczy w nim
local function atakWroga(model)
	if model:GetAttribute("Martwa") then return end
	local baza = model.PrimaryPart
	if not baza then return end
	local przod = Vector3.new(baza.CFrame.LookVector.X, 0, baza.CFrame.LookVector.Z)
	przod = przod.Magnitude > 0.01 and przod.Unit or Vector3.zAxis
	local srodek = baza.Position
	local promien = ustawienieWroga(model, "StrefaZasieg") or 12
	local kat = ustawienieWroga(model, "StrefaKat") or 100
	local polowa = math.rad(kat) / 2
	local czas = ustawienieWroga(model, "Uderzenie") or 0.5
	efektEv:FireAllClients({ typ = "strefa", pozycja = srodek, kierunek = przod, promien = promien, kat = kat, czas = czas })
	task.delay(czas, function()
		if model:GetAttribute("Martwa") or not model.Parent then return end
		local teraz = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			local ch = player.Character
			local hum = zyjacyHumanoid(ch)
			if hum then
				local p = hum.RootPart.Position
				local wekt = Vector3.new(p.X - srodek.X, 0, p.Z - srodek.Z)
				local odl = wekt.Magnitude
				-- w wycinku: dostępnie blisko i pod kątem (+ zapas na szerokość postaci)
				local wKacie = odl < 2.5 or math.acos(math.clamp(wekt.Unit:Dot(przod), -1, 1)) <= polowa + math.atan2(1.5, odl)
				if odl <= promien + 1.5 and wKacie and math.abs(p.Y - srodek.Y) < 15 then
					if (ch:GetAttribute("NietykalnyDo") or 0) > teraz then
						efektEv:FireAllClients({ typ = "unik", pozycja = p + Vector3.new(0, 7, 0) })
					else
						local obr = ustawienieWroga(model, "Obrazenia") or 10
						obr = math.max(1, math.floor(obr - obronaGracza(player) + 0.5))
						hum:TakeDamage(obr)
						efektEv:FireAllClients({ typ = "obrazeniaGracza", gracz = player, ile = obr, pozycja = p + Vector3.new(0, 7, 0) })
					end
				end
			end
		end
	end)
end

local function zarejestrujWroga(model, typ)
	if wrogDane[model] then return end
	local ust = K.WROGOWIE[typ] or {}
	wrogDane[model] = { typ = typ, ustawienia = ust, przypisani = {}, przezr = {} }
	if model:GetAttribute("MaxHP") == nil then model:SetAttribute("MaxHP", ust.MaxHP or 100) end
	model:SetAttribute("HP", model:GetAttribute("MaxHP"))
	if model:GetAttribute("Nazwa") == nil then model:SetAttribute("Nazwa", ust.Nazwa or model.Name) end
	if model:GetAttribute("PoziomWroga") == nil then model:SetAttribute("PoziomWroga", ust.Poziom or 1) end
	model:SetAttribute("Martwa", false)
	CS:AddTag(model, WROG_TAG)
	-- AI ustawia atrybut Stan = "Atak" na początku każdego ataku
	model:GetAttributeChangedSignal("Stan"):Connect(function()
		if model:GetAttribute("Stan") ~= "Atak" then return end
		-- AI potrafi ustawić Stan dwa razy w jednej klatce ("" -> "Atak"); jeden atak = jedno pole
		local d = wrogDane[model]
		local teraz = os.clock()
		if d and d.ostatniAtak and teraz - d.ostatniAtak < 0.5 then return end
		if d then d.ostatniAtak = teraz end
		atakWroga(model)
	end)
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then wrogDane[model] = nil end
	end)
end

for typ in K.WROGOWIE do
	for _, m in CS:GetTagged(typ) do task.spawn(zarejestrujWroga, m, typ) end
	CS:GetInstanceAddedSignal(typ):Connect(function(m) zarejestrujWroga(m, typ) end)
end

---------------------------------------------------------------- atak gracza
local stanAtaku = {} -- [player] = { krok, koniec (os.clock), ostatni }

atakEv.OnServerEvent:Connect(function(player, krok)
	if type(krok) ~= "number" then return end
	local ch = player.Character
	local hum = zyjacyHumanoid(ch)
	if not hum then return end
	local bron = bronGracza(ch)
	if not bron then return end

	local teraz = os.clock()
	local s = stanAtaku[player] or { krok = 0, koniec = 0 }
	stanAtaku[player] = s
	-- poprzedni cios jeszcze trwa (mały zapas na opóźnienie sieci)
	if teraz < s.koniec - 0.12 then return end
	-- następny krok serii tylko w oknie combo, inaczej od początku
	local oczekiwany = (teraz - s.koniec <= K.COMBO_OKNO + 0.25) and (s.krok % #K.COMBO) + 1 or 1
	if krok ~= oczekiwany and krok ~= 1 then krok = oczekiwany end
	local dane = K.COMBO[krok]
	s.krok = krok
	s.koniec = teraz + dane.czas

	task.delay(dane.trafienie, function()
		hum = zyjacyHumanoid(ch)
		if not hum or bronGracza(ch) ~= bron then return end
		local root = hum.RootPart
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
		local lvl = player:GetAttribute("Poziom") or 1
		local baza = (K.obrazeniaPostaci(lvl) + obrazeniaBroni(bron)) * dane.mnoznik
		local cosKat = math.cos(math.rad(dane.kat / 2))
		for model in wrogDane do
			if model.Parent and not model:GetAttribute("Martwa") then
				local c = srodekWroga(model)
				local d = Vector3.new(c.X - root.Position.X, 0, c.Z - root.Position.Z)
				local odl = d.Magnitude
				local r = promienWroga(model)
				if odl - r <= dane.zasieg and math.abs(c.Y - root.Position.Y) < 20 then
					local wPrzod = odl < r + 1 or look:Dot(d.Unit) >= cosKat
					if wPrzod then
						local krytyk = math.random() < K.KRYTYK_SZANSA
						local ile = baza * (1 + (math.random() * 2 - 1) * K.ROZRZUT)
						if krytyk then ile *= K.KRYTYK_MNOZNIK end
						zranWroga(model, math.max(1, math.floor(ile + 0.5)), krytyk, player)
					end
				end
			end
		end
	end)
end)

---------------------------------------------------------------- unik
local ostatniUnik = {}
unikEv.OnServerEvent:Connect(function(player)
	local ch = player.Character
	if not zyjacyHumanoid(ch) then return end
	local teraz = os.clock()
	if ostatniUnik[player] and teraz - ostatniUnik[player] < K.UNIK_ODNOWIENIE - 0.15 then return end
	ostatniUnik[player] = teraz
	ch:SetAttribute("NietykalnyDo", workspace:GetServerTimeNow() + K.UNIK_NIETYKALNOSC + 0.1)
end)

---------------------------------------------------------------- gracze
local function ustawSkok(character)
	local animate = character:WaitForChild("Animate", 10)
	if not animate then return end
	local function ustaw(nazwa, id)
		local folder = animate:WaitForChild(nazwa, 5)
		if not folder then return end
		for _, a in folder:GetChildren() do
			if a:IsA("Animation") then a.AnimationId = id end
		end
	end
	ustaw("jump", K.ANIM_SKOK)
	ustaw("fall", K.ANIM_SPADANIE)
end

local function onCharacter(player, character)
	local hum = character:WaitForChild("Humanoid")
	if not player:GetAttribute("Poziom") then player:GetAttributeChangedSignal("Poziom"):Wait() end
	ustawStatystyki(player, true)
	task.spawn(ustawSkok, character)
	-- Roblox może nałożyć animacje awatara chwilę po spawnie: ustaw jeszcze raz po załadowaniu wyglądu
	task.delay(2, ustawSkok, character)
	hum.Died:Connect(function() stanAtaku[player] = nil end)
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(c) onCharacter(player, c) end)
	wczytaj(player)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
end)
for _, p in Players:GetPlayers() do
	task.spawn(function()
		p.CharacterAdded:Connect(function(c) onCharacter(p, c) end)
		wczytaj(p)
		if p.Character then onCharacter(p, p.Character) end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	zapisz(player)
	zaladowani[player] = nil
	stanAtaku[player] = nil
	ostatniUnik[player] = nil
end)

game:BindToClose(function()
	for _, p in Players:GetPlayers() do task.spawn(zapisz, p) end
	task.wait(2)
end)

-- zapis co 2 minuty
task.spawn(function()
	while true do
		task.wait(120)
		for _, p in Players:GetPlayers() do task.spawn(zapisz, p) end
	end
end)
