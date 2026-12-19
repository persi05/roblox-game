-- Interfejs walki: pasek HP / doświadczenia / poziomu, paski HP wrogów,
-- liczby obrażeń, czerwone pola ataków wrogów, napisy (awans, unik, +XP).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Walka = RS:WaitForChild("Walka")
local K = require(Walka:WaitForChild("Konfig"))
local efektEv = Walka:WaitForChild("EfektZdarzenie")
local input = Walka:WaitForChild("WalkaInput")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ZLOTY = Color3.fromRGB(226, 186, 92)
local CIEMNY = Color3.fromRGB(18, 16, 14)
local CZCIONKA = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local function nowy(klasa, wlasciwosci, dzieci)
	local o = Instance.new(klasa)
	for k, v in wlasciwosci do o[k] = v end
	for _, d in dzieci or {} do d.Parent = o end
	return o
end
local function zaokraglenie(px) return nowy("UICorner", { CornerRadius = UDim.new(0, px) }) end
local function obrys(kolor, grubosc, przezr)
	return nowy("UIStroke", { Color = kolor, Thickness = grubosc, Transparency = przezr or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

---------------------------------------------------------------- pasek postaci
local gui = nowy("ScreenGui", { Name = "PasekPostaci", ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 3, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

-- ukryj domyślny pasek zdrowia Robloxa (prawy górny róg) – mamy własny
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end) then break end
		task.wait(0.5)
	end
end)

-- grafiki: rama pasków HP/EXP i przycisk uniku (Q)
local GRAFIKA_PASKI = "rbxassetid://102844624244269" -- 1023x341, sloty: HP (124,101)-(901,179), EXP (128,202)-(898,267)
local GRAFIKA_Q = "rbxassetid://107204406030850"     -- 992x1023, wnętrze (206,225)-(801,788)
local PASKI_W, PASKI_H = 330, 110
local Q_W, Q_H = 55, 57

-- układ względem paska podręcznego (HotbarGui.Bar: 448 szer., środek slotów ok. 22 px nad dołem ekranu):
-- paski HP/EXP po lewej, Q po prawej, poziom na środku nad paskiem podręcznym
local HOTBAR_POL = 224
local SRODEK_SLOTOW = -34 -- środek widocznej części paska podręcznego
local panel = nowy("Frame", { Name = "Panel", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, nil)
panel.Parent = gui

local rama = nowy("ImageLabel", { Name = "RamaPaskow", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -HOTBAR_POL + 12, 1, SRODEK_SLOTOW),
	Size = UDim2.fromOffset(PASKI_W, PASKI_H), BackgroundTransparency = 1, Image = GRAFIKA_PASKI, ZIndex = 2 })
rama.Parent = panel

-- medalion poziomu (995x1023, ciemne wnętrze (161,168)-(832,803))
local odznaka = nowy("ImageLabel", { Name = "Poziom", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 4, 1, -66),
	Size = UDim2.fromOffset(46, 47), BackgroundTransparency = 1, Image = "rbxassetid://121301527666472", ZIndex = 3 })
odznaka.Parent = panel
local tekstPoziomu = nowy("TextLabel", { Position = UDim2.fromScale(161 / 995, 168 / 1023), Size = UDim2.fromScale(671 / 995, 635 / 1023),
	BackgroundTransparency = 1, Text = "1", FontFace = CZCIONKA, TextColor3 = ZLOTY, TextScaled = true, ZIndex = 4 },
	{ nowy("UITextSizeConstraint", { MaxTextSize = 17 }), nowy("UIPadding", { PaddingTop = UDim.new(0.12, 0), PaddingBottom = UDim.new(0.12, 0) }) })
tekstPoziomu.Parent = odznaka

-- faktura pasków (np. aksamit) – wpisz tu id wgranej tekstury, "" = bez faktury
local FAKTURA_PASKOW = ""

-- slot paska położony dokładnie na ciemnym polu grafiki (pozycje względne, skalują się z ramą)
local function pasek(nazwa, x0, y0, x1, y1, gradient, kolorOpoznienia)
	local naroznik = function() return nowy("UICorner", { CornerRadius = UDim.new(0, 3) }) end
	local tlo = nowy("Frame", { Name = nazwa, Position = UDim2.new(x0 / 1023, -1, y0 / 341, -1),
		Size = UDim2.new((x1 - x0) / 1023, 2, (y1 - y0) / 341, 2), BackgroundTransparency = 1,
		ClipsDescendants = true, ZIndex = 3 }, { naroznik() })
	local pozn = nowy("Frame", { Name = "Opoznienie", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 3,
		BackgroundColor3 = kolorOpoznienia or Color3.fromRGB(225, 185, 140), BackgroundTransparency = 0.45 }, { naroznik() })
	local wyp = nowy("Frame", { Name = "Wypelnienie", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 4,
		BackgroundColor3 = Color3.new(1, 1, 1) }, {
			naroznik(),
			nowy("UIGradient", { Color = gradient, Rotation = 90 }),
			-- ciemniejsza dolna krawędź (efekt wtopienia w ramę)
			nowy("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.45,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
	-- delikatny połysk u góry
	nowy("Frame", { Name = "Blask", Size = UDim2.new(1, -4, 0.3, 0), Position = UDim2.fromOffset(2, 1),
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 5 },
		{ naroznik(), nowy("UIGradient", { Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }) }) }).Parent = wyp
	if FAKTURA_PASKOW ~= "" then
		nowy("ImageLabel", { Name = "Faktura", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			Image = FAKTURA_PASKOW, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(48, 48),
			ImageTransparency = 0.35, ZIndex = 5 }, { naroznik() }).Parent = wyp
	end
	pozn.Parent = tlo
	wyp.Parent = tlo
	tlo.Parent = rama
	return tlo, wyp, pozn
end

-- głęboki karmazyn (HP) i matowe, przygaszone złoto (EXP)
local GRADIENT_HP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(168, 30, 36)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(138, 20, 28)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(88, 10, 16)),
})
local GRADIENT_XP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(226, 186, 112)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(196, 152, 82)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 100, 46)),
})

