-- Mapa lokacji: Tab (pad: krzyżak w górę, telefon: przycisk "Mapa") otwiera kwadratowe okno po prawej.
-- Lokacje: ReplicatedStorage.MapyLokacji (atrybuty Obraz, Tytul, Srodek, Rozmiar, StrefaPromien;
-- na folderze Domyslna). Obraz to zdjęcie terenu z góry: północ (-Z) u góry, +X w prawo.
-- Znaczniki: gracz (strzałka), inni gracze, żywe potwory (tag "Wrog") i ważne miejsca
-- z ReplicatedStorage.ZnacznikiMapy (zbiera je MapaSerwer, bo dalekie obiekty są poza streamingiem).
-- Kółko myszy / szczypanie / przyciski +/- = zoom, przeciąganie = przesuwanie, przycisk "Ty" = wróć do gracza.
-- Najechanie (albo dotknięcie) znacznika pokazuje jego nazwę.
-- Przy wejściu do nowej lokacji na górze ekranu pojawia się jej nazwa.
-- Okno: przeciągnij za pasek tytułu = przesuń, róg w prawym dole = wielkość, 2× klik w pasek = domyślnie.
-- Układ okna zapisuje MapaSerwer (RemoteEvent MapaUklad, atrybut gracza MapaUklad).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local gui = script.Parent
local win = gui:WaitForChild("Window")
local skala = win:WaitForChild("UIScale")
local pole = win:WaitForChild("Pole")
local obraz = pole:WaitForChild("Obraz")
local znaczniki = pole:WaitForChild("Znaczniki")
local tytul = win:WaitForChild("Tytul")
local mapy = RS:WaitForChild("MapyLokacji")
local miejsca = RS:WaitForChild("ZnacznikiMapy")
local akcjaMapa = RS:WaitForChild("MapaInput"):WaitForChild("Mapa")
local ukladEv = RS:WaitForChild("MapaUklad")

---------------------------------------------------------------- ustawienia
local ZOOM_MIN, ZOOM_MAX = 1, 6
local ZOOM_KROK = 1.25            -- mnożnik na jeden ruch kółka / klik przycisku
local ODSWIEZANIE = 1 / 20        -- znaczniki przy otwartej mapie
local SPRAWDZ_LOKACJE = 0.25      -- jak często sprawdzać, w której lokacji jest gracz
local PROMIEN_PODPOWIEDZI = 12    -- px od znacznika, w którym pokazuje się jego nazwa

local ZLOTY = Color3.fromRGB(240, 212, 150)
local CIEMNY = Color3.fromRGB(20, 12, 6)
local CZCIONKA = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local KOLOR_WROG = Color3.fromRGB(230, 50, 45)
local KOLOR_GRACZ = Color3.fromRGB(90, 220, 110)

-- wygląd znaczników miejsc według atrybutu Typ (nieznany typ = "Miejsce")
local WYGLAD = {
	Skrzynia = { kolor = Color3.fromRGB(176, 118, 52), ksztalt = "kwadrat", opis = "Skrzynia" },
	Skrytka = { kolor = Color3.fromRGB(80, 140, 230), ksztalt = "kwadrat", opis = "Skrytka" },
	Teleport = { kolor = Color3.fromRGB(120, 210, 255), ksztalt = "romb", opis = "Teleport" },
	NPC = { kolor = Color3.fromRGB(235, 200, 110), ksztalt = "kolo", opis = "NPC" },
	Miejsce = { kolor = Color3.fromRGB(235, 235, 235), ksztalt = "kolo", opis = "Miejsce" },
}
local KOLEJNOSC_LEGENDY = { "Skrzynia", "Skrytka", "Teleport", "NPC", "Miejsce" }

---------------------------------------------------------------- układ okna
-- Tab domyślnie pokazuje listę graczy Robloxa – wyłączamy ją, Tab otwiera mapę
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end) then break end
		task.wait(0.5)
	end
end)

-- pole mapy wewnątrz ramki (atrybuty Wnetrze* na oknie)
local function ustawPole()
	pole.Position = UDim2.fromScale(win:GetAttribute("WnetrzeX") or 0.06, win:GetAttribute("WnetrzeY") or 0.06)
	pole.Size = UDim2.fromScale(win:GetAttribute("WnetrzeW") or 0.88, win:GetAttribute("WnetrzeH") or 0.88)
end
ustawPole()
win.AttributeChanged:Connect(ustawPole)

