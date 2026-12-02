-- Снаряды: летят по прямой и каждый кадр сами ищут цели рядом.
-- Для каждого оружия свой префаб, чтобы внешний вид задавался на клиенте сразу.
local DEFS = require("spellgun_defs")

local assets =
{
    Asset("ANIM", "anim/slingshotammo.zip"),
}

-- радиус самой пули (к нему прибавляется радиус цели): маленький, чтобы разброс ощущался
local HIT_RADIUS = 0.25
local SEARCH_RADIUS = 4
local MUST_TAGS = { "_combat" }
local CANT_TAGS = { "INLIMBO", "playerghost", "FX", "NOCLICK", "DECOR", "notarget", "companion", "wall" }
local TYPE_BONUS = 1.1

local function IsValidTarget(inst, target)
    if target == inst.owner or inst.hit[target] then
        return false
    end
    if target.components.combat == nil or target.components.health == nil
        or target.components.health:IsDead() then
        return false
    end
    if target:HasTag("player") and not TheNet:GetPVPEnabled() then
        return false
    end
    if target.components.follower ~= nil and target.components.follower:GetLeader() == inst.owner then
        return false
    end
    -- То же, что combat:CanTarget, но без запрета стрелять с «мирного» ездового (Воби):
    -- игра пропускает его только для оружия с тегом rangedweapon, а этот тег сменил бы и
    -- анимацию удара прикладом. Пуля — не удар, поэтому проверяем сами.
    local combat = inst.owner.replica.combat
    if combat ~= nil then
        if not combat:IsValidTarget(target)
            or target:HasAnyTag("INLIMBO", "notarget", "debugnoattack", "invisible") then
            return false
        end
        if target.replica.combat ~= nil and not target.replica.combat:CanBeAttacked(inst.owner) then
            return false
        end
    end
    return true
end

local function OnHit(inst, target)
    inst.hit[target] = true
    local def = inst.def
    local is_epic = target:HasTag("epic")

    local mult = (TUNING.SPELLGUN_DAMAGE ~= nil and TUNING.SPELLGUN_DAMAGE[def.id] or 1) * (inst.dmgmult or 1)
    if def.bonus_vs ~= nil and target:HasTag(def.bonus_vs) then
        mult = mult * TYPE_BONUS
    end
    local base, planar = def.damage, def.planar or 0
    local sc = def.aim_scaling
    if sc ~= nil then
        local a = inst.accuracy or 0
        base = Lerp(sc.damage[1], sc.damage[2], a)
        planar = Lerp(sc.planar[1], sc.planar[2], a)
    end
    local damage = base * mult
    planar = planar + inst.planar_bonus
    local spdamage = planar > 0 and { planar = planar * mult } or nil

    target.components.combat:GetAttacked(inst.owner, damage, inst.gun, nil, spdamage)

    -- разгон и рассудок за убийство (пушка могла сломаться, пока пуля летела)
    local gun = inst.gun
    if gun ~= nil and gun:IsValid() and gun.components.spellgun ~= nil then
        local killed = (not target:IsValid())
            or (target.components.health ~= nil and target.components.health:IsDead())
        gun.components.spellgun:OnBulletHit(inst.owner, target, killed, is_epic)
    end

    local fx = SpawnPrefab("impact")
    if fx ~= nil and target:IsValid() then
        fx.Transform:SetPosition(target.Transform:GetWorldPosition())
    end

    inst.pierce_left = inst.pierce_left - 1
    if inst.pierce_left <= 0 then
        inst:Remove()
    end
end

-- Ближайшая точка на отрезке полёта пули (ax, az)-(bx, bz) к центру цели (px, pz).
-- Возвращает квадрат расстояния и параметр t в [0..1] вдоль отрезка.
local function SegmentPointDistSq(ax, az, bx, bz, px, pz)
    local dx, dz = bx - ax, bz - az
    local len_sq = dx * dx + dz * dz
    local t = 0
    if len_sq > 0 then
        t = math.max(0, math.min(1, ((px - ax) * dx + (pz - az) * dz) / len_sq))
    end
    local cx, cz = ax + dx * t, az + dz * t
    local ex, ez = px - cx, pz - cz
    return ex * ex + ez * ez, t
end

local function CheckHit(inst)
    if inst.owner == nil or not inst.owner:IsValid() then
        inst:Remove()
        return
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    local px, pz = inst._prev_x or x, inst._prev_z or z
    inst._prev_x, inst._prev_z = x, z

    local mx, mz = (px + x) * 0.5, (pz + z) * 0.5
    local step = math.sqrt((x - px) * (x - px) + (z - pz) * (z - pz))
    local ents = TheSim:FindEntities(mx, 0, mz, SEARCH_RADIUS + step * 0.5, MUST_TAGS, CANT_TAGS)
    local hits
    for _, target in ipairs(ents) do
        if target:IsValid() and IsValidTarget(inst, target) then
            local tx, ty, tz = target.Transform:GetWorldPosition()
            local r = HIT_RADIUS + target:GetPhysicsRadius(0)
            local dist_sq, t = SegmentPointDistSq(px, pz, x, z, tx, tz)
            if dist_sq <= r * r then
                if hits == nil then hits = {} end
                table.insert(hits, { target = target, t = t })
            end
        end
    end
    if hits ~= nil then
        if #hits > 1 then
            table.sort(hits, function(a, b) return a.t < b.t end)
        end
        for _, h in ipairs(hits) do
            if h.target:IsValid() then
                OnHit(inst, h.target)
                if not inst:IsValid() then
                    return
                end
            end
        end
    end
