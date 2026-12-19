-- Animacje ośmiornicy: szkielet z kości (Bone) + własny skinning siatki przez EditableMesh
local CS=game:GetService("CollectionService")
local AS=game:GetService("AssetService")
local RunService=game:GetService("RunService")

local UP=Vector3.yAxis
local MAX_DIST=160
local SIGMA=16 -- szerokość wpływu macki w stopniach

local function smooth(a,b,v) local t=math.clamp((v-a)/(b-a),0,1) return t*t*(3-2*t) end
local function ease(t) t=math.clamp(t,0,1) return t*t*(3-2*t) end

local rigs={}

local function build(model)
	if rigs[model] then return end
	local mp=model:WaitForChild("Cialo",10) if not mp then return end
	rigs[model]=false
	local S=Vector3.new(mp:GetAttribute("MeshSkalaX"),mp:GetAttribute("MeshSkalaY"),mp:GetAttribute("MeshSkalaZ"))
	local ok,em=pcall(function() return AS:CreateEditableMeshAsync(Content.fromUri(mp.MeshId),{FixedSize=true}) end)
	if not ok then warn("Osmiornica: EditableMesh niedostępny: "..tostring(em)) return end
	local ok2,tmp=pcall(function() return AS:CreateMeshPartAsync(Content.fromObject(em)) end)
	if not ok2 then warn("Osmiornica: CreateMeshPartAsync: "..tostring(tmp)) return end
	mp:ApplyMesh(tmp) tmp:Destroy()

	-- odczyt szkieletu (pozycje spoczynkowe w przestrzeni siatki)
	local rootB=mp:WaitForChild("Korzen")
	local R=rootB.Position/S
	local H=R+rootB:WaitForChild("Glowa").Position/S
	local chains={}
	for k=1,8 do
		local b=rootB:FindFirstChild("Macka"..k.."_1")
		if b then
			local P={R} local rad={0} local cur=R
			while b do
				cur=cur+b.Position/S table.insert(P,cur) table.insert(rad,b:GetAttribute("Promien") or (Vector3.new(cur.X,0,cur.Z).Magnitude))
				b=b:FindFirstChildWhichIsA("Bone")
			end
			local tip=P[#P]
			local dir=Vector3.new(tip.X,0,tip.Z).Unit
			local ang=math.deg(math.atan2(dir.Z,dir.X))
			table.insert(chains,{P=P,rad=rad,dir=dir,ang=ang,axis=dir:Cross(UP).Unit,
				front=math.max(0,-dir.X)^1.3}) -- przód = -X siatki
		end
	end

	-- wagi wierzchołków
	local ids=em:GetVertices()
	local V={} local W={}
	for i,id in ipairs(ids) do
		local p=em:GetPosition(id) V[i]=p
		local r=math.sqrt(p.X*p.X+p.Z*p.Z)
		local th=math.deg(math.atan2(p.Z,p.X))
		-- głowa + twarz (oczy) poruszają się sztywnie razem z kością Glowa
		local wm=smooth(-0.04,0.14,p.Y+0.3*p.X)
		local face=smooth(-0.15,-0.06,p.Y)*(1-smooth(0.27,0.31,r))
		wm=math.max(wm,face)
		local wt=smooth(0.13,0.27,r)*(1-wm)
		-- dwie najbliższe macki
		local best={}
		for k,c in ipairs(chains) do
			local d=(th-c.ang+180)%360-180
			table.insert(best,{k=k,w=math.exp(-(d/SIGMA)^2)})
		end
		table.sort(best,function(a,b) return a.w>b.w end)
		local infl={}
		local sum=best[1].w+(best[2] and best[2].w or 0)
		if sum<1e-6 then sum=1 best[1].w=1 end
		for n=1,2 do local b=best[n] if b then
			local c=chains[b.k]
			local seg=#c.P-1 local t=1
			for j=1,#c.P-1 do
				local r0,r1=c.rad[j],c.rad[j+1]
				if r<=r1 or j==#c.P-1 then seg=j t=math.clamp((r-r0)/math.max(r1-r0,1e-3),0,1) break end
			end
			table.insert(infl,{k=b.k,w=b.w/sum,seg=seg,t=t})
		end end
		W[i]={wm=wm,wt=wt,infl=infl}
	end
	rigs[model]={mp=mp,em=em,ids=ids,V=V,W=W,chains=chains,R=R,H=H,last=0}
end

-- parametry pozy dla danej chwili
local ATAK_WYDLUZENIE=1.2 -- animacja ataku 20% wolniej (zgrane z Konfig Uderzenie i ATTACK_LEN w AI)
local function pose(rig,state,st,t)
	if state=="Atak" then st=st/ATAK_WYDLUZENIE end
	local chains=rig.chains
	local lifts,sways={}, {}
	local head={scale=Vector3.one,rot=CFrame.identity} local body={off=Vector3.zero,rot=CFrame.identity}
	for k,c in ipairs(chains) do
		local L,Sw={},{}
		local n=#c.P-1
		for j=1,n do
			local fj=(j-1)/(n-1)
			local idleL=0.10*math.sin(1.7*t+0.9*k-0.8*j)
			local idleS=0.08*math.sin(1.2*t+1.7*k-0.6*j)
			local l,s=idleL,idleS
			if state=="Ruch" then
				l=0.05+0.22*math.sin(5*t+1.4*k-1.1*j)*(0.4+fj)
				s=0.14*math.sin(3.5*t+1.9*k-0.7*j)
			elseif state=="Atak" then
				local f=c.front
				local a
				if st<0.4 then a=ease(st/0.4)*(0.55+0.25*fj)            -- zamach: unieś i zwiń
				elseif st<0.58 then a=(0.8-ease((st-0.4)/0.18)*1.15)*(0.55+0.25*fj)/0.8 -- uderzenie w dół
				else a=-0.35*(1-ease((st-0.58)/0.5))*(0.55+0.25*fj)/0.8 end
				l=idleL*(1-f)+a*f*(j==1 and 0.45 or 0.7)
				s=idleS*(1-f)
			elseif state=="Trafienie" then
				local d=math.max(0,1-st/0.45)
				l=idleL+0.18*math.sin(38*st+k+j)*d
			elseif state=="Smierc" then
				local d=ease(st/1.2)
				l=idleL*(1-d)-0.22*d s=idleS*(1-d)
			end
			L[j]=l Sw[j]=s
		end
		lifts[k]=L sways[k]=Sw
	end
	local breathe=0.035*math.sin(1.5*t)
	if state=="Ruch" then
		body.off=Vector3.new(0,0.012*math.sin(10*t),0)
		head.rot=CFrame.Angles(0,0,-0.10+0.05*math.sin(5*t))
		breathe=0.05*math.sin(5*t)
	elseif state=="Atak" then
		local lean = st<0.4 and -0.14*ease(st/0.4) or (st<0.58 and (-0.14+0.26*ease((st-0.4)/0.18)) or 0.12*(1-ease((st-0.58)/0.5)))
		head.rot=CFrame.Angles(0,0,lean) -- obrót wokół Z siatki = pochylenie przód/tył
		body.off=Vector3.new(0,0.04*math.sin(math.clamp(st/0.58,0,1)*math.pi),0)
	elseif state=="Trafienie" then
		local d=math.max(0,1-st/0.45)
		breathe=-0.12*d head.rot=CFrame.Angles(0.15*math.sin(30*st)*d,0,0.1*d)
	elseif state=="Smierc" then
		local d=ease(st/1.2)
		head.scale=Vector3.new(1+0.1*d,1-0.35*d,1+0.1*d) body.off=Vector3.new(0,-0.08*d,0) breathe=0
	end
	head.scale=head.scale*Vector3.new(1+breathe,1+breathe*1.4,1+breathe)
	return lifts,sways,head,body
end

local function animate(rig,state,st,t)
	local chains=rig.chains
	local lifts,sways,head,body=pose(rig,state,st,t)
	-- kinematyka prosta macek
	local Q,A={}, {}
	for k,c in ipairs(chains) do
		local q={c.P[1]} local a={CFrame.identity}
		local acc=CFrame.identity
		for j=1,#c.P-1 do
			acc=acc*CFrame.fromAxisAngle(c.axis,lifts[k][j])*CFrame.fromAxisAngle(UP,sways[k][j])
			a[j]=acc
			q[j+1]=q[j]+acc:VectorToWorldSpace(c.P[j+1]-c.P[j])
		end
		a[#c.P]=acc
		Q[k]=q A[k]=a
	end
	local Hp=rig.H
	local em,ids,V,W=rig.em,rig.ids,rig.V,rig.W
	for i=1,#ids do
		local v=V[i] local w=W[i]
		local out=v+body.off
		if w.wm>0 then
			local hv=Hp+head.rot:VectorToWorldSpace((v-Hp)*head.scale)
			out=out+(hv-v)*w.wm
		end
		if w.wt>0 then
			local acc=Vector3.zero
			local infl=w.infl
			for m=1,#infl do
				local f=infl[m]
				local c=chains[f.k] local q=Q[f.k] local a=A[f.k]
				local j=f.seg
				local p0=q[j]+a[j]:VectorToWorldSpace(v-c.P[j])
				local p1=q[j+1]+a[j+1]:VectorToWorldSpace(v-c.P[j+1])
				acc=acc+(p0:Lerp(p1,f.t)-v)*f.w
			end
			out=out+acc*w.wt
		end
		em:SetPosition(ids[i],out)
	end
end

local function track(m) task.spawn(build,m) end
for _,m in ipairs(CS:GetTagged("Osmiornica")) do track(m) end
CS:GetInstanceAddedSignal("Osmiornica"):Connect(track)
CS:GetInstanceRemovedSignal("Osmiornica"):Connect(function(m) rigs[m]=nil end)

-- Siatka jest wyginana na procesorze (każdy wierzchołek osobno), więc liczymy ją oszczędnie:
-- blisko ~30 razy/s, dalej coraz rzadziej, poza ekranem i dalej niż MAX_DIST wcale,
-- a w jednej klatce najwyżej BUDZET_MS milisekund (reszta czeka do następnej, najpierw najbardziej spóźnione).
local BUDZET_MS=4
local function odstep(d)
	if d<35 then return 1/30 elseif d<80 then return 1/15 else return 1/8 end
end
RunService.RenderStepped:Connect(function()
	local cam=workspace.CurrentCamera
	local camPos=cam.CFrame.Position
	local ekran=cam.ViewportSize
	local t=os.clock()
	local now=workspace:GetServerTimeNow()
	local kolejka={}
	for model,rig in pairs(rigs) do
		if rig and model.Parent and rig.mp.Parent then
			local pos=rig.mp.Position
			local d=(pos-camPos).Magnitude
			if d<MAX_DIST and t>=rig.last+odstep(d) then
				local v=cam:WorldToViewportPoint(pos)
				local widac=v.Z>0 and v.X>-250 and v.Y>-250 and v.X<ekran.X+250 and v.Y<ekran.Y+250
				if widac or d<15 then
					table.insert(kolejka,{model=model,rig=rig,spoznienie=t-rig.last})
				end
			end
		end
	end
	if #kolejka==0 then return end
	table.sort(kolejka,function(a,b) return a.spoznienie>b.spoznienie end)
	local koniec=os.clock()+BUDZET_MS/1000
	for n,e in ipairs(kolejka) do
		if n>1 and os.clock()>koniec then break end
		e.rig.last=t
		local state=e.model:GetAttribute("Stan") or "Idle"
		local st=now-(e.model:GetAttribute("StanStart") or 0)
		animate(e.rig,state,st,t)
	end
end)