local hpTlo, hpWyp, hpPozn = pasek("HP", 124, 101, 901, 179, GRADIENT_HP)
local hpTekst = nowy("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
	FontFace = CZCIONKA, TextSize = 14, TextColor3 = Color3.fromRGB(240, 212, 150), ZIndex = 6 },
	{ nowy("UIStroke", { Thickness = 1.4, Color = Color3.fromRGB(30, 8, 6), Transparency = 0.15 }) })
hpTekst.Parent = hpTlo
local xpTlo, xpWyp = pasek("XP", 128, 202, 898, 267, GRADIENT_XP)
xpTlo.Opoznienie.Visible = false

-- przycisk uniku z grafiki; odliczanie = ciemna zasłona we wnętrzu ramki
local unikIkona = nowy("ImageLabel", { Name = "Unik", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, HOTBAR_POL + 2, 1, SRODEK_SLOTOW + 7),
	Size = UDim2.fromOffset(Q_W, Q_H), BackgroundTransparency = 1, Image = GRAFIKA_Q, ZIndex = 2 })
unikIkona.Parent = panel
local unikWnetrze = nowy("Frame", { Name = "Wnetrze", Position = UDim2.fromScale(206 / 992, 225 / 1023),
	Size = UDim2.fromScale(595 / 992, 563 / 1023), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 })
unikWnetrze.Parent = unikIkona
local unikCien = nowy("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0),
	BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 5 })
unikCien.Parent = unikWnetrze
-- litera "Q" jest w grafice; tekst pokazuje się tylko, gdy klawisz zostanie zmieniony na inny
local unikTekst = nowy("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 17, 14),
	BackgroundTransparency = 0, Text = "Q", FontFace = CZCIONKA, TextSize = 15, TextColor3 = ZLOTY, ZIndex = 4, Visible = false })
unikTekst.Parent = unikWnetrze
unikTekst:GetPropertyChangedSignal("Text"):Connect(function() unikTekst.Visible = unikTekst.Text ~= "Q" end)

gui.Parent = playerGui