-- położenie i wielkość okna jako ułamki ekranu (pasują do każdej rozdzielczości):
-- x, y = lewy górny róg, s = wysokość okna / wysokość ekranu; bez x, y = domyślnie po prawej
local ROZMIAR_MIN, ROZMIAR_MAX, ROZMIAR_DOMYSLNY = 0.25, 0.95, 0.5
local uklad = { s = ROZMIAR_DOMYSLNY }
local ukladZmieniony = false -- gracz już coś przestawił: zapis z serwera go nie nadpisuje

local function wczytajUklad()
	if ukladZmieniony then return false end
	local ok, dane = pcall(function() return HttpService:JSONDecode(player:GetAttribute("MapaUklad") or "") end)
	if not (ok and type(dane) == "table" and type(dane.s) == "number") then return false end
	uklad = {
		s = dane.s,
		x = type(dane.x) == "number" and dane.x or nil,
		y = type(dane.y) == "number" and dane.y or nil,
	}
	return true
end

win.AnchorPoint = Vector2.zero
local function zastosujUklad()
	local ekran = gui.AbsoluteSize
	if ekran.X <= 0 or ekran.Y <= 0 then return end
	uklad.s = math.clamp(uklad.s or ROZMIAR_DOMYSLNY, ROZMIAR_MIN, ROZMIAR_MAX)
	skala.Scale = ekran.Y * uklad.s / win.Size.Y.Offset
	local w, h = win.Size.X.Offset * skala.Scale, win.Size.Y.Offset * skala.Scale
	local x = uklad.x or (1 - (20 + w) / ekran.X)
	local y = uklad.y or (0.5 - h / 2 / ekran.Y)
	-- całe okno zostaje na ekranie
	x = math.clamp(x, 0, math.max(0, 1 - w / ekran.X))
	y = math.clamp(y, 0, math.max(0, 1 - h / ekran.Y))
	if uklad.x then uklad.x, uklad.y = x, y end
	win.Position = UDim2.fromScale(x, y)
end
wczytajUklad()
zastosujUklad()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(zastosujUklad)
-- zapis z serwera może przyjść chwilę po wejściu do gry
player:GetAttributeChangedSignal("MapaUklad"):Connect(function()
	if wczytajUklad() then zastosujUklad() end
end)

pole.ClipsDescendants = true
tytul.Visible = true

-- obraz i znaczniki w ramce "Widok", którą powiększamy i przesuwamy (zoom)
local widok = Instance.new("Frame")
widok.Name = "Widok"
widok.BackgroundTransparency = 1
widok.Size = UDim2.fromScale(1, 1)
widok.ZIndex = 1
widok.Parent = pole
obraz.Parent = widok
znaczniki.Parent = widok

local function etykieta(nazwa, rozmiarTekstu, rodzic)
	local t = Instance.new("TextLabel")
	t.Name = nazwa
	t.BackgroundTransparency = 1
	t.FontFace = CZCIONKA
	t.TextSize = rozmiarTekstu
	t.TextColor3 = ZLOTY
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Color = CIEMNY
	s.Parent = t
	t.Parent = rodzic
	return t
end

local brakObrazu = etykieta("BrakObrazu", 14, pole)
brakObrazu.Size = UDim2.fromScale(1, 1)
brakObrazu.Text = "Brak obrazu mapy"
brakObrazu.TextTransparency = 0.4
brakObrazu.ZIndex = 1

-- przezroczysty przycisk nad mapą: łapie przeciąganie, kółko i dotyk.
-- Dzięki temu, że to przycisk, LPM na mapie nie zadaje ciosu (WalkaKlient sprawdza nadInterfejsem).
local sterowanie = Instance.new("TextButton")
sterowanie.Name = "Sterowanie"
sterowanie.Text = ""
sterowanie.BackgroundTransparency = 1
sterowanie.AutoButtonColor = false
sterowanie.Size = UDim2.fromScale(1, 1)
sterowanie.ZIndex = 9
sterowanie.Parent = pole

local podpowiedz = etykieta("Podpowiedz", 13, pole)
podpowiedz.AnchorPoint = Vector2.new(0.5, 0)
podpowiedz.Position = UDim2.new(0.5, 0, 0, 6)
podpowiedz.Size = UDim2.new(1, -12, 0, 18)
podpowiedz.ZIndex = 10
podpowiedz.Visible = false

-- przyciski w prawym dolnym rogu: +, -, wróć do gracza
local przyciski = Instance.new("Frame")
przyciski.Name = "Przyciski"
przyciski.AnchorPoint = Vector2.new(1, 1)
przyciski.Position = UDim2.new(1, -6, 1, -6)
przyciski.Size = UDim2.fromOffset(26, 26 * 3 + 4 * 2)
przyciski.BackgroundTransparency = 1
przyciski.ZIndex = 11
przyciski.Parent = pole
local lista = Instance.new("UIListLayout")
lista.Padding = UDim.new(0, 4)
lista.SortOrder = Enum.SortOrder.LayoutOrder
lista.Parent = przyciski

