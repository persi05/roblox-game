-- Kamera za postacią: obraca się razem z postacią (A/D, patrz SterowanieRuchem).
-- Przytrzymany PPM + ruch myszy = rozglądanie się samą kamerą (zostaje pod tym kątem); 2× PPM = wraca za plecy.
-- Tryb walki (Ctrl, atrybut TrybWalki): mysz bez trzymania obraca postać i kamerę naraz.
-- Kursor blokuje SterowanieRuchem.
-- Kółkiem myszy / szczypaniem można tylko przybliżyć do głowy (MIN_DIST) i oddalić do MAX_DIST.
-- Śledzi stały punkt nad HumanoidRootPart (wysokość głowy), więc nie podskakuje przy chodzeniu.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local PITCH = math.rad(33)             -- kąt patrzenia w dół
local MIN_DIST = 5                     -- najbliżej: tuż przy głowie
local MAX_DIST = 35                    -- najdalej
local ZOOM_STEP = 4                    -- studów na jeden ruch kółka
local ZOOM_SMOOTH = 12                 -- płynność przybliżania
local TURN_SMOOTH = 6                  -- jak szybko kamera dogania obrót postaci
local MOUSE_TURN = math.rad(0.3)       -- obrót na 1 piksel ruchu myszy (PPM i tryb walki)
local POWROT_SMOOTH = 10               -- jak szybko kamera wraca za plecy (2× PPM, wejście w tryb walki)
local PODWOJNE_KLIK = 0.35             -- maks. odstęp między kliknięciami PPM (sekundy)
local HEIGHT_SMOOTH = 8                -- wygładzanie w pionie (nierówności terenu)
-- Cofanie (S) nie obraca postaci (patrz SterowanieRuchem), więc kamera może zawsze podążać za obrotem.

local player = Players.LocalPlayer
local targetDist = MAX_DIST
local dist = MAX_DIST
local yaw = nil
local odchylenie = 0 -- obrót samej kamery (PPM) względem kierunku postaci
local powrot = false -- kamera płynnie wraca za plecy
local ostatniePPM = 0
local headHeight = nil -- wysokość głowy nad HumanoidRootPart, mierzona raz
local focusY = nil

player.CameraMaxZoomDistance = MAX_DIST
player.CameraMinZoomDistance = MIN_DIST

player.CharacterAdded:Connect(function()
	headHeight = nil
	yaw = nil
	odchylenie = 0
	focusY = nil
end)

player:GetAttributeChangedSignal("ObrotMysza"):Connect(function()
	if not player:GetAttribute("ObrotMysza") then return end
	local t = os.clock()
	if t - ostatniePPM < PODWOJNE_KLIK then powrot = true end
	ostatniePPM = t
end)
player:GetAttributeChangedSignal("TrybWalki"):Connect(function()
	if player:GetAttribute("TrybWalki") then powrot = true end
end)

UIS.InputChanged:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		targetDist = math.clamp(targetDist - input.Position.Z * ZOOM_STEP, MIN_DIST, MAX_DIST)
	end
end)

local pinchStart = targetDist
UIS.TouchPinch:Connect(function(_, scale, _, state, processed)
	if processed then return end
	if state == Enum.UserInputState.Begin then
		pinchStart = targetDist
	elseif scale > 0 then
		targetDist = math.clamp(pinchStart / scale, MIN_DIST, MAX_DIST)
	end
end)

local function wrapAngle(a)
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function facingYaw(root)
	local look = root.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

RunService:BindToRenderStep("KameraZaPostacia", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (head and root) then return end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable

	if not headHeight then
		headHeight = root.CFrame:PointToObjectSpace(head.Position).Y + 0.5
	end

	-- obrót za postacią
	local target = facingYaw(root)
	if not yaw then yaw = target end
	local diff = wrapAngle(target - yaw)
	yaw = wrapAngle(yaw + diff * math.min(1, dt * TURN_SMOOTH))

	local walka = player:GetAttribute("TrybWalki")
	local ppm = player:GetAttribute("ObrotMysza")
	if walka or ppm then
		local dx = UIS:GetMouseDelta().X
		if dx ~= 0 then
			local czulosc = UserSettings():GetService("UserGameSettings").MouseSensitivity
			local kat = -dx * MOUSE_TURN * czulosc
			if walka then
				-- tryb walki: mysz obraca postać i kamerę naraz (kamera bez opóźnienia)
				yaw = wrapAngle(yaw + kat)
				local hum = character:FindFirstChildOfClass("Humanoid")
				if hum and not hum.Sit and hum.Health > 0 then
					root.CFrame = root.CFrame * CFrame.Angles(0, kat, 0)
				end
			elseif not powrot then
				-- PPM: sama kamera
				odchylenie = wrapAngle(odchylenie + kat)
			end
		end
	end
	if powrot then
		odchylenie += (0 - odchylenie) * math.min(1, dt * POWROT_SMOOTH)
		if math.abs(odchylenie) < 0.002 then
			odchylenie = 0
			powrot = false
		end
	end

	-- przybliżanie
	dist += (targetDist - dist) * math.min(1, dt * ZOOM_SMOOTH)

	-- stały punkt nad korpusem (bez kołysania głowy z animacji chodu)
	local wantY = root.Position.Y + headHeight
	if not focusY or math.abs(wantY - focusY) > 20 then focusY = wantY end
	focusY += (wantY - focusY) * math.min(1, dt * HEIGHT_SMOOTH)
	local focus = Vector3.new(root.Position.X, focusY, root.Position.Z)
	local dir = (CFrame.Angles(0, yaw + odchylenie, 0) * CFrame.Angles(-PITCH, 0, 0)).LookVector
	camera.CFrame = CFrame.lookAt(focus - dir * dist, focus)
end)