local function etykietaKlawisza(akcja, domyslny)
	local b = akcja.PreferredBinding
	if b and b.KeyCode ~= Enum.KeyCode.None then
		local s = UIS:GetStringForKeyCode(b.KeyCode)
		if s ~= "" then return s end
		return b.KeyCode.Name:gsub("Button", "")
	end
	return domyslny
end
local akcjaUnik = input:WaitForChild("Unik")
local function odswiezKlawisz() unikTekst.Text = etykietaKlawisza(akcjaUnik, "Q") end
akcjaUnik:GetPropertyChangedSignal("PreferredBinding"):Connect(odswiezKlawisz)
odswiezKlawisz()

local ostatnieHP = nil
local function odswiezHP(hum)
	local max = math.max(hum.MaxHealth, 1)
	local p = math.clamp(hum.Health / max, 0, 1)
	hpWyp.Size = UDim2.fromScale(p, 1)
	hpTekst.Text = string.format("%d / %d", math.ceil(hum.Health), math.floor(max))
	-- jasny pasek "opadający" za HP po obrażeniach
	if ostatnieHP and p < ostatnieHP then
		task.delay(0.35, function()
			TweenService:Create(hpPozn, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(p, 1) }):Play()
		end)
	else
		hpPozn.Size = UDim2.fromScale(p, 1)
	end
	ostatnieHP = p
end

local function odswiezXP()
	local lvl = player:GetAttribute("Poziom") or 1
	local xp = player:GetAttribute("Doswiadczenie") or 0
	tekstPoziomu.Text = tostring(lvl)
	local p = lvl >= K.MAX_POZIOM and 1 or math.clamp(xp / K.xpNaPoziom(lvl), 0, 1)
	TweenService:Create(xpWyp, TweenInfo.new(0.3), { Size = UDim2.fromScale(p, 1) }):Play()
end
player:GetAttributeChangedSignal("Poziom"):Connect(odswiezXP)
player:GetAttributeChangedSignal("Doswiadczenie"):Connect(odswiezXP)
odswiezXP()

local function postac(ch)
	local hum = ch:WaitForChild("Humanoid")
	ostatnieHP = nil
	odswiezHP(hum)
	hum.HealthChanged:Connect(function() odswiezHP(hum) end)
	hum:GetPropertyChangedSignal("MaxHealth"):Connect(function() odswiezHP(hum) end)
end
player.CharacterAdded:Connect(postac)
if player.Character then task.spawn(postac, player.Character) end

RunService.RenderStepped:Connect(function()
	local gotowy = player:GetAttribute("UnikGotowyO") or 0
	local zostalo = gotowy - os.clock()
	unikCien.Size = UDim2.fromScale(1, math.clamp(zostalo / K.UNIK_ODNOWIENIE, 0, 1))
end)