local function przycisk(nazwa, tekst, kolejnosc)
	local b = Instance.new("TextButton")
	b.Name = nazwa
	b.LayoutOrder = kolejnosc
	b.Size = UDim2.fromOffset(26, 26)
	b.BackgroundColor3 = Color3.fromRGB(28, 22, 16)
	b.BackgroundTransparency = 0.15
	b.AutoButtonColor = true
	b.FontFace = CZCIONKA
	b.Text = tekst
	b.TextSize = 16
	b.TextColor3 = ZLOTY
	b.ZIndex = 11
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.fromRGB(120, 110, 80)
	s.Thickness = 1.5
	s.Parent = b
	b.Parent = przyciski
	return b
end
-- pasek tytułu = uchwyt do przesuwania okna
local uchwyt = Instance.new("TextButton")
uchwyt.Name = "Uchwyt"
uchwyt.Text = ""
uchwyt.BackgroundTransparency = 1
uchwyt.AutoButtonColor = false
uchwyt.Position = UDim2.new(0, 0, 0, -8)
uchwyt.Size = UDim2.new(0.88, 0, 0.06, 8) -- bez prawego rogu, tam jest przycisk zamknięcia
uchwyt.ZIndex = 8
uchwyt.BackgroundColor3 = ZLOTY
uchwyt.Parent = win
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = uchwyt
end

-- widoczna ikonka "przesuń" po lewej stronie paska
local ikonaPrzesun = Instance.new("TextLabel")
ikonaPrzesun.Name = "IkonaPrzesun"
ikonaPrzesun.BackgroundTransparency = 1
ikonaPrzesun.AnchorPoint = Vector2.new(0, 0.5)
ikonaPrzesun.Position = UDim2.new(0, 14, 0.5, 4)
ikonaPrzesun.Size = UDim2.fromOffset(20, 20)
ikonaPrzesun.Text = "✥"
ikonaPrzesun.TextSize = 20
ikonaPrzesun.TextColor3 = ZLOTY
ikonaPrzesun.TextTransparency = 0.15
ikonaPrzesun.ZIndex = 9
ikonaPrzesun.Parent = uchwyt
do
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Color = CIEMNY
	s.Parent = ikonaPrzesun
end

-- róg do zmiany wielkości okna (prawy dół)
local rog = Instance.new("TextButton")
rog.Name = "ZmianaRozmiaru"
rog.AnchorPoint = Vector2.new(1, 1)
rog.Position = UDim2.new(1, -4, 1, -4)
rog.Size = UDim2.fromOffset(26, 26)
rog.BackgroundColor3 = Color3.fromRGB(28, 22, 16)
rog.BackgroundTransparency = 0.1
rog.AutoButtonColor = false
rog.Text = "◢"
rog.TextSize = 18
rog.TextColor3 = ZLOTY
rog.ZIndex = 12
rog.Parent = win
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = rog
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = ZLOTY
	s.Thickness = 1.5
	s.Transparency = 0.3
	s.Parent = rog
end

-- podpowiedź nad paskiem / rogiem po najechaniu myszą + kursor systemowy
local podpowiedzOkna = Instance.new("TextLabel")
podpowiedzOkna.Name = "PodpowiedzOkna"
podpowiedzOkna.BackgroundColor3 = Color3.fromRGB(20, 16, 12)
podpowiedzOkna.BackgroundTransparency = 0.15
podpowiedzOkna.AutomaticSize = Enum.AutomaticSize.X
podpowiedzOkna.Size = UDim2.fromOffset(0, 20)
podpowiedzOkna.FontFace = CZCIONKA
podpowiedzOkna.TextSize = 12
podpowiedzOkna.TextColor3 = ZLOTY
podpowiedzOkna.ZIndex = 30
podpowiedzOkna.Visible = false
podpowiedzOkna.Parent = win
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 4)
	c.Parent = podpowiedzOkna
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	p.Parent = podpowiedzOkna
end

local najechane = nil -- "przesun" / "rozmiar" / nil
local kursorPrzed = nil
local function ustawKursor(tryb)
	local ikona = tryb == "przesun" and "rbxasset://SystemCursors/SizeAll"
		or tryb == "rozmiar" and "rbxasset://SystemCursors/SizeNWSE" or nil
	if ikona then
		if kursorPrzed == nil then kursorPrzed = UIS.MouseIcon end
		UIS.MouseIcon = ikona
	elseif kursorPrzed ~= nil then
		UIS.MouseIcon = kursorPrzed
		kursorPrzed = nil
	end