end

-- gun может оказаться nil/удалённым (сломался на последнем выстреле) — это нормально
-- dmgmult — бонус урона персонажа (DEFS.PERKS)
local function Launch(inst, owner, gun, angle, def, dmgmult)
    inst.dmgmult = dmgmult or 1
    inst.owner = owner
    inst.gun = gun ~= nil and gun:IsValid() and gun or nil
    -- бонус разгона берётся на момент выстрела
    inst.planar_bonus = inst.gun ~= nil and inst.gun.components.spellgun ~= nil
        and inst.gun.components.spellgun:GetPlanarBonus() or 0
    inst.def = def
    inst.hit = {}
    inst.pierce_left = def.pierce or 1

    inst.Transform:SetRotation(angle)
    inst.Physics:SetMotorVel(def.speed, 0, 0)

    CheckHit(inst)
    if inst:IsValid() then
        inst:DoPeriodicTask(FRAMES, CheckHit)
        inst:DoTaskInTime(def.range / def.speed, inst.Remove)
    end
end

-- Своя пуля повёрнута к камере, а направление показывает выбором одного из 12 рисунков
-- (bullet_0 … bullet_11, через 30°, 0 = остриём вправо на экране). Выбирает каждый клиент
-- сам: у всех камера может быть повёрнута по-своему.
local BULLET_STEPS = 12
local function PickBulletAnim(inst)
    if TheCamera == nil then return end
    local r = inst.Transform:GetRotation() * DEGREES
    local dx, dz = math.cos(r), -math.sin(r)
    local right, down = TheCamera:GetRightVec(), TheCamera:GetDownVec()
    local pitch = (TheCamera.pitch or 45) * DEGREES
    local sx = dx * right.x + dz * right.z
    local sy = -(dx * down.x + dz * down.z) * math.sin(pitch) -- вверх по экрану
    local step = 360 / BULLET_STEPS
    local i = math.floor(math.atan2(sy, sx) / DEGREES / step + 0.5) % BULLET_STEPS
    if inst._bullet_step ~= i then
        inst._bullet_step = i
        inst.AnimState:PlayAnimation(inst._bullet_prefix .. i, true)
    end
end

local function MakeBullet(def)
    -- Своя пуля берётся из графики патрона (анимации <bullet_anim>_0 … _11)
    local ammo = DEFS.AMMO[def.ammo]
    local art = ammo ~= nil and ammo.bank ~= nil and ammo.bullet_anim ~= nil and ammo or nil
    local bullet_assets = art ~= nil and { Asset("ANIM", "anim/" .. art.build .. ".zip") } or assets

    local function fn()
        local inst = CreateEntity()

        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddNetwork()

        MakeProjectilePhysics(inst)

        if art ~= nil then
            inst.AnimState:SetBank(art.bank)
            inst.AnimState:SetBuild(art.build)
            inst.AnimState:PlayAnimation(art.bullet_anim .. "_0", true)
            local s = art.bullet_art_scale or 1
            inst.AnimState:SetScale(s, s)
            if not TheNet:IsDedicated() then
                inst._bullet_prefix = art.bullet_anim .. "_"
                inst:DoPeriodicTask(0.1, PickBulletAnim, 0)
            end
        else
            inst.Transform:SetFourFaced()
            inst.AnimState:SetBank("slingshotammo")
            inst.AnimState:SetBuild("slingshotammo")
            inst.AnimState:PlayAnimation("spin_loop", true)
            inst.AnimState:OverrideSymbol("rock", "slingshotammo", def.bullet_symbol)
            local s = def.bullet_scale or 1
            inst.AnimState:SetScale(s, s)
        end

        inst:AddTag("FX")
        inst:AddTag("NOCLICK")
        inst:AddTag("projectile")

        inst.entity:SetPristine()

        if not TheWorld.ismastersim then
            return inst
        end

        inst.persists = false
        inst.Launch = Launch

        -- страховка: снаряд не живёт дольше 3 секунд
        inst:DoTaskInTime(3, inst.Remove)

        return inst
    end

    return Prefab(def.id .. "_bullet", fn, bullet_assets)
end

local ret = {}
for _, def in ipairs(DEFS.WEAPONS) do
    table.insert(ret, MakeBullet(def))
end
return unpack(ret)