-- na ekranie dotykowym: przyciski ataku i uniku (podłączone do tych samych akcji)
local dotykGui = nowy("ScreenGui", { Name = "WalkaDotyk", ResetOnSpawn = false, DisplayOrder = 2 })
local function przyciskDotyk(nazwa, tekst, pozycja, rozmiar)
	local b = nowy("TextButton", { Name = nazwa, AnchorPoint = Vector2.new(1, 1), Position = pozycja,
		Size = UDim2.fromOffset(rozmiar, rozmiar), BackgroundColor3 = CIEMNY, BackgroundTransparency = 0.25,
		Text = tekst, FontFace = CZCIONKA, TextSize = 16, TextColor3 = ZLOTY, AutoButtonColor = true },
		{ zaokraglenie(rozmiar // 2), obrys(ZLOTY, 2, 0.2) })
	b.Parent = dotykGui
	local bind = Instance.new("InputBinding")
	bind.Name = "Dotyk"
	bind.UIButton = b
	bind.Parent = input:WaitForChild(nazwa)
	return b
end
przyciskDotyk("Atak", "Atak", UDim2.new(1, -30, 1, -150), 84)
przyciskDotyk("Unik", "Unik", UDim2.new(1, -125, 1, -110), 60)
dotykGui.Parent = playerGui
local function trybDotyk()
	dotykGui.Enabled = UIS.PreferredInput == Enum.PreferredInput.Touch
end
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(trybDotyk)
trybDotyk()

---------------------------------------------------------------- paski HP wrogów
local maPasek = {}
local function pasekWroga(model)
	if maPasek[model] then return end
	maPasek[model] = true
	-- przy StreamingEnabled tag przychodzi zanim dotrą części modelu: poczekaj na nie
	local baza
	local start = os.clock()
	repeat
		baza = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
		if not baza then task.wait(0.2) end
	until baza or not model.Parent or os.clock() - start > 30
	if not baza or not model.Parent then maPasek[model] = nil return end
	local wys = model:GetExtentsSize().Y
	local bb = nowy("BillboardGui", { Name = "PasekWroga", Adornee = baza, Size = UDim2.fromOffset(150, 34),
		StudsOffsetWorldSpace = Vector3.new(0, wys + 1.5, 0), MaxDistance = 140, AlwaysOnTop = false,
		ResetOnSpawn = false })
	local nazwa = nowy("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1,
		FontFace = CZCIONKA, TextSize = 14, TextColor3 = Color3.fromRGB(255, 225, 200),
		Text = "" }, { nowy("UIStroke", { Thickness = 1.2, Transparency = 0.2 }) })
	nazwa.Parent = bb
	local tlo = nowy("Frame", { Position = UDim2.fromOffset(10, 19), Size = UDim2.new(1, -20, 0, 9),
		BackgroundColor3 = Color3.fromRGB(35, 10, 10), BackgroundTransparency = 0.1 },
		{ zaokraglenie(3), obrys(Color3.new(0, 0, 0), 1.5, 0.1) })
	tlo.Parent = bb
	local pozn = nowy("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 235, 190),
		BorderSizePixel = 0 }, { zaokraglenie(3) })
	pozn.Parent = tlo
	local wyp = nowy("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(205, 50, 40),
		BorderSizePixel = 0 }, { zaokraglenie(3) })
	wyp.Parent = tlo
	bb.Parent = playerGui

	local function odswiez()
		local max = math.max(model:GetAttribute("MaxHP") or 1, 1)
		local hp = model:GetAttribute("HP") or max
		local p = math.clamp(hp / max, 0, 1)
		nazwa.Text = string.format("%s  [%d]", model:GetAttribute("Nazwa") or model.Name, model:GetAttribute("PoziomWroga") or 1)
		if p < wyp.Size.X.Scale then
			wyp.Size = UDim2.fromScale(p, 1)
			task.delay(0.3, function()
				TweenService:Create(pozn, TweenInfo.new(0.35), { Size = UDim2.fromScale(p, 1) }):Play()
			end)
		else
			wyp.Size = UDim2.fromScale(p, 1)
			pozn.Size = UDim2.fromScale(p, 1)
		end
		bb.Enabled = not model:GetAttribute("Martwa")
	end
	local polaczenia = {
		model:GetAttributeChangedSignal("HP"):Connect(odswiez),
		model:GetAttributeChangedSignal("MaxHP"):Connect(odswiez),
		model:GetAttributeChangedSignal("Martwa"):Connect(odswiez),
	}
	odswiez()
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			for _, c in polaczenia do c:Disconnect() end
			bb:Destroy()
			maPasek[model] = nil
		end
	end)
end
for _, m in CS:GetTagged("Wrog") do task.spawn(pasekWroga, m) end
CS:GetInstanceAddedSignal("Wrog"):Connect(pasekWroga)

---------------------------------------------------------------- napisy w świecie
local kotwice = Instance.new("Folder")
kotwice.Name = "WalkaEfekty"
kotwice.Parent = workspace