end
local function podswietl(tryb)
	uchwyt.BackgroundTransparency = tryb == "przesun" and 0.85 or 1
	ikonaPrzesun.TextTransparency = tryb == "przesun" and 0 or 0.15
	rog.BackgroundColor3 = tryb == "rozmiar" and Color3.fromRGB(70, 56, 34) or Color3.fromRGB(28, 22, 16)
	if tryb == "przesun" then
		podpowiedzOkna.Text = "Przeciągnij: przesuń okno · 2× klik: domyślnie"
		podpowiedzOkna.AnchorPoint = Vector2.new(0, 1)
		podpowiedzOkna.Position = UDim2.new(0, 10, 0, -10)
	elseif tryb == "rozmiar" then
		podpowiedzOkna.Text = "Przeciągnij: zmień wielkość"
		podpowiedzOkna.AnchorPoint = Vector2.new(1, 0)
		podpowiedzOkna.Position = UDim2.new(1, 0, 1, 6)
	end
	podpowiedzOkna.Visible = tryb ~= nil
	ustawKursor(tryb)
end

local przyciskPlus = przycisk("Plus", "+", 1)
local przyciskMinus = przycisk("Minus", "−", 2)
local przyciskGracz = przycisk("DoGracza", "Ty", 3)
przyciskGracz.TextSize = 12

-- legenda w lewym dolnym rogu
local legenda = Instance.new("Frame")
legenda.Name = "Legenda"
legenda.AnchorPoint = Vector2.new(0, 1)
legenda.Position = UDim2.new(0, 6, 1, -6)
legenda.AutomaticSize = Enum.AutomaticSize.XY
legenda.Size = UDim2.fromOffset(0, 0)
legenda.BackgroundColor3 = Color3.fromRGB(20, 16, 12)
legenda.BackgroundTransparency = 0.3
legenda.ZIndex = 10
legenda.Parent = pole
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = legenda
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	p.PaddingTop, p.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	p.Parent = legenda
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 2)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = legenda
end

-- nazwa lokacji na środku u góry ekranu przy wejściu do niej
local napisLokacji = etykieta("NazwaLokacji", 34, gui)
napisLokacji.AnchorPoint = Vector2.new(0.5, 0)
napisLokacji.Position = UDim2.fromScale(0.5, 0.13)
napisLokacji.Size = UDim2.fromOffset(600, 48)
napisLokacji.TextTransparency = 1
napisLokacji.ZIndex = 20
local obrysNapisu = napisLokacji:FindFirstChildOfClass("UIStroke")
obrysNapisu.Thickness = 2
obrysNapisu.Transparency = 1

-- przycisk "Mapa" na ekranie dotykowym (Tab tam nie ma)
local przyciskMapa = Instance.new("TextButton")
przyciskMapa.Name = "PrzyciskMapa"
przyciskMapa.AnchorPoint = Vector2.new(1, 0)
przyciskMapa.Position = UDim2.new(1, -12, 0, 64)
przyciskMapa.Size = UDim2.fromOffset(64, 30)
przyciskMapa.BackgroundColor3 = Color3.fromRGB(28, 22, 16)
przyciskMapa.BackgroundTransparency = 0.15
przyciskMapa.FontFace = CZCIONKA
przyciskMapa.Text = "Mapa"
przyciskMapa.TextSize = 15
przyciskMapa.TextColor3 = ZLOTY
przyciskMapa.ZIndex = 20
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = przyciskMapa
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.fromRGB(120, 110, 80)
	s.Thickness = 1.5
	s.Parent = przyciskMapa
end
przyciskMapa.Parent = gui
local function pokazPrzyciskMapa()
	przyciskMapa.Visible = UIS.PreferredInput == Enum.PreferredInput.Touch
end
UIS:GetPropertyChangedSignal("PreferredInput"):Connect(pokazPrzyciskMapa)
pokazPrzyciskMapa()

---------------------------------------------------------------- lokacje
local function lokacja(pos)
	local najlepsza = nil
	for _, m in ipairs(mapy:GetChildren()) do
		local s, r = m:GetAttribute("Srodek"), m:GetAttribute("StrefaPromien")
		if typeof(s) == "Vector3" and typeof(r) == "number" then
			if Vector3.new(pos.X - s.X, 0, pos.Z - s.Z).Magnitude <= r then najlepsza = m end
		end
	end
	return najlepsza or mapy:FindFirstChild(mapy:GetAttribute("Domyslna") or "")
end

