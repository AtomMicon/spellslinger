-- Доступ к глобальным переменным игры без префикса GLOBAL.
GLOBAL.setmetatable(env, { __index = function(t, k) return GLOBAL.rawget(GLOBAL, k) end })

PrefabFiles =
{
    "spellgun_weapons",
    "spellgun_ammo",
    "spellgun_bullet",
    "spellgun_aimline",
}

local DEFS = require("spellgun_defs")

---------------------------------------------------------------------------
-- Настройки
---------------------------------------------------------------------------
-- урон каждой пушки отдельно (множитель)
TUNING.SPELLGUN_DAMAGE =
{
    spellgun_handcannon = GetModConfigData("dmg_handcannon") or 1,
    spellgun_revolver   = GetModConfigData("dmg_revolver") or 1,
    spellgun_repeater   = GetModConfigData("dmg_repeater") or 1,
    spellgun_lunarrifle = GetModConfigData("dmg_lunarrifle") or 1,
}
TUNING.SPELLGUN_USES_MULT    = GetModConfigData("uses_mult") or 1
TUNING.SPELLGUN_GUN_COST     = GetModConfigData("gun_cost") or 1   -- множитель ингредиентов пушек
TUNING.SPELLGUN_AMMO_COST    = GetModConfigData("ammo_cost") or 1  -- больше — меньше патронов за крафт
-- какая доля замедления при прицеливании остаётся: 1 — как задумано, 0 — без замедления
TUNING.SPELLGUN_AIM_SLOW     = GetModConfigData("aim_slow") or 1
-- после выстрела: "stop" — стоит, "slow" — идёт медленно, "none" — без замедления
TUNING.SPELLGUN_FIRE_SLOW    = GetModConfigData("fire_slow") or "stop"
TUNING.SPELLGUN_MELEE_DAMAGE = 17 -- удар прикладом (ЛКМ без прицеливания), прочность не тратит

