-- Blokada skoku i wspinania: bez skakania, bez wchodzenia po drabinkach/pionowych ścianach
-- i bez wchodzenia na strome przedmioty (np. drzewa, skały) – MaxSlopeAngle.
local hum = script.Parent:WaitForChild("Humanoid")
hum.UseJumpPower = false
hum.JumpHeight = 0
hum.MaxSlopeAngle = 40
hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
