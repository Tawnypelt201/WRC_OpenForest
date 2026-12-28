local dir=debug.getinfo(1,"S").source:gsub("^@",""):gsub("\\","/"):match("^(.*)/[^/]+$")
local api=StaticFindObject("/Script/Engine.Default__GameplayStatics")
local sys=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
local engine
local settingFile=dir.."/../mode.txt"
local modes={Off=true,On=true,Debug=true}
local mode="Off"
local saved=io.open(settingFile,"r")
if saved then
    local value=saved:read("*l")
    if modes[value] then mode=value end
    saved:close()
end
local draw,painter
local nearby={}
local labelTargets={}
local radius=600 -- Unreal centimetres
local nextLabels=0
local function clearLabels()
    if painter then draw.remove(painter); painter=nil end
    labelTargets={}; nearby={}; nextLabels=0
end
local changed={}
local queue,index,stateId,nextScan
local function valid(o) return o and o:IsValid() end
local function report(msg)
    print("[OpenForest] "..msg.."\n")
end
local function gameplay()
    if not valid(engine) then engine=FindFirstOf("GameEngine") end
    local vp=valid(engine) and engine.GameViewport
    local world=valid(vp) and vp.World
    local state=valid(world) and world.GameState
    if valid(state) and state:IsA("/Script/Wrc.WrcGameplayGameState") and sys:IsStandalone(state) then return world,state end
end

-- Same targets as the Lab test, with the current world taking the place of a clan-name filter.
local function classify(c)
    local owner=c:GetOwner()
    if not valid(owner) then return end
    if owner:IsA("/Script/Engine.BlockingVolume") or owner:GetClass():GetFName():ToString()=="BP_Box_Platform_BlockingVolume_C" then
        return "Blocking volume",owner
    end
    if c:GetCollisionProfileName():ToString():lower():find("invisiblewall",1,true) then return "InvisibleWall",c end
end

-- Identification also includes named wall meshes and already-disabled components.
-- A blocking volume can own a brush with the InvisibleWall profile.
local function labelKind(c,collisionKind,collisionObject)
    local meshName
    if c:IsA("/Script/Engine.StaticMeshComponent") and valid(c.StaticMesh) then
        meshName=c.StaticMesh:GetFName():ToString()
    end
    local function namedWall(name)
        return name and name:lower():gsub("[_ %-]",""):find("invisiblewall",1,true)
    end
    local prior=changed[c:GetAddress()]
    if collisionKind=="InvisibleWall" or (prior and prior.kind=="InvisibleWall" and prior.path==c:GetFullName())
        or namedWall(meshName) or namedWall(c:GetFName():ToString())
        or namedWall(c:GetCollisionProfileName():ToString()) then
        return "InvisibleWall",c,meshName
    end
    return collisionKind,collisionObject
end

local function restore()
    queue=nil
    local restored,unloaded,external,pending=0,0,0,0
    for id,e in pairs(changed) do
        local ok,err=pcall(function()
            local o=e.object
            if not valid(o) or o:GetFullName()~=e.path then unloaded=unloaded+1; return end
            if e.kind=="InvisibleWall" then
                local mode=o:GetCollisionEnabled()
                if mode~=0 and mode~=e.mode then external=external+1; return end
                if mode==0 then o:SetCollisionEnabled(e.mode) end
                assert(o:GetCollisionEnabled()==e.mode,"Component restore readback failed")
            else
                if not o:GetActorEnableCollision() then o:SetActorEnableCollision(true) end
                assert(o:GetActorEnableCollision()==true,"Volume restore readback failed")
            end
            restored=restored+1
        end)
        if ok then changed[id]=nil else
            pending=pending+1
            print("[OpenForest] Restore failed: "..e.path.." | "..tostring(err).."\n")
        end
    end
    report(string.format("Original collision: %d verified, %d unloaded, %d changed externally, %d pending.",restored,unloaded,external,pending))
    return pending==0
end

local function apply(c,state)
    if not valid(c) then return end
    local kind,obj=classify(c)
    local tag,target,mesh
    if mode=="Debug" then tag,target,mesh=labelKind(c,kind,obj) end
    if not kind and not tag then return end
    local gs=api:GetGameState(c)
    if not valid(gs) or gs:GetAddress()~=state:GetAddress() then return end
    if tag then
        local key=target:GetAddress()
        local path=target:GetFullName()
        local previous=labelTargets[key]
        if not previous or previous.path~=path then
            local name=path:match(":PersistentLevel%.(.+)$") or target:GetFName():ToString()
            local label=tag.." | "..(mesh and mesh.." | " or "")..name
            labelTargets[key]={kind=tag,object=target,path=path,label=label}
        end
    end
    if not kind then return end
    local id=obj:GetAddress()
    local entry=changed[id]
    if entry and valid(entry.object) and entry.path==obj:GetFullName() then return end
    local mode
    if kind=="InvisibleWall" then
        mode=obj:GetCollisionEnabled()
        if mode==0 then return end
    elseif not obj:GetActorEnableCollision() then return end
    changed[id]={kind=kind,object=obj,path=obj:GetFullName(),mode=mode}
    if kind=="InvisibleWall" then
        obj:SetCollisionEnabled(0)
        assert(obj:GetCollisionEnabled()==0,"InvisibleWall disable readback failed")
    else
        obj:SetActorEnableCollision(false)
        assert(obj:GetActorEnableCollision()==false,"Volume disable readback failed")
    end
    return kind