-- Диагностика: пишет шаги в client_log.txt / server_log.txt с префиксом [Don't Stop Shooting]
TUNING.SPELLGUN_DEBUG = GetModConfigData("debug") == true
local function Log(...)
    if TUNING.SPELLGUN_DEBUG then
        print("[Don't Stop Shooting]", ...)
    end
end
GLOBAL.rawset(GLOBAL, "SpellgunLog", Log)
Log("modmain loaded; dedicated =", TheNet:IsDedicated(), "mastersim =", TheNet:GetIsMasterSimulation())

---------------------------------------------------------------------------
-- Поза прицеливания с прямой рукой
---------------------------------------------------------------------------
-- Игра включает позу Уиллоу и сама проигрывает анимации channelcast_*. Их имена прописаны
-- во многих местах стейтграфа, поэтому подменяем их на уровне AnimState: если у персонажа
-- в руке огнестрел со своей прицельной картинкой, вместо channelcast_X играет spellgun_aim_X
-- (anim/player_spellgun_aim.zip, собирается tools/makeaimanim.js).
Assets =
{
    Asset("ANIM", "anim/player_spellgun_aim.zip"),
}

-- Свои иконки оружия: грузим сразу (меню крафта) и регистрируем, чтобы их находили
-- таблички, ящики-витрины и прочее, что ищет картинку предмета по имени.
local function RegisterIcon(def)
    if def.image_atlas ~= nil then
        table.insert(Assets, Asset("ATLAS", def.image_atlas))
        table.insert(Assets, Asset("IMAGE", (def.image_atlas:gsub("%.xml$", ".tex"))))
        RegisterInventoryItemAtlas(resolvefilepath(def.image_atlas), def.image .. ".tex")
    end
end
for _, def in ipairs(DEFS.WEAPONS) do RegisterIcon(def) end
for _, def in pairs(DEFS.AMMO) do RegisterIcon(def) end

local AIM_ANIMS =
{
    channelcast_idle_pre = "spellgun_aim_idle_pre",
    channelcast_idle     = "spellgun_aim_idle",
    channelcast_idle_pst = "spellgun_aim_idle_pst",
    channelcast_walk_pre = "spellgun_aim_walk_pre",
    channelcast_walk     = "spellgun_aim_walk",
    channelcast_walk_pst = "spellgun_aim_walk_pst",
}
local aim_players = setmetatable({}, { __mode = "k" }) -- AnimState -> игрок

local function RemapAim(animstate, anim)
    local player = aim_players[animstate]
    local new = AIM_ANIMS[anim]
    if new == nil or player == nil or not player:IsValid() or player.replica.inventory == nil then
        return anim
    end
    local item = player.replica.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    if item ~= nil and item:HasTag("spellgun_aimpose") then
        return new
    end
    return anim
end

local aim_hooked = false
local function HookAimAnims(inst)
    if aim_hooked then return end
    aim_hooked = true
    local mt = GLOBAL.getmetatable(inst.AnimState)
    local methods = mt ~= nil and mt.__index or nil
    if type(methods) ~= "table" or methods.PlayAnimation == nil or methods.PushAnimation == nil then
        Log("aim pose: AnimState methods not reachable, keeping the vanilla pose")
        return
    end
    local PlayAnimation, PushAnimation = methods.PlayAnimation, methods.PushAnimation
    methods.PlayAnimation = function(self, anim, ...)
        return PlayAnimation(self, RemapAim(self, anim), ...)
    end
    methods.PushAnimation = function(self, anim, ...)
        return PushAnimation(self, RemapAim(self, anim), ...)
    end
    -- стейтграф бега проверяет «уже играет channelcast_walk?» — отвечаем с учётом подмены
    local IsCurrentAnimation = methods.IsCurrentAnimation
    if IsCurrentAnimation ~= nil then
        methods.IsCurrentAnimation = function(self, anim, ...)
            return IsCurrentAnimation(self, RemapAim(self, anim), ...)
        end
    end
    Log("aim pose: AnimState hooked")
end

AddPlayerPostInit(function(inst)
    if inst.AnimState ~= nil then
        HookAimAnims(inst)
        aim_players[inst.AnimState] = inst
    end
end)

---------------------------------------------------------------------------
-- Строки и рецепты
---------------------------------------------------------------------------
local function MakeIngredients(list, mult)
    local ret = {}
    for _, v in ipairs(list) do
        table.insert(ret, Ingredient(v[1], math.max(1, math.floor(v[2] * (mult or 1) + 0.5))))
    end
    return ret
end

-- Рецепты кузней (теневой/лунной), как у ванильного снаряжения: только у станка,
-- во вкладке станка, без изучения. Остальное — во вкладке «Оружие».
local function AddModRecipe(name, def, extra)
    local config =
    {
        image = def.image .. ".tex",
        atlas = def.image_atlas, -- своя иконка (nil = ванильная)
        numtogive = extra and extra.numtogive or nil,
    }
    local filters = { "WEAPONS" }
    if def.station_tag ~= nil then
        config.station_tag = def.station_tag
        config.nounlock = true
        filters = nil
    end
    AddRecipe2(name, MakeIngredients(def.ingredients, extra and extra.cost or nil), TECH[def.tech], config, filters)
end

-- Язык: настройка language ("auto" — как в игре). Английский — в описаниях (spellgun_defs),
-- остальные — в spellgun_strings.lua.
local LANG = require("spellgun_strings")
local function PickLanguage()
    local want = GetModConfigData("language") or "auto"
    if want ~= "auto" and LANG[want] ~= nil then return want end
    local code = LOC ~= nil and LOC.GetLocaleCode ~= nil and LOC.GetLocaleCode() or "en"
    if code == "en" and LanguageTranslator ~= nil and LanguageTranslator.defaultlang ~= nil then
        code = LanguageTranslator.defaultlang -- язык из мода-перевода
    end
    return LANG.FROM_LOCALE[code] or "en"
end
local lang = PickLanguage()
Log("language =", lang)
STRINGS.SPELLGUN = LANG[lang].msg

local function AddStrings(key, def)
    local tr = LANG[lang].items ~= nil and LANG[lang].items[string.lower(key)] or nil
    if tr ~= nil then
        def = { name = tr.name, recipe_desc = tr.recipe_desc, describe = tr.describe, quotes = tr.quotes }
    end
    STRINGS.NAMES[key] = def.name
    STRINGS.RECIPE_DESC[key] = def.recipe_desc
    STRINGS.CHARACTERS.GENERIC.DESCRIBE[key] = def.describe
    for char, line in pairs(def.quotes or {}) do
        local speech = STRINGS.CHARACTERS[char]
        if speech ~= nil and speech.DESCRIBE ~= nil then
            speech.DESCRIBE[key] = line
        end
    end
end

for _, def in ipairs(DEFS.WEAPONS) do
    AddStrings(string.upper(def.id), def)
    AddModRecipe(def.id, def, { cost = TUNING.SPELLGUN_GUN_COST })
end

for name, def in pairs(DEFS.AMMO) do
    AddStrings(string.upper(name), def)
    -- дороже патроны — меньше штук за тот же рецепт
    local n = math.max(1, math.floor((def.numtogive or 1) / TUNING.SPELLGUN_AMMO_COST + 0.5))
    AddModRecipe(name, def, { numtogive = n })
end

---------------------------------------------------------------------------
-- Окно патронов (как у рогатки Волтера): один слот, принимает только свои патроны
---------------------------------------------------------------------------
local containers = require("containers")
for _, def in ipairs(DEFS.WEAPONS) do
    local ammo = def.ammo
    containers.params[def.id] =
    {
        widget =
        {
            slotpos = { Vector3(0, 32 + 4, 0) },
            slotbg = { { image = "slingshot_ammo_slot.tex" } },
            animbank = "ui_cookpot_1x2",
            animbuild = "ui_cookpot_1x2",
            pos = Vector3(0, 15, 0),
        },
        type = "hand_inv",
        excludefromcrafting = true,
        itemtestfn = function(container, item, slot)
            return item.prefab == ammo
        end,
    }
end
containers.MAXITEMSLOTS = math.max(containers.MAXITEMSLOTS, 1)

---------------------------------------------------------------------------
-- RPC: клиент сообщает о действиях, вся логика — на сервере
---------------------------------------------------------------------------
local function GetServerGun(player)
    if player == nil or not player:IsValid() or player:HasTag("playerghost") then
        return nil
    end
    if player.components.health ~= nil and player.components.health:IsDead() then
        return nil
    end
    local inv = player.components.inventory
    local item = inv ~= nil and inv:GetEquippedItem(EQUIPSLOTS.HANDS) or nil
    return item ~= nil and item.components.spellgun ~= nil and item or nil
end

local function IsNumber(x) return type(x) == "number" and x == x end

AddModRPCHandler(modname, "AimStart", function(player)
    local gun = GetServerGun(player)
    Log("server: AimStart from", player, "gun =", gun)
    if gun ~= nil then
        gun.components.spellgun:StartAim(player)
    end
end)

AddModRPCHandler(modname, "AimStop", function(player)
    local gun = GetServerGun(player)
    Log("server: AimStop from", player, "gun =", gun)
    if gun ~= nil then
        gun.components.spellgun:StopAim()
    end
end)

AddModRPCHandler(modname, "AimDir", function(player, x, z)
    if not (IsNumber(x) and IsNumber(z)) then return end
    local gun = GetServerGun(player)
    if gun ~= nil and gun.components.spellgun.aiming then
        gun.components.spellgun:FacePoint(player, x, z)
    end
end)

AddModRPCHandler(modname, "Fire", function(player, x, z)
    if not (IsNumber(x) and IsNumber(z)) then
        Log("server: Fire with bad coords", x, z)
        return
    end
    local gun = GetServerGun(player)
    Log("server: Fire from", player, "gun =", gun)
    if gun ~= nil then
        gun.components.spellgun:Fire(player, x, z)
    end
end)

AddModRPCHandler(modname, "Reload", function(player)
    local gun = GetServerGun(player)
    Log("server: Reload from", player, "gun =", gun)
    if gun ~= nil then
        gun.components.spellgun:StartReload(player, true)
    end
end)

---------------------------------------------------------------------------
-- Клиент: прицел, управление, HUD
---------------------------------------------------------------------------
if TheNet:IsDedicated() then
    return
end

local RELOAD_KEY = GLOBAL[GetModConfigData("reload_key") or "KEY_R"] or KEY_R

local function GetClientGun(player)
    if player == nil or player.replica.inventory == nil then return nil end
    local item = player.replica.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    return item ~= nil and item:HasTag("spellgun") and item.spellgun_def ~= nil and item or nil
end

-- Характеристики оружия в руках локального игрока (с бонусами персонажа)
local function ClientStats(gun)
    return DEFS.GetStats(gun.spellgun_def, ThePlayer ~= nil and ThePlayer.prefab or nil)
end

local function CanUseInput()
    if ThePlayer == nil or ThePlayer.HUD == nil or ThePlayer.HUD:HasInputFocus() then
        return false
    end
    local screen = TheFrontEnd:GetActiveScreen()
    return screen ~= nil and screen.name == "HUD"
end

local function Send(name, ...)
    SendModRPCToServer(GetModRPC(modname, name), ...)
end

-- Состояние кнопок мыши отслеживаем сами по событиям
local mouse_down = {}
local function IsMouseHeld(button)
    return mouse_down[button] == true
end

-- Состояние прицеливания локального игрока
local aim =
{
    active = false,
    gun = nil,
    start = 0,
    recoil = 0,
    recoiltime = 0,
    lines = {},
    task = nil,
    lastdir = 0,
    lastshot = -100,
    firetask = nil,
    pendingtask = nil,
}

local COLOUR_WIDE  = { 1, 0.35, 0.1, 0.75 }
local COLOUR_TIGHT = { 1, 0.9, 0.35, 1 }
-- Размер стрелок прицела: как у полностью натянутой рогатки Волтера, одинаковый для всего оружия
local LINE_SCALE_X = 1.5
local LINE_SCALE_Y = 1.2

local function CurrentSpread(def)
    local now = GetTime()
    local recoil = DEFS.DecayRecoil(def, aim.recoil, now - aim.recoiltime)
    return DEFS.CalcSpread(def, now - aim.start, recoil)
end

local function StopFiring()
    if aim.firetask ~= nil then
        aim.firetask:Cancel()
        aim.firetask = nil
    end
    if aim.pendingtask ~= nil then
        aim.pendingtask:Cancel()
        aim.pendingtask = nil
    end
end

local function RemoveLines()
    for _, line in ipairs(aim.lines) do
        if line:IsValid() then line:Remove() end
    end
    aim.lines = {}
end

local AIM_SOUND_NAME = "spellgun_aim"
local function StopAimSound()
    local player = ThePlayer
    if player ~= nil and player.SoundEmitter ~= nil then
        player.SoundEmitter:KillSound(AIM_SOUND_NAME)
    end
end

local function AimStop(reason)
    if not aim.active then return end
    Log("client: AimStop, reason =", reason or "?")
    aim.active = false
    aim.gun = nil
    StopAimSound()
    StopFiring()
    RemoveLines()
    if aim.task ~= nil then
        aim.task:Cancel()
        aim.task = nil
    end
    Send("AimStop")
end

local function SendShot()
    local gun = aim.gun
    if gun == nil or not gun:IsValid() then
        Log("client: SendShot skipped, no gun")
        return
    end
    local pos = TheInput:GetWorldPosition()
    if pos == nil then
        Log("client: SendShot skipped, no mouse world position")
        return
    end

    local def = ClientStats(gun)
    local now = GetTime()
    aim.lastshot = now
    Log("client: Fire ->", pos.x, pos.z, "rounds =", gun._spellgun_rounds:value())
    Send("Fire", pos.x, pos.z)

    -- предсказываем отдачу, чтобы прицел реагировал без задержки сети
    if gun._spellgun_rounds:value() > 0 and not gun._spellgun_reloading:value() then
        aim.recoil = DEFS.DecayRecoil(def, aim.recoil, now - aim.recoiltime) + def.recoil
        aim.recoiltime = now
        aim.start = DEFS.KickAimStart(def, aim.start, now)
    end
end

local function AutoFireTick()
    if not aim.active or not IsMouseHeld(MOUSEBUTTON_LEFT) then
        StopFiring()
        return
    end
    SendShot()
end

local function StartFiring()
    if not aim.active or aim.gun == nil then
        Log("client: StartFiring ignored, aiming =", aim.active)
        return
    end
    local def = ClientStats(aim.gun)
    if aim.firetask ~= nil then return end -- очередь уже идёт
    StopFiring()

    local wait = def.interval - (GetTime() - aim.lastshot)
    if def.auto then
        aim.firetask = TheWorld:DoPeriodicTask(def.interval, AutoFireTick, math.max(0, wait))
    elseif wait <= 0 then
        SendShot()
    elseif wait < 0.3 then
        -- клик чуть раньше времени — выстрелим, как только будет можно
        aim.pendingtask = TheWorld:DoTaskInTime(wait, function()
            aim.pendingtask = nil
            if aim.active then SendShot() end
        end)
    end
end

-- Звук наведения (треск катушки, как у станка снастей) играет, пока конус сужается,
-- и замолкает, когда прицел сведён. Слышит только сам стрелок (звук на его клиенте).
-- Пока идёт стрельба, молчит: иначе картечница трещала бы без остановки.
local function AimSound(player, gun, def, k)
    local sound = gun.spellgun_def.sound_aim
    if sound == nil then sound = DEFS.SOUND_AIM end
    if not sound or player.SoundEmitter == nil then return end
    local firing = aim.firetask ~= nil or GetTime() - aim.lastshot < def.interval + 0.15
    local want = k > 0.02 and not firing
    -- def.sound_full — один раз, когда прицел свёлся полностью (у винтовки — заряд, как у WX-78)
    local full = k <= 0.02
    if full and not aim.wasfull and gun.spellgun_def.sound_full ~= nil then
        player.SoundEmitter:PlaySound(gun.spellgun_def.sound_full)
    end
    aim.wasfull = full
    local playing = player.SoundEmitter:PlayingSound(AIM_SOUND_NAME)
    if want and not playing then
        player.SoundEmitter:PlaySound(sound, AIM_SOUND_NAME, DEFS.SOUND_AIM_VOLUME)
    elseif not want and playing then
        player.SoundEmitter:KillSound(AIM_SOUND_NAME)
    end
end

local function AimUpdate()
    local player = ThePlayer
    local gun = GetClientGun(player)
    if not aim.active then return end
    if gun == nil or gun ~= aim.gun then
        AimStop("gun unequipped")
        return
    elseif player:HasTag("playerghost") then
        AimStop("ghost")
        return
    elseif not IsMouseHeld(MOUSEBUTTON_RIGHT) then
        AimStop("RMB released")
        return
    end

    local def = ClientStats(gun)
    local pos = TheInput:GetWorldPosition()
    if pos == nil then return end

    local x, y, z = player.Transform:GetWorldPosition()
    local angle = player:GetAngleToPoint(pos.x, 0, pos.z)
    local spread = CurrentSpread(def)

    local span = def.spread_hip - def.spread_aim
    local k = span > 0 and (spread - def.spread_aim) / span or 0
    local r = Lerp(COLOUR_TIGHT[1], COLOUR_WIDE[1], k)
    local g = Lerp(COLOUR_TIGHT[2], COLOUR_WIDE[2], k)
    local b = Lerp(COLOUR_TIGHT[3], COLOUR_WIDE[3], k)
    local a = Lerp(COLOUR_TIGHT[4], COLOUR_WIDE[4], k)

    AimSound(player, gun, def, k)

    local half = spread * 0.5
    local offsets = { half, -half }
    for i, line in ipairs(aim.lines) do
        line.Transform:SetPosition(x, 0, z)
        line.Transform:SetRotation(angle + offsets[i])
        line.AnimState:SetScale(LINE_SCALE_X, LINE_SCALE_Y)
        line.AnimState:SetMultColour(r, g, b, a)
    end

    -- поворот персонажа к прицелу
    local moving = player.sg ~= nil and player.sg:HasStateTag("moving")
    if player.sg ~= nil and not moving and not player.sg:HasStateTag("busy") then
        player.Transform:SetRotation(angle)
    end
    local now = GetTime()
    if now - aim.lastdir > 0.1 then
        aim.lastdir = now
        Send("AimDir", pos.x, pos.z)
    end
end

local function AimStart(source)
    local gun = GetClientGun(ThePlayer)
    if aim.active then return end
    if gun == nil then
        Log("client: AimStart ignored, no spellgun equipped (source =", source, ")")
        return
    end
    Log("client: AimStart, gun =", gun, "source =", source)
    aim.active = true
    aim.gun = gun
    aim.start = GetTime()
    aim.wasfull = false

    RemoveLines()
    for i = 1, 2 do
        local line = SpawnPrefab("spellgun_aimline")
        if line ~= nil then
            table.insert(aim.lines, line)
        end
    end

    Send("AimStart")
    AimUpdate()
    if aim.active then
        aim.task = TheWorld:DoPeriodicTask(FRAMES, AimUpdate)
    end
end

-- Есть ли у игры своё действие ПКМ по объекту под курсором (сесть на бифало, слезть —
-- ПКМ по себе и т.п.). Тогда ПКМ работает как в ванили, а не включает прицел.
local function HasWorldRightAction(player)
    local pc = player ~= nil and player.components.playercontroller or nil
    if pc == nil or pc.GetRightMouseAction == nil then return false end
    local act = pc:GetRightMouseAction()
    return act ~= nil and act.target ~= nil
end

local function CanStartAimClick(player)
    if player == nil or GetClientGun(player) == nil or HasWorldRightAction(player) then
        return false
    end
    local pc = player.components.playercontroller
    if pc ~= nil and (pc.placer_recipe ~= nil or pc.deployplacer ~= nil) then
        return false
    end
    local inv = player.replica.inventory
    if inv ~= nil and inv:GetActiveItem() ~= nil then
        return false
    end
    return true
end

-- ПКМ с огнестрелом в руках = прицеливание; ЛКМ во время прицеливания = выстрел
AddComponentPostInit("playercontroller", function(self)
    local _OnRightClick = self.OnRightClick
    self.OnRightClick = function(self, down)
        if self.inst == ThePlayer then
            if not down then
                AimStop("RMB up (controller)")
            elseif CanStartAimClick(self.inst) then
                mouse_down[MOUSEBUTTON_RIGHT] = true
                AimStart("playercontroller")
                return -- не даём сработать обычному действию ПКМ
            end
        end
        return _OnRightClick(self, down)
    end

    local _OnLeftClick = self.OnLeftClick
    self.OnLeftClick = function(self, down)
        if self.inst == ThePlayer and aim.active then
            if down then
                mouse_down[MOUSEBUTTON_LEFT] = true
                StartFiring()
            else
                StopFiring()
            end
            return -- не даём персонажу идти/бить по клику
        end
        return _OnLeftClick(self, down)
    end
    Log("client: playercontroller hooked for", self.inst)
end)

-- Второй путь ввода: «сырые» события мыши (срабатывают, даже если
-- другой мод перехватил управление персонажем)
TheInput:AddMouseButtonHandler(function(button, down, x, y)
    if button ~= MOUSEBUTTON_LEFT and button ~= MOUSEBUTTON_RIGHT then return end
    mouse_down[button] = down and true or nil
    if not down then
        if button == MOUSEBUTTON_RIGHT then
            AimStop("RMB up (raw)")
        else
            StopFiring()
        end
        return
    end
    if not CanUseInput() or TheInput:GetHUDEntityUnderMouse() ~= nil then return end
    if button == MOUSEBUTTON_RIGHT then
        if CanStartAimClick(ThePlayer) then
            AimStart("raw mouse")
        end
    elseif aim.active then
        StartFiring()
    end
end)

TheInput:AddKeyDownHandler(RELOAD_KEY, function()
    if CanUseInput() and GetClientGun(ThePlayer) ~= nil then
        Send("Reload")
    end
end)

-- Индикатор магазина — часть окна патронов над слотом руки (как у рогатки Волтера).
-- Над слотом с запасом — ряд патронов магазина: заряженные яркие, израсходованные тёмные.
-- Во время перезарядки патроны загораются по одному. У всего оружия одинаковые жёлтые шарики
-- (иконка золотого снаряда рогатки). Магазин больше 10 — только число, шрифтом счётчика стопки.
local MAG_PIPS_MAX = 10   -- больше патронов — показываем числом
local PIP_ATLAS_TEX = "slingshotammo_gold.tex"
local PIP_SIZE = 26
local PIP_STEP = 19
local PIP_FULL  = { 1, 1, 1, 1 }
local PIP_EMPTY = { 0.18, 0.16, 0.14, 0.75 }
local PIP_LOAD  = { 1, 0.85, 0.55, 1 }

AddClassPostConstruct("widgets/containerwidget", function(self)
    local Widget = require("widgets/widget")
    local Image = require("widgets/image")
    local Text = require("widgets/text")

    local function KillMag(w)
        if w.spellgun_mag ~= nil then
            w.spellgun_mag:Kill()
            w.spellgun_mag = nil
        end
    end

    local function BuildMag(w, gun)
        local def = gun.spellgun_def
        local tex = PIP_ATLAS_TEX
        local atlas = GetInventoryItemAtlas(tex)

        local slot = w.inv ~= nil and w.inv[1] or nil
        local sp = slot ~= nil and slot:GetPosition() or Vector3(0, 36, 0)
        local mag = w:AddChild(Widget("spellgun_mag"))
        mag:SetPosition(sp.x, sp.y + 54)
        w.spellgun_mag = mag

        local pips, count = {}, nil
        local capacity = def.capacity
        if capacity <= MAG_PIPS_MAX then
            local x0 = -(capacity - 1) * PIP_STEP / 2
            for i = 1, capacity do
                local pip = mag:AddChild(Image(atlas, tex))
                pip:SetSize(PIP_SIZE, PIP_SIZE)
                pip:SetPosition(x0 + (i - 1) * PIP_STEP, 0)
                pips[i] = pip
            end
        else
            count = mag:AddChild(Text(NUMBERFONT, 36))
        end

        local reload_start = nil
        local function Update()
            if not gun:IsValid() or gun._spellgun_rounds == nil then return end
            local rounds = gun._spellgun_rounds:value()
            local reloading = gun._spellgun_reloading:value()
            if reloading and reload_start == nil then
                reload_start = GetTime()
            elseif not reloading then
                reload_start = nil
            end
            -- сколько патронов «уже вставлено» по ходу перезарядки (только для вида)
            local shown = rounds
            if reload_start ~= nil then
                local stats = ClientStats(gun)
                local k = math.min(1, (GetTime() - reload_start) / math.max(0.1, stats.reload))
                shown = rounds + math.floor((capacity - rounds) * k)
            end
            if count ~= nil then
                count:SetString(tostring(shown))
                local c = reload_start ~= nil and PIP_LOAD or (rounds > 0 and PIP_FULL or { 0.6, 0.25, 0.2, 1 })
                count:SetColour(c[1], c[2], c[3], c[4])
            else
                for i, pip in ipairs(pips) do
                    local c = i <= rounds and PIP_FULL or (i <= shown and PIP_LOAD or PIP_EMPTY)
                    pip:SetTint(c[1], c[2], c[3], c[4])
                end
            end
        end
        Update()
        mag.inst:DoPeriodicTask(FRAMES * 2, Update)
    end

    local _Open = self.Open
    self.Open = function(w, container, doer, ...)
        _Open(w, container, doer, ...)
        KillMag(w)
        if container ~= nil and container:HasTag("spellgun") and container.spellgun_def ~= nil then
            BuildMag(w, container)
        end
    end

    local _Close = self.Close
    self.Close = function(w, ...)
        KillMag(w)
        return _Close(w, ...)
    end
end)
