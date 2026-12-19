-- Mapa lokacji pod klawiszem Tab: kwadratowe okno po prawej stronie ekranu.
-- Lokacje: ReplicatedStorage.MapyLokacji (Obraz, Srodek, Rozmiar, StrefaPromien).
-- Znaczniki: gracz (strzałka z kierunkiem) i żywe potwory (tag "Wrog").
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local gui = script.Parent
local win = gui:WaitForChild("Window")
local skala = win:WaitForChild("UIScale")
local pole = win:WaitForChild("Pole")
local obraz = pole:WaitForChild("Obraz")
local znaczniki = pole:WaitForChild("Znaczniki")
local tytul = win:WaitForChild("Tytul")
local mapy = RS:WaitForChild("MapyLokacji")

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

-- wielkość okna: ok. połowa wysokości ekranu
local function dopasuj()
	local h = gui.AbsoluteSize.Y
	skala.Scale = math.clamp(h * 0.5 / win.Size.Y.Offset, 0.6, 1.6)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(dopasuj)
dopasuj()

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

-- znaczniki
local strzalka = Instance.new("TextLabel")
strzalka.Name = "Gracz"
strzalka.AnchorPoint = Vector2.new(0.5, 0.5)
strzalka.Size = UDim2.fromOffset(22, 22)
strzalka.BackgroundTransparency = 1
strzalka.Text = "▲"
strzalka.TextScaled = true
strzalka.TextColor3 = Color3.fromRGB(255, 230, 120)
strzalka.ZIndex = 8
local obr = Instance.new("UIStroke") obr.Thickness = 2 obr.Color = Color3.fromRGB(20, 12, 6) obr.Parent = strzalka
strzalka.Parent = znaczniki

local kropki = {}
local function kropka(model)
	local k = kropki[model]
	if k then return k end
	k = Instance.new("Frame")
	k.AnchorPoint = Vector2.new(0.5, 0.5)
	k.Size = UDim2.fromOffset(9, 9)
	k.BackgroundColor3 = Color3.fromRGB(230, 50, 45)
	k.BorderSizePixel = 0
	k.ZIndex = 7
	local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0.5, 0) c.Parent = k
	local s = Instance.new("UIStroke") s.Thickness = 1.2 s.Color = Color3.fromRGB(30, 8, 6) s.Parent = k
	k.Parent = znaczniki
	kropki[model] = k
	return k
end

local aktualna = nil
local function naMape(m, pos)
	local s, size = m:GetAttribute("Srodek"), m:GetAttribute("Rozmiar")
	return (pos.X - s.X) / size + 0.5, (pos.Z - s.Z) / size + 0.5
end

local function odswiez()
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local m = lokacja(root.Position)
	if not m then return end
	if m ~= aktualna then
		aktualna = m
		obraz.Image = m:GetAttribute("Obraz") or ""
		tytul.Text = m:GetAttribute("Tytul") or m.Name
	end
	local u, v = naMape(m, root.Position)
	strzalka.Position = UDim2.fromScale(math.clamp(u, 0, 1), math.clamp(v, 0, 1))
	local look = root.CFrame.LookVector
	strzalka.Rotation = math.deg(math.atan2(look.X, -look.Z))
	local widoczne = {}
	for _, w in ipairs(CS:GetTagged("Wrog")) do
		if w.Parent and not w:GetAttribute("Martwa") then
			local ok, piv = pcall(function() return w:GetPivot().Position end)
			if ok then
				local a, b = naMape(m, piv)
				if a >= 0 and a <= 1 and b >= 0 and b <= 1 then
					local k = kropka(w)
					k.Position = UDim2.fromScale(a, b)
					k.Visible = true
					widoczne[w] = true
				end
			end
		end
	end
	for w, k in pairs(kropki) do
		if not widoczne[w] then
			if w.Parent then k.Visible = false else k:Destroy() kropki[w] = nil end
		end
	end
end

win:WaitForChild("Close").Activated:Connect(function() win.Visible = false end)

UIS.InputBegan:Connect(function(input, przetworzone)
	if przetworzone then return end
	if input.KeyCode == Enum.KeyCode.Tab then
		win.Visible = not win.Visible
		if win.Visible then odswiez() end
	end
end)

local czas = 0
RunService.RenderStepped:Connect(function(dt)
	if not win.Visible then return end
	czas += dt
	if czas < 1 / 20 then return end
	czas = 0
	odswiez()
end)
