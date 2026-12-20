-- AI ośmiornicy: wędrowanie, podchodzenie do gracza, animacja ataku (bez obrażeń na razie)
local CS=game:GetService("CollectionService")
local Players=game:GetService("Players")

local WANDER_R=28      -- jak daleko od domu wędruje
local AGGRO=38         -- zasięg wykrycia gracza
local LEASH=70         -- dalej od domu = wraca
local ATTACK_R=11      -- zasięg ataku
local ATTACK_CD=2.4
local ATTACK_LEN=1.32  -- było 1.1, atak wydłużony o 20%
local SPEED_WALK=6
local SPEED_CHASE=11

local rp=RaycastParams.new() rp.FilterType=Enum.RaycastFilterType.Include rp.FilterDescendantsInstances={workspace.Terrain}

local function groundY(x,z,fallback)
	local r=workspace:Raycast(Vector3.new(x,fallback+40,z),Vector3.new(0,-120,0),rp)
	return r and r.Position.Y or fallback
end

local function setState(model,s)
	if model:GetAttribute("Stan")~=s then
		model:SetAttribute("Stan",s)
		model:SetAttribute("StanStart",workspace:GetServerTimeNow())
	end
end

local function nearestPlayer(pos)
	local best,bd=nil,math.huge
	for _,p in ipairs(Players:GetPlayers()) do
		local c=p.Character local hrp=c and c:FindFirstChild("HumanoidRootPart") local hum=c and c:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health>0 then
			local d=(hrp.Position-pos).Magnitude
			if d<bd then best,bd=hrp,d end
		end
	end
	return best,bd
end

local function run(model)
	local base=model:WaitForChild("Podstawa")
	local ap=base:WaitForChild("AlignPos") local ao=base:WaitForChild("AlignRot")
	pcall(function() base:SetNetworkOwner(nil) end)
	local home=base.Position
	local target=nil local waitUntil=0 local lastAttack=0 local attackUntil=0
	local facing=base.CFrame.LookVector
	setState(model,"Idle")
	while model.Parent do
		local dt=task.wait(0.1)
		if model:GetAttribute("Martwa") then setState(model,"Smierc") ap.Position=base.Position continue end
		local pos=base.Position
		local now=os.clock()
		local plr,dist=nearestPlayer(pos)
		local fromHome=(Vector3.new(pos.X,0,pos.Z)-Vector3.new(home.X,0,home.Z)).Magnitude
		local goal=nil local speed=SPEED_WALK
		if now<attackUntil then
			goal=nil
		elseif plr and dist<AGGRO and fromHome<LEASH then
			local flat=Vector3.new(plr.Position.X-pos.X,0,plr.Position.Z-pos.Z)
			if flat.Magnitude>0.1 then facing=flat.Unit end
			if dist<=ATTACK_R then
				if now-lastAttack>=ATTACK_CD then
					lastAttack=now attackUntil=now+ATTACK_LEN
					model:SetAttribute("Stan","") setState(model,"Atak")
				else setState(model,"Idle") end
			else
				goal=plr.Position-facing*(ATTACK_R-3) speed=SPEED_CHASE
			end
			target=nil
		else
			if fromHome>LEASH*0.6 then target=home end
			if not target and now>waitUntil then
				local a=math.random()*math.pi*2 local r=math.random()*WANDER_R
				target=home+Vector3.new(math.cos(a)*r,0,math.sin(a)*r)
			end
			if target then
				goal=target
				if (Vector3.new(target.X-pos.X,0,target.Z-pos.Z)).Magnitude<2 then
					target=nil waitUntil=now+2+math.random()*4 goal=nil
				end
			end
		end
		if goal then
			local flat=Vector3.new(goal.X-pos.X,0,goal.Z-pos.Z)
			if flat.Magnitude>0.5 then
				facing=flat.Unit
				local step=flat.Unit*math.min(flat.Magnitude,speed*0.6)
				local nx,nz=pos.X+step.X,pos.Z+step.Z
				ap.MaxVelocity=speed
				ap.Position=Vector3.new(nx,groundY(nx,nz,pos.Y)+1,nz)
				setState(model,"Ruch")
			end
		else
			ap.Position=Vector3.new(pos.X,groundY(pos.X,pos.Z,pos.Y)+1,pos.Z)
			if now>=attackUntil and model:GetAttribute("Stan")~="Idle" and not (plr and dist<=ATTACK_R) then setState(model,"Idle") end
			if now>=attackUntil and model:GetAttribute("Stan")=="Atak" then setState(model,"Idle") end
		end
		ao.CFrame=CFrame.lookAt(Vector3.zero,facing)
	end
end

for _,m in ipairs(CS:GetTagged("Osmiornica")) do task.spawn(run,m) end
CS:GetInstanceAddedSignal("Osmiornica"):Connect(function(m) task.spawn(run,m) end)
