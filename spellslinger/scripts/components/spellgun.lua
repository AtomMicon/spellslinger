-- Серверная логика огнестрела: прицеливание, разброс, отдача, магазин, перезарядка, выстрел.
local DEFS = require("spellgun_defs")

local SPEED_KEY = "spellgun_aim"
local FIRE_SPEED_KEY = "spellgun_fire"

local function Log(...)
    local fn = rawget(_G, "SpellgunLog")
    if fn ~= nil then fn(...) end
end

local SpellGun = Class(function(self, inst)
    self.inst = inst
    self.def = nil
    self.rounds = 0
    self.reloading = false
    self.reloadtask = nil
    self.lastfire = -100
    self.lastsay = -100

    self.aiming = false
    self.aimer = nil
    self.aimstart = 0
    self.recoil = 0
    self.recoiltime = 0

    -- разгон (def.stack): уровень 1..max_level и попадания к следующему уровню
    self.level = 1
    self.hits = 0
    self.decaytask = nil
end)

function SpellGun:SetDef(def)
    self.def = def
end

function SpellGun:Sync()
    local inst = self.inst
    if inst._spellgun_rounds ~= nil then
        inst._spellgun_rounds:set(math.min(self.rounds, 255))
        inst._spellgun_reloading:set(self.reloading)
    end
end

function SpellGun:Say(owner, text, force)
    local t = GetTime()
    if not force and t - self.lastsay < 2 then return end
    self.lastsay = t
    if owner ~= nil and owner.components.talker ~= nil then
        owner.components.talker:Say(text)
    end
end

function SpellGun:GetOwner()
    local inv = self.inst.components.inventoryitem
    return inv ~= nil and inv.owner or nil
end

function SpellGun:IsHeldBy(owner)
    return owner ~= nil and owner:IsValid()
        and self.inst.components.equippable ~= nil
        and self.inst.components.equippable:IsEquipped()
        and self:GetOwner() == owner
end

---------------------------------------------------------------------------
-- Прицеливание

-- Характеристики с учётом бонусов персонажа (см. DEFS.PERKS)
function SpellGun:Stats(owner)
    owner = owner or self.aimer or self:GetOwner()
    return DEFS.GetStats(self.def, owner ~= nil and owner.prefab or nil)
end

function SpellGun:GetRecoil()
    return DEFS.DecayRecoil(self:Stats(), self.recoil, GetTime() - self.recoiltime)
end

function SpellGun:GetSpread()
    local aimtime = self.aiming and (GetTime() - self.aimstart) or 0
    return DEFS.CalcSpread(self:Stats(), aimtime, self:GetRecoil())
end

---------------------------------------------------------------------------
-- Поза прицеливания: та же система, что у Уиллоу (channelcast).
-- Персонаж держит оружие в вытянутой руке, смотрит на мышку и может ходить
-- в любую сторону, не разворачиваясь (стрейф).

function SpellGun:IsPosing(owner)
    local caster = owner ~= nil and owner.components.channelcaster or nil
    return caster ~= nil and caster:IsChannelingItem(self.inst)
end

-- Замедление прицела. Система позы сама даёт x2/3, поэтому делим на него,
-- чтобы итоговая скорость была ровно move_mult.
function SpellGun:UpdateAimSpeed(owner)
    if not self.aiming or owner == nil or not owner:IsValid() or owner.components.locomotor == nil then
        return
    end
    local mult = self:Stats(owner).move_mult
    if self:IsPosing(owner) then
        mult = math.min(1, mult / (TUNING.CHANNELCAST_SPEED_MOD or 1))
    end
    owner.components.locomotor:SetExternalSpeedMultiplier(self.inst, SPEED_KEY, mult)
end