local aktualna = nil
local function naMape(m, pos)
	local s, size = m:GetAttribute("Srodek"), m:GetAttribute("Rozmiar")
	return (pos.X - s.X) / size + 0.5, (pos.Z - s.Z) / size + 0.5
end
local function naMapie(u, v)
	return u >= 0 and u <= 1 and v >= 0 and v <= 1
end

---------------------------------------------------------------- znaczniki
local function nowyZnacznik(ksztalt, kolor, rozmiar, z)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(rozmiar, rozmiar)
	f.BackgroundColor3 = kolor
	f.BorderSizePixel = 0
	f.ZIndex = z
	if ksztalt == "kolo" then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	elseif ksztalt == "romb" then
		f.Rotation = 45
	end
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Color = CIEMNY
	s.Parent = f
	return f
end

local strzalka = Instance.new("TextLabel")
strzalka.Name = "Gracz"
strzalka.AnchorPoint = Vector2.new(0.5, 0.5)
strzalka.Size = UDim2.fromOffset(22, 22)
strzalka.BackgroundTransparency = 1
strzalka.Text = "▲"
strzalka.TextScaled = true
strzalka.TextColor3 = Color3.fromRGB(255, 230, 120)
strzalka.ZIndex = 8
local obr = Instance.new("UIStroke")
obr.Thickness = 2
obr.Color = CIEMNY
obr.Parent = strzalka
strzalka.Parent = znaczniki

-- [klucz] = { ramka = Frame, nazwa = string }; klucz: model wroga, gracz albo wpis z ZnacznikiMapy
local wrogowie, gracze, punkty = {}, {}, {}

local function znacznikDla(tabela, klucz, tworz)
	local z = tabela[klucz]
	if not z then
		z = { ramka = tworz() }
		z.ramka.Parent = znaczniki
		tabela[klucz] = z
	end
	return z
end

local function sprzatnij(tabela, widoczne)
	for klucz, z in pairs(tabela) do
		if not widoczne[klucz] then
			if typeof(klucz) == "Instance" and klucz.Parent then
				z.ramka.Visible = false
			else
				z.ramka:Destroy()
				tabela[klucz] = nil
			end
		end
	end
end

local function odswiezPunkty(m)
	local widoczne = {}
	for _, wpis in ipairs(miejsca:GetChildren()) do
		local pos = wpis:GetAttribute("Pozycja")
		if typeof(pos) == "Vector3" then
			local u, v = naMape(m, pos)
			if naMapie(u, v) then
				local typ = wpis:GetAttribute("Typ")
				local wyglad = WYGLAD[typ] or WYGLAD.Miejsce
				local z = znacznikDla(punkty, wpis, function()
					return nowyZnacznik(wyglad.ksztalt, wyglad.kolor, 11, 6)
				end)
				z.nazwa = wpis:GetAttribute("Nazwa") or wyglad.opis
				z.typ = WYGLAD[typ] and typ or "Miejsce"
				z.ramka.Position = UDim2.fromScale(u, v)
				z.ramka.Visible = true
				widoczne[wpis] = true
			end
		end
	end
	sprzatnij(punkty, widoczne)
end

local function odswiez()
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	local m = aktualna
	if not (root and m) then return end

	local u, v = naMape(m, root.Position)
	strzalka.Position = UDim2.fromScale(math.clamp(u, 0, 1), math.clamp(v, 0, 1))
	local look = root.CFrame.LookVector
	strzalka.Rotation = math.deg(math.atan2(look.X, -look.Z))

	local widoczni = {}
	for _, w in ipairs(CS:GetTagged("Wrog")) do
		if w.Parent and not w:GetAttribute("Martwa") then
			local ok, piv = pcall(function() return w:GetPivot().Position end)
			if ok then
				local a, b = naMape(m, piv)
				if naMapie(a, b) then
					local z = znacznikDla(wrogowie, w, function()
						return nowyZnacznik("kolo", KOLOR_WROG, 9, 7)
					end)
					z.nazwa = w:GetAttribute("Nazwa") or "Potwór"
					z.ramka.Position = UDim2.fromScale(a, b)
					z.ramka.Visible = true
					widoczni[w] = true
				end
			end
		end
	end
	sprzatnij(wrogowie, widoczni)

	local widoczniGracze = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r then
			local a, b = naMape(m, r.Position)
			if naMapie(a, b) then
				local z = znacznikDla(gracze, p, function()
					return nowyZnacznik("kolo", KOLOR_GRACZ, 9, 7)
				end)
				z.nazwa = p.DisplayName
				z.ramka.Position = UDim2.fromScale(a, b)
				z.ramka.Visible = true
				widoczniGracze[p] = true
			end
		end
	end
	sprzatnij(gracze, widoczniGracze)

	odswiezPunkty(m)
	return u, v