local function napis(pozycja, tekst, kolor, rozmiar, czas)
	czas = czas or 0.9
	local p = nowy("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.new(pozycja + Vector3.new((math.random() - 0.5) * 2.5, 0, (math.random() - 0.5) * 2.5)) })
	local bb = nowy("BillboardGui", { Size = UDim2.fromOffset(200, 60), AlwaysOnTop = false, MaxDistance = 200,
		LightInfluence = 0 })
	local t = nowy("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = tekst,
		FontFace = CZCIONKA, TextColor3 = kolor, TextSize = rozmiar, TextScaled = false },
		{ nowy("UIStroke", { Thickness = 2, Color = Color3.new(0, 0, 0), Transparency = 0.1 }) })
	t.Parent = bb
	bb.Parent = p
	p.Parent = kotwice
	-- "wyskok": szybko w górę i powiększenie, potem zanikanie
	local skala = nowy("UIScale", { Scale = 0.4 })
	skala.Parent = t
	TweenService:Create(skala, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(bb, TweenInfo.new(czas, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(czas * 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, czas * 0.6),
		{ TextTransparency = 1 }):Play()
	for _, s in t:GetChildren() do
		if s:IsA("UIStroke") then
			TweenService:Create(s, TweenInfo.new(czas * 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, czas * 0.6),
				{ Transparency = 1 }):Play()
		end
	end
	Debris:AddItem(p, czas + 0.1)
end

local function blysk(model)
	local h = nowy("Highlight", { FillColor = Color3.new(1, 1, 1), FillTransparency = 0.25,
		OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded, Adornee = model })
	h.Parent = kotwice
	TweenService:Create(h, TweenInfo.new(0.18), { FillTransparency = 1 }):Play()
	Debris:AddItem(h, 0.2)
end

---------------------------------------------------------------- czerwone pole ataku wroga
local rpZiemia = RaycastParams.new()
rpZiemia.FilterType = Enum.RaycastFilterType.Exclude
rpZiemia.RespectCanCollide = true

-- płaski trójkąt z dwóch WedgePartów (a, b, c na tej samej wysokości)
local function trojkat(a, b, c, wlasciwosci, rodzic)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local prawo = ac:Cross(ab).Unit
	local gora = bc:Cross(prawo).Unit
	local tyl = bc.Unit
	local wys = math.abs(ab:Dot(gora))
	for i, dane in { { (a + b) / 2, prawo, math.abs(ab:Dot(tyl)), tyl }, { (a + c) / 2, -prawo, math.abs(ac:Dot(tyl)), -tyl } } do
		local w = nowy("WedgePart", wlasciwosci)
		w.Size = Vector3.new(0.05, wys, dane[3])
		w.CFrame = CFrame.fromMatrix(dane[1], dane[2], gora, dane[4])
		w.Parent = rodzic
	end
end

-- wachlarz (wycinek koła) jako model: środek, kierunek, promień, kąt w stopniach
local function wachlarz(srodek, kierunek, promien, kat, wlasciwosci)
	local m = Instance.new("Model")
	local baza = math.atan2(kierunek.X, kierunek.Z)
	local polowa = math.rad(kat) / 2
	local n = math.max(4, math.ceil(kat / 8))
	local function punkt(i)
		local a = baza - polowa + (2 * polowa) * i / n
		return srodek + Vector3.new(math.sin(a), 0, math.cos(a)) * promien
	end
	for i = 0, n - 1 do
		trojkat(srodek, punkt(i), punkt(i + 1), wlasciwosci, m)
	end
	m.WorldPivot = CFrame.new(srodek)
	return m, punkt, n
end

local function strefa(pozycja, promien, czas, kierunek, kat)
	local y = pozycja.Y
	-- ziemia albo podłoga pod polem (bez postaci i wrogów)
	local pomin = { kotwice }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(pomin, p.Character) end end
	for _, w in CS:GetTagged("Wrog") do table.insert(pomin, w) end
	rpZiemia.FilterDescendantsInstances = pomin
	local hit = workspace:Raycast(pozycja + Vector3.new(0, 8, 0), Vector3.new(0, -30, 0), rpZiemia)
	if hit then y = hit.Position.Y end
	local kolor = Color3.fromRGB(230, 35, 25)

	if kierunek and kat then
		-- wycinek koła przed potworem: tło + wypełnienie rosnące od potwora do krawędzi
		-- wysokość: najwyższa podłoga pod wycinkiem (np. płyta spawnu), żeby pole nie chowało się pod nią
		local baza = math.atan2(kierunek.X, kierunek.Z)
		for _, a in { -0.5, 0, 0.5 } do
			for _, r in { 0.5, 0.9 } do
				local kat2 = baza + math.rad(kat) * a
				local pkt = pozycja + Vector3.new(math.sin(kat2), 0, math.cos(kat2)) * promien * r
				local h = workspace:Raycast(Vector3.new(pkt.X, y + 4, pkt.Z), Vector3.new(0, -10, 0), rpZiemia)
				if h and h.Position.Y > y and h.Position.Y < y + 3 then y = h.Position.Y end
			end
		end
		local srodek = Vector3.new(pozycja.X, y + 0.08, pozycja.Z)
		local wl = { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = kolor }
		wl.Transparency = 0.72
		local tlo, punkt, n = wachlarz(srodek, kierunek, promien, kat, wl)
		-- jasna krawędź łuku
		for i = 0, n - 1 do
			local a, b = punkt(i), punkt(i + 1)
			nowy("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
				Material = Enum.Material.Neon, Color = kolor, Transparency = 0.3,
				Size = Vector3.new(0.35, 0.06, (b - a).Magnitude + 0.1), CFrame = CFrame.lookAt((a + b) / 2, b) }).Parent = tlo
		end
		wl.Transparency = 0.45
		local wyp = wachlarz(srodek + Vector3.new(0, 0.02, 0), kierunek, promien, kat, wl)
		tlo.Parent = kotwice
		wyp:ScaleTo(0.05)
		wyp.Parent = kotwice
		local start = os.clock()
		local pol
		pol = RunService.RenderStepped:Connect(function()
			local p = math.clamp((os.clock() - start) / czas, 0.05, 1)
			if wyp.Parent then wyp:ScaleTo(p) end
			if p >= 1 then pol:Disconnect() end
		end)
		task.delay(czas, function()
			for _, mod in { tlo, wyp } do
				for _, cz in mod:GetChildren() do
					cz.Transparency = math.min(cz.Transparency, 0.25)
					TweenService:Create(cz, TweenInfo.new(0.25), { Transparency = 1 }):Play()
				end
				Debris:AddItem(mod, 0.3)
			end
		end)
		return
	end

	local cf = CFrame.new(pozycja.X, y + 0.08, pozycja.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local obwod = nowy("Part", { Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = kolor, Transparency = 0.7,
		Size = Vector3.new(0.05, promien * 2, promien * 2), CFrame = cf })
	local wnetrze = nowy("Part", { Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = kolor, Transparency = 0.45,
		Size = Vector3.new(0.07, 0.2, 0.2), CFrame = cf })
	obwod.Parent = kotwice
	wnetrze.Parent = kotwice
	-- wypełnia się do momentu uderzenia
	TweenService:Create(wnetrze, TweenInfo.new(czas, Enum.EasingStyle.Linear),
		{ Size = Vector3.new(0.07, promien * 2, promien * 2) }):Play()
	task.delay(czas, function()
		obwod.Transparency = 0.2
		TweenService:Create(obwod, TweenInfo.new(0.25), { Transparency = 1 }):Play()
		TweenService:Create(wnetrze, TweenInfo.new(0.25), { Transparency = 1 }):Play()
		Debris:AddItem(obwod, 0.3)
		Debris:AddItem(wnetrze, 0.3)
	end)
end

---------------------------------------------------------------- zielone pole własnego ciosu
-- WalkaKlient odpala to przy każdym ciosie: widać zasięg i szerokość ataku.
-- Pole jedzie razem z postacią, wypełnia się do chwili trafienia, potem błyska i znika.
local poleAtakuEv = Instance.new("BindableEvent")
poleAtakuEv.Name = "PoleAtakuGracza"
poleAtakuEv.Parent = script
local KOLOR_GRACZA = Color3.fromRGB(70, 230, 100)

poleAtakuEv.Event:Connect(function(promien, kat, czas)
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local pomin = { kotwice }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(pomin, p.Character) end end
	for _, w in CS:GetTagged("Wrog") do table.insert(pomin, w) end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	rp.FilterDescendantsInstances = pomin
	local function polozenie()
		local pos = root.Position
		local hit = workspace:Raycast(pos, Vector3.new(0, -20, 0), rp)
		local y = hit and hit.Position.Y or (pos.Y - 3)
		local look = root.CFrame.LookVector
		return CFrame.new(pos.X, y + 0.1, pos.Z) * CFrame.Angles(0, math.atan2(look.X, look.Z), 0)
	end

	-- budujemy wachlarz skierowany na +Z wokół (0,0,0) i przestawiamy go pod postać co klatkę
	local wl = { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = KOLOR_GRACZA, Transparency = 0.72 }
	local tlo, punkt, n = wachlarz(Vector3.zero, Vector3.zAxis, promien, kat, wl)
	for i = 0, n - 1 do
		local a, b = punkt(i), punkt(i + 1)
		nowy("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = KOLOR_GRACZA, Transparency = 0.3,
			Size = Vector3.new(0.35, 0.06, (b - a).Magnitude + 0.1), CFrame = CFrame.lookAt((a + b) / 2, b) }).Parent = tlo
	end
	wl.Transparency = 0.45
	local wyp = wachlarz(Vector3.new(0, 0.02, 0), Vector3.zAxis, promien, kat, wl)
	wyp.WorldPivot = CFrame.new()
	wyp:ScaleTo(0.05)
	local cf = polozenie()
	tlo:PivotTo(cf)
	wyp:PivotTo(cf)
	tlo.Parent = kotwice
	wyp.Parent = kotwice

	local start = os.clock()
	local POKAZ = 0.15 -- tyle zostaje po trafieniu, zanim zacznie znikać
	local krok
	krok = RunService.RenderStepped:Connect(function()
		if not (tlo.Parent and root.Parent) then krok:Disconnect() return end
		local t = os.clock() - start
		local c = polozenie()
		wyp:ScaleTo(math.clamp(t / math.max(czas, 0.01), 0.05, 1))
		wyp:PivotTo(c)
		tlo:PivotTo(c)
		if t >= czas + POKAZ then krok:Disconnect() end
	end)
	task.delay(czas, function()
		for _, mod in { tlo, wyp } do
			for _, cz in mod:GetChildren() do
				cz.Transparency = math.min(cz.Transparency, 0.25)
				TweenService:Create(cz, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, POKAZ),
					{ Transparency = 1 }):Play()
			end
			Debris:AddItem(mod, POKAZ + 0.35)
		end
	end)
end)