-- Картинка оружия в руке: в позе прицеливания — вертикальная прицельная версия (если нарисована;
-- ванильные картинки и так вертикальные), иначе обычная. Только пока оружие в руке у этого персонажа.
-- Имя символа в руке; у оружия с разгоном к нему добавляется номер уровня.
function SpellGun:HeldSymbol(aim)
    local def = self.def
    local sym = aim and def.swap_symbol_aim or def.swap_symbol
    if def.stack ~= nil then
        sym = sym .. "_" .. self.level
    end
    return sym
end

function SpellGun:SetHeldArt(owner, aim)
    local def = self.def
    if def == nil or def.swap_symbol_aim == nil or owner == nil or not owner:IsValid() then return end
    local inv = owner.components.inventory
    if inv == nil or inv:GetEquippedItem(EQUIPSLOTS.HANDS) ~= self.inst then return end
    owner.AnimState:OverrideSymbol("swap_object", def.swap_build, self:HeldSymbol(aim))
end

---------------------------------------------------------------------------
-- Разгон (def.stack): каждые stack.hits попаданий — уровень выше (до max_level),
-- каждый уровень даёт +planar_step планарного урона сверх первого. decay_time секунд
-- без попаданий — уровень ниже. Плюс рассудок: def.sanity_kill / sanity_kill_boss за убийство.

function SpellGun:GetPlanarBonus()
    local st = self.def ~= nil and self.def.stack or nil
    return st ~= nil and (self.level - 1) * st.planar_step or 0
end

function SpellGun:SetLevel(level)
    if level == self.level then return end
    Log("server: stack level", self.level, "->", level)
    local st = self.def.stack
    local sound = level > self.level and st.sound_up or st.sound_down
    self.level = level
    local owner = self:GetOwner()
    local emitter = owner ~= nil and owner.SoundEmitter or self.inst.SoundEmitter
    if sound ~= nil and emitter ~= nil then
        emitter:PlaySound(sound)
    end
    if self:IsHeldBy(owner) then
        self:SetHeldArt(owner, self:IsPosing(owner))
    end
end

function SpellGun:CancelDecay()
    if self.decaytask ~= nil then
        self.decaytask:Cancel()
        self.decaytask = nil
    end
end

function SpellGun:ScheduleDecay()
    self:CancelDecay()
    if self.level > 1 then
        self.decaytask = self.inst:DoTaskInTime(self.def.stack.decay_time, function()
            self.decaytask = nil
            self.hits = 0
            self:SetLevel(self.level - 1)
            self:ScheduleDecay()
        end)
    end
end

-- Вызывается пулей этого оружия при попадании (killed — цель умерла от этого попадания)
function SpellGun:OnBulletHit(owner, target, killed, is_epic)
    local def = self.def
    local st = def.stack
    if st ~= nil then
        self.hits = self.hits + 1
        if self.hits >= st.hits then
            self.hits = 0
            self:SetLevel(math.min(st.max_level, self.level + 1))
        end
        self:ScheduleDecay()
    end
    if killed and owner ~= nil and owner:IsValid() and owner.components.sanity ~= nil then
        local epic = is_epic ~= nil and is_epic or (target ~= nil and target:IsValid() and target:HasTag("epic"))
        local delta = epic and def.sanity_kill_boss or def.sanity_kill
        if delta ~= nil then
            owner.components.sanity:DoDelta(delta)
        end
    end
end

-- Включает позу, если персонаж свободен (стоит или идёт). Вызывается при начале
-- прицеливания и периодически: любое другое действие (удар, подбор предмета)
-- сбрасывает позу, и после него она должна вернуться сама.
local function IsRiding(owner)
    return owner.components.rider ~= nil and owner.components.rider:IsRiding()
end