end

---------------------------------------------------------------- legenda
local function wierszLegendy(kolejnosc, tekst, tworzIkone)
	local w = Instance.new("Frame")
	w.Name = "Wiersz"
	w.LayoutOrder = kolejnosc
	w.BackgroundTransparency = 1
	w.Size = UDim2.fromOffset(0, 14)
	w.AutomaticSize = Enum.AutomaticSize.X
	w.ZIndex = 10
	local ikona = tworzIkone()
	ikona.Position = UDim2.fromOffset(6, 7)
	ikona.ZIndex = 10
	ikona.Parent = w
	local t = etykieta("Tekst", 11, w)
	t.Position = UDim2.fromOffset(16, 0)
	t.Size = UDim2.fromOffset(0, 14)
	t.AutomaticSize = Enum.AutomaticSize.X
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = tekst
	t.ZIndex = 10
	t:FindFirstChildOfClass("UIStroke").Thickness = 1
	w.Parent = legenda
end

local function zbudujLegende()
	for _, c in ipairs(legenda:GetChildren()) do
		if c.Name == "Wiersz" then c:Destroy() end
	end
	wierszLegendy(1, "Ty", function()
		local a = strzalka:Clone()
		a.Size = UDim2.fromOffset(12, 12)
		a.Rotation = 0
		return a
	end)
	wierszLegendy(2, "Potwór", function() return nowyZnacznik("kolo", KOLOR_WROG, 8, 10) end)
	if #Players:GetPlayers() > 1 then
		wierszLegendy(3, "Gracz", function() return nowyZnacznik("kolo", KOLOR_GRACZ, 8, 10) end)
	end
	-- tylko typy miejsc, które są na tej mapie
	local obecne = {}
	for _, z in pairs(punkty) do
		if z.ramka.Visible then obecne[z.typ] = true end
	end
	for i, typ in ipairs(KOLEJNOSC_LEGENDY) do
		if obecne[typ] then
			local wyglad = WYGLAD[typ]
			wierszLegendy(10 + i, wyglad.opis, function()
				return nowyZnacznik(wyglad.ksztalt, wyglad.kolor, 8, 10)
			end)
		end
	end
end

---------------------------------------------------------------- zoom i przesuwanie
local zoom, srodekU, srodekV = 1, 0.5, 0.5
local sledz = true -- widok podąża za graczem; przeciągnięcie wyłącza, przycisk "Ty" włącza

local function ustawWidok()
	zoom = math.clamp(zoom, ZOOM_MIN, ZOOM_MAX)
	local margines = 0.5 / zoom -- mapa zawsze wypełnia całe pole
	srodekU = math.clamp(srodekU, margines, 1 - margines)
	srodekV = math.clamp(srodekV, margines, 1 - margines)
	widok.Size = UDim2.fromScale(zoom, zoom)
	widok.Position = UDim2.fromScale(0.5 - srodekU * zoom, 0.5 - srodekV * zoom)
	przyciskGracz.Visible = not sledz and zoom > 1
	przyciskPlus.AutoButtonColor = zoom < ZOOM_MAX
	przyciskMinus.AutoButtonColor = zoom > ZOOM_MIN
end

-- InputObject.Position i AbsolutePosition liczą się od dołu górnego paska Robloxa,
-- a GetMouseLocation razem z nim – sprowadzamy wszystko do układu AbsolutePosition
local function naEkran(pozycja)
	return Vector2.new(pozycja.X, pozycja.Y)
end
local function myszka()
	return UIS:GetMouseLocation() - GuiService:GetGuiInset()
end

-- punkt (px na ekranie) zostaje pod kursorem; przy śledzeniu gracza zoom jest wokół gracza
local function zmienZoom(nowy, punkt)
	nowy = math.clamp(nowy, ZOOM_MIN, ZOOM_MAX)
	if punkt and not sledz then
		local rozm, poz = pole.AbsoluteSize, pole.AbsolutePosition
		local px, py = (punkt.X - poz.X) / rozm.X - 0.5, (punkt.Y - poz.Y) / rozm.Y - 0.5
		srodekU += px / zoom - px / nowy
		srodekV += py / zoom - py / nowy
	end
	zoom = nowy
	ustawWidok()
end

local function wrocDoGracza()
	sledz = true
	local u, v = odswiez()
	if u then srodekU, srodekV = u, v end
	ustawWidok()
end

przyciskPlus.Activated:Connect(function() zmienZoom(zoom * ZOOM_KROK) end)
przyciskMinus.Activated:Connect(function() zmienZoom(zoom / ZOOM_KROK) end)
przyciskGracz.Activated:Connect(wrocDoGracza)