---------------------------------------------------------------- zdarzenia z serwera
efektEv.OnClientEvent:Connect(function(e)
	if e.typ == "trafienie" then
		if e.krytyk then
			napis(e.pozycja, tostring(e.ile) .. "!", Color3.fromRGB(255, 170, 40), 34, 1.0)
		else
			napis(e.pozycja, tostring(e.ile), Color3.fromRGB(255, 255, 255), 26)
		end
		if e.model then blysk(e.model) end
	elseif e.typ == "obrazeniaGracza" then
		napis(e.pozycja, "-" .. tostring(e.ile), Color3.fromRGB(255, 70, 60), e.gracz == player and 28 or 20)
	elseif e.typ == "unik" then
		napis(e.pozycja, "Unik!", Color3.fromRGB(200, 220, 255), 22)
	elseif e.typ == "strefa" then
		strefa(e.pozycja, e.promien, e.czas, e.kierunek, e.kat)
	elseif e.typ == "smierc" then
		if e.xp and e.xp > 0 then
			napis(e.pozycja + Vector3.new(0, 4, 0), "+" .. e.xp .. " XP", ZLOTY, 24, 1.4)
		end
	elseif e.typ == "awans" then
		if e.pozycja then
			napis(e.pozycja + Vector3.new(0, 9, 0), "Poziom " .. e.poziom .. "!", ZLOTY, e.gracz == player and 36 or 22, 2)
		end
		if e.gracz == player then
			local t = nowy("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3),
				Size = UDim2.fromOffset(600, 60), BackgroundTransparency = 1, Text = "AWANS!  Poziom " .. e.poziom,
				FontFace = CZCIONKA, TextSize = 40, TextColor3 = ZLOTY },
				{ nowy("UIStroke", { Thickness = 2.5, Transparency = 0.1 }) })
			t.Parent = gui
			TweenService:Create(t, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.8),
				{ TextTransparency = 1 }):Play()
			TweenService:Create(t.UIStroke, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.8),
				{ Transparency = 1 }):Play()
			Debris:AddItem(t, 2.5)
		end
	end
end)