function SpellGun:TryPose(owner)
    -- У анимаций верхом (отдельный набор) нет поз channelcast: в позе всадник становится
    -- невидимым. Верхом стреляем без позы, а если сели в седло в позе — снимаем её.
    if IsRiding(owner) then
        if self:IsPosing(owner) then self:StopPose(owner) end
        return
    end
    if not self.aiming or self:IsPosing(owner) then return end
    local caster = owner.components.channelcaster
    local sg = owner.sg
    if caster == nil or sg == nil or not sg:HasAnyStateTag("idle", "running") or sg:HasStateTag("busy") then
        return
    end
    if self.inst.components.channelcastable == nil then
        -- компонент удаляется игрой при снятии оружия, поэтому добавляем при каждом прицеливании
        self.inst:AddComponent("channelcastable")
        self.inst.components.channelcastable:SetStrafing(true)
    end
    if caster:StartChanneling(self.inst) then
        Log("server: aim pose on")
        self:SetHeldArt(owner, true)
        if sg:HasStateTag("idle") then
            owner.AnimState:PlayAnimation("channelcast_idle_pre")
            sg:GoToState("idle", true)
        elseif sg:HasStateTag("running") then
            sg:GoToState("run") -- перевыбрать анимацию ходьбы
        end
    end
    self:UpdateAimSpeed(owner)
end

function SpellGun:StopPose(owner)
    if self:IsPosing(owner) then
        owner.components.channelcaster:StopChanneling()
        Log("server: aim pose off")
    end
    self:SetHeldArt(owner, false)
end

-- После прицеливания персонаж ещё DEFS.AIM_LINGER секунд идёт медленно
function SpellGun:ClearAimLinger(now_remove)
    if self.lingertask ~= nil then
        self.lingertask:Cancel()
        self.lingertask = nil
    end
    local owner = self.lingerowner
    self.lingerowner = nil
    if now_remove and owner ~= nil and owner:IsValid() and owner.components.locomotor ~= nil then
        owner.components.locomotor:RemoveExternalSpeedMultiplier(self.inst, SPEED_KEY)
    end
end

function SpellGun:StartAim(owner)
    if self.aiming then return end
    -- Если шлейф замедления висел на другом игроке, снимаем его сразу;
    -- на том же игроке множитель сразу перезапишется прицелом.
    self:ClearAimLinger(self.lingerowner ~= owner)
    self.aiming = true
    self.aimer = owner
    self.aimstart = GetTime()
    self:UpdateAimSpeed(owner)
    self:TryPose(owner)

    -- поза сорвалась (персонаж что-то сделал) — пересчитать скорость, потом вернуть позу
    self._onstopchannel = function()
        self:SetHeldArt(owner, false)
        self.inst:DoTaskInTime(0, function()
            self:UpdateAimSpeed(owner)
        end)
    end
    owner:ListenForEvent("stopchannelcast", self._onstopchannel)
    self.posetask = self.inst:DoPeriodicTask(0.25, function()
        if self.aiming and owner:IsValid() then
            self:TryPose(owner)
        end
    end)
end

function SpellGun:StopAim()
    if not self.aiming then return end
    local owner = self.aimer
    self.aiming = false
    self.aimer = nil
    if self.posetask ~= nil then
        self.posetask:Cancel()
        self.posetask = nil
    end
    if owner ~= nil and owner:IsValid() then
        if self._onstopchannel ~= nil then
            owner:RemoveEventCallback("stopchannelcast", self._onstopchannel)
        end
        self:StopPose(owner)
        local loco = owner.components.locomotor
        if loco ~= nil then
            loco:SetExternalSpeedMultiplier(self.inst, SPEED_KEY, self:Stats(owner).move_mult)
            self.lingerowner = owner
            self.lingertask = self.inst:DoTaskInTime(DEFS.AIM_LINGER, function()
                self.lingertask = nil
                self:ClearAimLinger(true)
            end)
        end
    end
    self._onstopchannel = nil
end

-- Дополнительное замедление после выстрела (умножается на замедление прицела)
function SpellGun:ApplyFireSlow(owner)
    local def = self:Stats(owner)
    if def.fire_move_mult == nil or owner.components.locomotor == nil then return end
    if self.fireslowowner ~= nil and self.fireslowowner ~= owner then
        self:ClearFireSlow()
    end
    owner.components.locomotor:SetExternalSpeedMultiplier(self.inst, FIRE_SPEED_KEY, def.fire_move_mult)
    self.fireslowowner = owner
    if self.fireslowtask ~= nil then
        self.fireslowtask:Cancel()
    end
    self.fireslowtask = self.inst:DoTaskInTime(def.fire_slow_time or 0.5, function()
        self.fireslowtask = nil
        self:ClearFireSlow()
    end)