sterowanie.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zmienZoom(zoom * ZOOM_KROK ^ input.Position.Z, myszka())
	end
end)

-- nazwa znacznika najbliższego punktowi na ekranie
local function znacznikPod(punkt)
	local najblizszy, odl = nil, PROMIEN_PODPOWIEDZI * skala.Scale
	for _, tabela in ipairs({ punkty, wrogowie, gracze }) do
		for _, z in pairs(tabela) do
			if z.ramka.Visible then
				local srodek = z.ramka.AbsolutePosition + z.ramka.AbsoluteSize / 2
				local d = (srodek - punkt).Magnitude
				if d < odl then najblizszy, odl = z, d end
			end
		end
	end
	return najblizszy
end

local function pokazPodpowiedz(punkt)
	local z = punkt and znacznikPod(punkt)
	podpowiedz.Visible = z ~= nil
	if z then podpowiedz.Text = z.nazwa or "" end
end

local przeciaganie = nil -- { input, start, u, v, ruszone }
local szczypanie = nil -- zoom na początku szczypania

sterowanie.InputBegan:Connect(function(input)
	local t = input.UserInputType
	if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
	if szczypanie then return end
	przeciaganie = { input = input, start = naEkran(input.Position), u = srodekU, v = srodekV, ruszone = false }
end)

UIS.InputChanged:Connect(function(input)
	if not win.Visible then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement and not przeciaganie then
		local m = myszka()
		local poz, rozm = pole.AbsolutePosition, pole.AbsoluteSize
		local nad = m.X >= poz.X and m.Y >= poz.Y and m.X <= poz.X + rozm.X and m.Y <= poz.Y + rozm.Y
		pokazPodpowiedz(nad and m or nil)
		return
	end
	if not przeciaganie then return end
	if input == przeciaganie.input or input.UserInputType == Enum.UserInputType.MouseMovement then
		local d = naEkran(input.Position) - przeciaganie.start
		if not przeciaganie.ruszone and d.Magnitude < 4 then return end
		przeciaganie.ruszone = true
		sledz = false
		podpowiedz.Visible = false
		local rozm = pole.AbsoluteSize
		srodekU = przeciaganie.u - d.X / (rozm.X * zoom)
		srodekV = przeciaganie.v - d.Y / (rozm.Y * zoom)
		ustawWidok()
	end
end)

UIS.InputEnded:Connect(function(input)
	if not przeciaganie then return end
	if input == przeciaganie.input or input.UserInputType == Enum.UserInputType.MouseButton1 then
		-- krótkie dotknięcie bez przesuwania: pokaż nazwę znacznika pod palcem
		if not przeciaganie.ruszone and input.UserInputType == Enum.UserInputType.Touch then
			pokazPodpowiedz(przeciaganie.start)
		end
		przeciaganie = nil
	end
end)

-- przesuwanie i zmiana wielkości okna
local chwyt = nil -- { input, tryb, start, x, y, s }
local ostatnieKlikniecie = 0

local function zapiszUklad()
	ukladZmieniony = true
	ukladEv:FireServer({ x = uklad.x, y = uklad.y, s = uklad.s })
end

local function zacznijChwyt(tryb)
	return function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
		if tryb == "przesun" then
			local teraz = os.clock()
			if teraz - ostatnieKlikniecie < 0.5 then
				-- podwójne kliknięcie paska: domyślne miejsce i wielkość
				ostatnieKlikniecie = 0
				chwyt = nil
				uklad = { s = ROZMIAR_DOMYSLNY }
				zastosujUklad()
				zapiszUklad()
				return
			end
			ostatnieKlikniecie = teraz
		end
		chwyt = { input = input, tryb = tryb, start = naEkran(input.Position),
			x = win.Position.X.Scale, y = win.Position.Y.Scale, s = uklad.s, ruszone = false }
	end
end
uchwyt.InputBegan:Connect(zacznijChwyt("przesun"))
rog.InputBegan:Connect(zacznijChwyt("rozmiar"))
for tryb, przycisk in { przesun = uchwyt, rozmiar = rog } do
	przycisk.MouseEnter:Connect(function()
		najechane = tryb
		if not chwyt then podswietl(tryb) end
	end)
	przycisk.MouseLeave:Connect(function()
		if najechane == tryb then najechane = nil end
		if not chwyt then podswietl(nil) end
	end)
end