end

local volumes,walls
local function beginScan()
    for id,e in pairs(changed) do if not valid(e.object) then changed[id]=nil end end
    for id,e in pairs(labelTargets) do if not valid(e.object) then labelTargets[id]=nil end end
    queue=FindAllOf("PrimitiveComponent") or {}
    index,volumes,walls=1,0,0
end
local function update()
    if mode=="Off" then
        if next(changed) then restore() end
        return
    end
    local _,state=gameplay()
    local current=state and state:GetAddress()
    if stateId~=current then
        if not restore() then error("World changed with pending restores") end
        stateId=current; nextScan=nil
        labelTargets={}; nearby={}; nextLabels=0
    end
    if not current then return end
    if not queue then
        if nextScan and os.time()<nextScan then return end
        beginScan()
    end
    local finish=math.min(#queue,index+599)
    while index<=finish do
        local kind=apply(queue[index],state)
        index=index+1
        if kind=="Blocking volume" then volumes=volumes+1 elseif kind then walls=walls+1 end
    end
    if index>#queue then
        queue=nil; nextScan=os.time()+20
        if volumes+walls>0 then
            report(string.format("Pass complete: %d newly disabled volumes and %d InvisibleWall components.",volumes,walls))
        end
    end
end
-- Bounds are sampled for the independently identified label targets. The painter receives plain positions.
local function updateLabels()
    if mode~="Debug" then return end
    local world=gameplay()
    if not world then return end
    if not painter then
        draw=require("WCModsDraw")
        draw.setVisible(true)
        painter=draw.onFrame(function(d)
            if not d.view then return end
            for _,r in ipairs(nearby) do d.marker(r.position,r.label,{color="#ffd560",size=6,textSize=13}) end
        end)
    end
    if os.time()<nextLabels then return end
    nextLabels=os.time()+1
    local pawn=api:GetPlayerPawn(world,0)
    nearby={}
    if not valid(pawn) then return end
    local p=pawn:K2_GetActorLocation()
    for _,e in pairs(labelTargets) do
        if valid(e.object) then
            if not e.center then
                local center,extent={},{}
                if e.kind=="InvisibleWall" then sys:GetComponentBounds(e.object,center,extent,{})
                else e.object:GetActorBounds(false,center,extent,false) end
                if center.X and extent.X then
                    e.center={X=center.X,Y=center.Y,Z=center.Z}
                    e.extent={X=extent.X,Y=extent.Y,Z=extent.Z}
                end
            end
            if e.center then
                local anchor={}
                local distance=0
                for _,axis in ipairs({"X","Y","Z"}) do
                    local c,r=e.center[axis],e.extent[axis]
                    anchor[axis]=math.max(c-r,math.min(c+r,p[axis]))
                    distance=distance+(anchor[axis]-p[axis])^2
                end
                if distance<=radius^2 then
                    nearby[#nearby+1]={position=distance>100^2 and anchor or e.center,
                        label=e.label}
                end
            end
        end
    end
end

local function saveMode()
    local f,why=io.open(settingFile,"w")
    if not f then report("Could not save OpenForest setting: "..tostring(why)); return end
    local wrote=f:write(mode,"\n")
    if not f:close() or not wrote then report("Could not finish saving OpenForest setting.") end
end

local function setMode(wanted)
    assert(modes[wanted],"Unknown OpenForest mode")
    if wanted=="Debug" then
        local ok,module=pcall(require,"WCModsDraw")
        if not ok then report("Debug requires WCModsDraw. Current mode: "..mode); return end
        draw=module
    end
    clearLabels()
    mode=wanted
    if mode=="Off" then restore()
    elseif wanted=="Debug" then queue=nil; nextScan=nil
    elseif not queue then nextScan=nil end
    report("Gameplay mode "..mode)
    saveMode()
end

local function tick()
    local ok,err=pcall(update)
    if not ok then
        setMode("Off")
        report("Wall pass stopped: "..tostring(err))
    elseif mode=="Debug" then
        local labeled,why=pcall(updateLabels)
        if not labeled then
            setMode("On")
            report("Debug labels unavailable; switched to On: "..tostring(why))
        end
    end
end

dofile(dir.."/GameplayMenu.lua")(function() return mode end,setMode,report)
RegisterLoadMapPreHook(function()
    clearLabels()
    if next(changed) then
        if not restore() then mode="Off"; saveMode() end
    end
    stateId=nil; nextScan=nil
end)
LoopInGameThreadWithDelay(250,tick)
report("Ready. Select Open Forest under Settings > Gameplay.")