end

function SpellGun:ClearFireSlow()
    if self.fireslowtask ~= nil then
        self.fireslowtask:Cancel()
        self.fireslowtask = nil
    end
    local owner = self.fireslowowner
    self.fireslowowner = nil
    if owner ~= nil and owner:IsValid() and owner.components.locomotor ~= nil then
        owner.components.locomotor:RemoveExternalSpeedMultiplier(self.inst, FIRE_SPEED_KEY)
    end
end

-- Поворачиваем персонажа к прицелу, если он стоит на месте
function SpellGun:FacePoint(owner, x, z)
    if owner.sg ~= nil and owner.sg:HasStateTag("moving") then return end
    if owner.sg ~= nil and owner.sg:HasStateTag("busy") then return end
    owner:ForceFacePoint(x, 0, z)
end

---------------------------------------------------------------------------
-- Перезарядка

function SpellGun:CancelReload()
    if self.reloadtask ~= nil then
        self.reloadtask:Cancel()
        self.reloadtask = nil
    end
    if self.reloading then
        self.reloading = false
        self:Sync()
    end
end

local function AmmoName(prefab)
    return STRINGS.NAMES[string.upper(prefab)] or prefab
end

-- Патроны лежат в окне оружия (слот 1), как у рогатки Волтера
function SpellGun:GetAmmoStack()
    local container = self.inst.components.container
    local item = container ~= nil and container:GetItemInSlot(1) or nil
    if item ~= nil and item.prefab == self.def.ammo then
        return item
    end
end

function SpellGun:CountAmmo()
    local item = self:GetAmmoStack()
    if item == nil then return 0 end
    return item.components.stackable ~= nil and item.components.stackable:StackSize() or 1
end

-- Забирает до n патронов из окна, возвращает сколько забрал
function SpellGun:TakeAmmo(n)
    local item = self:GetAmmoStack()
    if item == nil or n <= 0 then return 0 end
    local have = self:CountAmmo()
    if n >= have then
        local removed = self.inst.components.container:RemoveItem(item, true)
        if removed ~= nil then removed:Remove() end
        return have
    end
    item.components.stackable:Get(n):Remove()
    return n
end

function SpellGun:StartReload(owner, manual)
    if self.reloading then return end
    local def = self:Stats(owner)
    if self.rounds >= def.capacity then
        if manual then self:Say(owner, STRINGS.SPELLGUN.LOADED) end
        return
    end

    local count = self:CountAmmo()
    Log("server: StartReload", def.id, "ammo in gun slot =", count)
    if count <= 0 then
        if owner.SoundEmitter ~= nil then
            owner.SoundEmitter:PlaySound("dontstarve/characters/walter/slingshot/no_ammo")
        end
        self:Say(owner, string.format(STRINGS.SPELLGUN.OUT_OF_AMMO, AmmoName(def.ammo)), manual)
        return
    end

    self.reloading = true
    self.reloadstart = GetTime()
    self:Sync()
    if owner.SoundEmitter ~= nil then
        owner.SoundEmitter:PlaySound(def.sound_reload or DEFS.SOUND_RELOAD)
    end

    self.reloadtask = self.inst:DoTaskInTime(def.reload, function()
        self.reloadtask = nil
        self.reloading = false
        if self:IsHeldBy(owner) then
            local need = def.capacity - self.rounds
            local n = self:TakeAmmo(need)
            if n > 0 then
                self.rounds = self.rounds + n
                if owner.SoundEmitter ~= nil then
                    owner.SoundEmitter:PlaySound(def.sound_ready or DEFS.SOUND_READY)
                end
            end
        end
        self:Sync()
    end)
end