UIS.InputChanged:Connect(function(input)
	if not chwyt then return end
	if input ~= chwyt.input and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	local d = naEkran(input.Position) - chwyt.start
	local ekran = gui.AbsoluteSize
	chwyt.ruszone = chwyt.ruszone or d.Magnitude > 2
	if chwyt.tryb == "przesun" then
		uklad.x = chwyt.x + d.X / ekran.X
		uklad.y = chwyt.y + d.Y / ekran.Y
	else
		-- lewy górny róg stoi w miejscu, okno rośnie w stronę kursora
		uklad.x, uklad.y = chwyt.x, chwyt.y
		uklad.s = chwyt.s + ((d.X + d.Y) / 2) / ekran.Y
	end
	zastosujUklad()
end)

UIS.InputEnded:Connect(function(input)
	if not chwyt then return end
	if input == chwyt.input or input.UserInputType == Enum.UserInputType.MouseButton1 then
		local ruszone = chwyt.ruszone
		chwyt = nil
		podswietl(najechane)
		if ruszone then zapiszUklad() end
	end
end)

UIS.TouchPinch:Connect(function(pozycje, mnoznik, _, stan)
	if not win.Visible or #pozycje < 2 then return end
	local srodek = naEkran((pozycje[1] + pozycje[2]) / 2)
	if stan == Enum.UserInputState.Begin then
		local poz, rozm = pole.AbsolutePosition, pole.AbsoluteSize
		if srodek.X < poz.X or srodek.Y < poz.Y or srodek.X > poz.X + rozm.X or srodek.Y > poz.Y + rozm.Y then return end
		szczypanie = zoom
		przeciaganie = nil
	elseif stan == Enum.UserInputState.Change and szczypanie then
		zmienZoom(szczypanie * mnoznik, srodek)
	elseif szczypanie then
		szczypanie = nil
	end
end)

---------------------------------------------------------------- zmiana lokacji
local tokenNapisu = 0
local function pokazNapisLokacji(tekst)
	tokenNapisu += 1
	local moj = tokenNapisu
	napisLokacji.Text = tekst
	local wejscie = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(napisLokacji, wejscie, { TextTransparency = 0 }):Play()
	TweenService:Create(obrysNapisu, wejscie, { Transparency = 0.2 }):Play()
	task.delay(3, function()
		if moj ~= tokenNapisu then return end
		local wyjscie = TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(napisLokacji, wyjscie, { TextTransparency = 1 }):Play()
		TweenService:Create(obrysNapisu, wyjscie, { Transparency = 1 }):Play()
	end)
end

local function ustawLokacje(m)
	aktualna = m
	local obrazId = m:GetAttribute("Obraz") or ""
	obraz.Image = obrazId
	brakObrazu.Visible = obrazId == ""
	pole.BackgroundTransparency = obrazId == "" and 0.15 or 1
	tytul.Text = m:GetAttribute("Tytul") or m.Name
	podpowiedz.Visible = false
	zoom, sledz = 1, true
	ustawWidok()
	odswiez()
	zbudujLegende()
	pokazNapisLokacji(tytul.Text)
end

local function sprawdzLokacje()
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local m = lokacja(root.Position)
	if m and m ~= aktualna then ustawLokacje(m) end
end

miejsca.ChildAdded:Connect(function() if aktualna then odswiezPunkty(aktualna) zbudujLegende() end end)
miejsca.ChildRemoved:Connect(function() if aktualna then odswiezPunkty(aktualna) zbudujLegende() end end)
Players.PlayerAdded:Connect(function() task.defer(zbudujLegende) end)
Players.PlayerRemoving:Connect(function() task.defer(zbudujLegende) end)

---------------------------------------------------------------- otwieranie
local function ustawOtwarte(otwarte)
	win.Visible = otwarte
	przeciaganie, szczypanie, chwyt = nil, nil, nil
	najechane = nil
	podswietl(nil)
	podpowiedz.Visible = false
	if otwarte then
		sprawdzLokacje()
		wrocDoGracza()
	end
end

win:WaitForChild("Close").Activated:Connect(function() ustawOtwarte(false) end)
przyciskMapa.Activated:Connect(function() ustawOtwarte(not win.Visible) end)
akcjaMapa.Pressed:Connect(function() ustawOtwarte(not win.Visible) end)

local czasMapy, czasLokacji = 0, 0
RunService.RenderStepped:Connect(function(dt)
	czasLokacji += dt
	if czasLokacji >= SPRAWDZ_LOKACJE then
		czasLokacji = 0
		sprawdzLokacje()
	end
	if not win.Visible then return end
	czasMapy += dt
	if czasMapy < ODSWIEZANIE then return end
	czasMapy = 0
	local u, v = odswiez()
	if sledz and u then
		srodekU, srodekV = u, v
		ustawWidok()
	end
end)