---------------------------------------------------------------------------
-- Выстрел

function SpellGun:Fire(owner, x, z)
    local def = self:Stats(owner)
    if self.reloading then
        Log("server: Fire rejected, reloading")
        return
    end

    local now = GetTime()
    if now - self.lastfire < def.interval - 0.05 then
        Log("server: Fire rejected, cooldown")
        return
    end

    if self.rounds <= 0 then
        Log("server: Fire with empty magazine -> reload")
        self:StartReload(owner, false)
        return
    end

    local spread = self:GetSpread()
    Log("server: FIRE", def.id, "spread =", spread, "rounds left =", self.rounds - 1)

    self.lastfire = now
    self.rounds = self.rounds - 1
    self.recoil = self:GetRecoil() + def.recoil
    self.recoiltime = now
    -- выстрел сбивает прицел: часть сведения теряется, конус снова расширяется
    if self.aiming then
        self.aimstart = DEFS.KickAimStart(def, self.aimstart, now)
    end
    self:Sync()

    local px, py, pz = owner.Transform:GetWorldPosition()
    local angle
    if (x - px) * (x - px) + (z - pz) * (z - pz) < 0.01 then
        angle = owner.Transform:GetRotation()
    else
        angle = owner:GetAngleToPoint(x, 0, z)
        self:FacePoint(owner, x, z)
    end

    -- Разброс: любое направление внутри конуса, нарисованного линиями прицела, равновероятно
    local half = spread * 0.5
    angle = angle + (math.random() * 2 - 1) * half

    local rad = angle * DEGREES
    local bullet = SpawnPrefab(def.id .. "_bullet")
    Log("server: bullet spawned =", bullet)
    if bullet ~= nil then
        bullet.Transform:SetPosition(px + math.cos(rad) * 0.9, 0, pz - math.sin(rad) * 0.9)
        bullet.accuracy = DEFS.Accuracy(def, spread) -- для урона по точности (def.aim_scaling)
        bullet:Launch(owner, self.inst, angle, self.def, def.damage_mult)
    end

    if owner.SoundEmitter ~= nil and def.sound ~= nil then
        owner.SoundEmitter:PlaySound(def.sound)
    end
    if def.sanity_shot ~= nil and owner.components.sanity ~= nil then
        owner.components.sanity:DoDelta(def.sanity_shot, true) -- true: без звука и мигания на каждый выстрел
    end
    self:ApplyFireSlow(owner)

    -- Отдача без анимации тела: дымок у ствола и толчок камеры
    local puff = SpawnPrefab("small_puff")
    if puff ~= nil then
        puff.Transform:SetPosition(px + math.cos(rad) * 1.1, 0, pz - math.sin(rad) * 1.1)
    end
    if (def.shake or 0) > 0 and owner.ShakeCamera ~= nil then
        owner:ShakeCamera(CAMERASHAKE.FULL, 0.2, 0.02, def.shake)
    end

    local empty = self.rounds <= 0

    -- Тратим прочность последним: при поломке предмет удаляется
    if self.inst.components.finiteuses ~= nil then
        self.inst.components.finiteuses:Use(1)
    end

    if empty and self.inst:IsValid() then
        self:StartReload(owner, false)
    end
end

---------------------------------------------------------------------------

function SpellGun:OnUnequip()
    self:StopAim()
    self:ClearFireSlow()
    self:CancelReload()
end

function SpellGun:OnRemoveFromEntity()
    self:CancelDecay()
    self:StopAim()
    self:ClearAimLinger(true)
    self:ClearFireSlow()
    self:CancelReload()
end

SpellGun.OnRemoveEntity = SpellGun.OnRemoveFromEntity

function SpellGun:OnSave()
    return { rounds = self.rounds }
end

function SpellGun:OnLoad(data)
    if data ~= nil and self.def ~= nil then
        self.rounds = math.max(0, math.min(data.rounds or 0, self.def.capacity))
        self:Sync()
    end
end

return SpellGun
