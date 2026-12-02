-- Все цифры баланса и описания оружия/патронов. Общий файл для сервера и клиента.
--
-- Поля оружия:
--   uses        — прочность: сколько выстрелов до поломки
--   forge       — материал ремонта (VOIDCLOTH / LUNARPLANT): при 0% оружие не исчезает,
--                 а становится сломанным и чинится соответствующим набором
--   capacity    — патронов в магазине
--   reload      — время перезарядки, сек
--   interval    — минимальный интервал между выстрелами, сек
--   auto        — стреляет очередью, пока зажата ЛКМ
--   damage      — физический урон за попадание
--   planar      — планарный урон (важен против планарных существ)
--   bonus_vs    — тег цели, против которой урон x1.1 (как у теневого/лунного снаряжения)
--   pierce      — сколько целей пробивает снаряд
--   speed/range — скорость и дальность снаряда
--   spread_hip  — разброс (полный угол, градусы) в начале прицеливания
--   spread_aim  — разброс после полного сведения
--   aim_time    — сколько секунд нужно держать ПКМ до полного сведения
--   recoil      — на сколько градусов расширяется разброс после выстрела
--   recover     — сколько градусов отдачи гасится за секунду
--   kick        — какая доля сведения прицела теряется при выстреле (0..1): 1 = конус снова
--                 раскрывается полностью, 0.1 = чуть-чуть (для очередей)
--   sound_reload / sound_ready — звук начала перезарядки и готовности (по умолчанию общие)
--   sound_aim — звук наведения (петля), пока конус сужается (по умолчанию общий, false = без него)
--   sound_full — звук один раз, когда прицел свёлся полностью (слышит только стрелок)
--   move_mult   — множитель скорости ходьбы во время прицеливания
--   fire_move_mult / fire_slow_time — дополнительное замедление после каждого выстрела
--                 (умножается на move_mult; 0 — стоит на месте) и сколько секунд оно держится
--   shake       — сила толчка камеры при выстреле
--
-- Тексты: name / recipe_desc / describe (общая реплика), quotes — реплики отдельных персонажей.

local D = {}

D.AMMO =
{
    spellgun_ammo_powder =
    {
        name = "Powder Puff",
        recipe_desc = "Not the kind you put on your nose.",
        describe = "Fluffy? No. Explosive? Very.",
        quotes =
        {
            WILLOW = "Cute AND combustible. My type.",
            WICKERBOTTOM = "Saltpetre, charcoal and stone. Hardly a cosmetic.",
            WX78 = "LOW-GRADE BOOM PELLET. IT WILL SUFFICE",
        },
        -- Своя графика (art/materials/powder_puff.json): иконка, патрон на земле, пуля в полёте.
        -- Без этих полей используется снаряд рогатки (symbol).
        image = "spellgun_ammo_powder",
        image_atlas = "images/inventoryimages/spellgun_ammo_powder.xml",
        bank = "spellgun_ammo_powder", build = "spellgun_ammo_powder", anim = "idle",
        ground_scale = 0.8, -- на земле та же картинка, что в инвентаре
        bullet_anim = "bullet", bullet_art_scale = 0.55, -- к камере, 12 направлений (bullet_0 … bullet_11)
        ingredients = { { "nitre", 1 }, { "charcoal", 1 }, { "rocks", 1 } },
        numtogive = 2,
        tech = "SCIENCE_TWO",
    },
    spellgun_ammo_brass =
    {
        name = "Brass Tacks",
        recipe_desc = "Time to get down to business.",
        describe = "Let's get down to brass tacks.",
        quotes =
        {
            WALTER = "Shiny! Mom said never to put these in my mouth.",
            WAXWELL = "Gold, wasted on bullets. How very like me.",
            WOLFGANG = "Tiny shiny bullets. Wolfgang has tiny shiny fingers for them!",
        },
        -- Своя графика (art/materials/brass_tacks.json): иконка = патрон на земле, пуля в полёте.
        image = "spellgun_ammo_brass",
        image_atlas = "images/inventoryimages/spellgun_ammo_brass.xml",
        bank = "spellgun_ammo_brass", build = "spellgun_ammo_brass", anim = "idle",
        ground_scale = 0.6,
        bullet_anim = "bullet", bullet_art_scale = 0.37,
        ingredients = { { "gunpowder", 1 }, { "goldnugget", 1 } },
        numtogive = 12, -- два магазина револьвера
        tech = "SCIENCE_TWO",
    },
    spellgun_ammo_shadow =
    {
        name = "Dark Shot",
        recipe_desc = "Aiming is optional. Volume is not.",
        describe = "Worth a try. A dozen tries, actually.",
        quotes =
        {
            WAXWELL = "Fuel and fury. Two of my favourite things.",
            WENDY = "Every shot is a shot in the dark, really.",
            WILLOW = "They whisper when you load them. Rude.",
        },
        -- Своя графика (art/materials/dark_shot.json): иконка = патрон на земле, пуля в полёте.
        image = "spellgun_ammo_shadow",
        image_atlas = "images/inventoryimages/spellgun_ammo_shadow.xml",
        bank = "spellgun_ammo_shadow", build = "spellgun_ammo_shadow", anim = "idle",
        ground_scale = 0.6,
        bullet_anim = "bullet", bullet_art_scale = 0.29,
        ingredients = { { "gunpowder", 1 }, { "nightmarefuel", 2 } },
        -- 40 x 10…25 = 400…1000 урона за крафт, смотря как разогнана картечница
        numtogive = 40,
        stacksize = "STACK_SIZE_PELLET", -- 120, как снаряды рогатки: 3 магазина в одной ячейке
        tech = "SHADOWFORGING_TWO",
        station_tag = "shadow_forge",
    },
    spellgun_ammo_lunar =
    {
        name = "Lunar Round",
        recipe_desc = "One shot. Make it count. Make it go through things.",
        describe = "Completely mad. Completely effective.",
        quotes =
        {
            WICKERBOTTOM = "A moonglass casing. Delightfully unstable.",
            WAXWELL = "I'll fire it. I refuse to enjoy it.",
            WORMWOOD = "Glowy pebble. Goes zoom.",
        },
        -- Своя графика (art/materials/lunar_round.json): иконка = патрон на земле, пуля в полёте.
        image = "spellgun_ammo_lunar",
        image_atlas = "images/inventoryimages/spellgun_ammo_lunar.xml",
        bank = "spellgun_ammo_lunar", build = "spellgun_ammo_lunar", anim = "idle",
        ground_scale = 0.6,
        bullet_anim = "bullet", bullet_art_scale = 0.44,
        ingredients = { { "gunpowder", 1 }, { "moonglass", 2 } },
        -- 6 x 50…200 = 300…1200 урона по одной цели за крафт, смотря как точно стрелять
        numtogive = 6,
        tech = "LUNARFORGING_TWO",
        station_tag = "lunar_forge",
    },
}

D.WEAPONS =
{
    ----------------------------------------------------------------------
    -- Т1. Дёшево, большой разовый урон, долгая перезарядка, быстро ломается.
    {
        id = "spellgun_handcannon",
        name = "Pork Barrel",
        recipe_desc = "Bring home the bacon. Then blow it up.",
        describe = "It's a real blast. Briefly.",
        quotes =
        {
            WALTER = "Woby, cover your ears!",
            WOLFGANG = "Small tube makes big noise! Wolfgang approves.",
            WX78 = "PRIMITIVE. LOUD. ACCEPTABLE",
            WICKERBOTTOM = "A rather crude application of the pyrotechnic arts.",
            WILLOW = "A lighter with ambition.",
        },
        ammo = "spellgun_ammo_powder",

        uses = 20, capacity = 1, reload = 3.0, interval = 0.5, auto = false,
        damage = 100, planar = 0, pierce = 1,
        speed = 24, range = 13,
        spread_hip = 30, spread_aim = 5, aim_time = 1.6, recoil = 0, recover = 0, kick = 1,
        sound_reload = "monkeyisland/cannon/load", -- заряжают как пушку
        move_mult = 0.15,
        fire_move_mult = 0, fire_slow_time = 0.8, shake = 0.35, -- после выстрела стоит

        bullet_symbol = "gunpowder", bullet_scale = 1.5,
        sound = "dontstarve/common/blackpowder_explo",

        -- Своя графика целиком: иконка, предмет на земле, в руке и в позе прицеливания.
        -- Собирается из art/materials/pork_barrel.json: node tools/png2build.js --spec ...
        image = "spellgun_handcannon",
        image_atlas = "images/inventoryimages/spellgun_handcannon.xml",
        bank = "spellgun_handcannon", build = "swap_spellgun_handcannon", anim = "idle",
        swap_build = "swap_spellgun_handcannon", swap_symbol = "swap_spellgun_handcannon",
        swap_symbol_aim = "swap_spellgun_handcannon_aim", -- вертикальная, для позы с прямой рукой
        assets = { "anim/swap_spellgun_handcannon.zip" },

        ingredients = { { "cutstone", 2 }, { "pigskin", 1 }, { "charcoal", 4 } },
        tech = "SCIENCE_TWO",
    },
    ----------------------------------------------------------------------
    -- Т2. Стимпанк: шестерёнки, схемы и доски. 6 патронов, неторопливый темп, сильная отдача.
    -- DPS ниже, чем у копья в ближнем бою: платишь уроном за дистанцию.
    {
        id = "spellgun_revolver",
        name = "Six-Cogger",
        recipe_desc = "Six shots, a dozen gears. Truly revolutionary.",
        describe = "It just keeps on turning.",
        quotes =
        {
            WALTER = "Now THIS is a proper frontier sidearm!",
            WX78 = "A WEAPON WITH GEARS. FINALLY, SOMETHING WITH TASTE",
            WICKERBOTTOM = "Gears, circuitry and a plank. Ingenuity on a budget.",
            WAXWELL = "Clockwork in a wooden grip. Someone's been reading my notes.",
        },
        ammo = "spellgun_ammo_brass",

        uses = 100, capacity = 6, reload = 2.5, interval = 0.7, auto = false,
        damage = 51, planar = 0, pierce = 1,
        speed = 32, range = 15,
        spread_hip = 28, spread_aim = 3, aim_time = 0.8, recoil = 9, recover = 7, kick = 0.6,
        move_mult = 0.27,
        fire_move_mult = 0, fire_slow_time = 0.4, shake = 0.15,

        bullet_symbol = "gold", bullet_scale = 1,
        sound = "meta5/walter/ammo_gunpowder_shoot", -- пороховой хлопок

        -- Своя графика: art/materials/six-cogger.json
        image = "spellgun_revolver",
        image_atlas = "images/inventoryimages/spellgun_revolver.xml",
        bank = "spellgun_revolver", build = "swap_spellgun_revolver", anim = "idle",
        swap_build = "swap_spellgun_revolver", swap_symbol = "swap_spellgun_revolver",
        swap_symbol_aim = "swap_spellgun_revolver_aim",
        assets = { "anim/swap_spellgun_revolver.zip" },

        ingredients = { { "gears", 2 }, { "transistor", 2 }, { "boards", 2 }, { "goldnugget", 4 } },
        tech = "SCIENCE_TWO",
    },
    ----------------------------------------------------------------------
    -- Т3 (тень). Разгоняется: чем дольше попадаешь, тем сильнее; стрельба ест рассудок.
    {
        id = "spellgun_repeater",
        name = "Umbral Chatterbox",
        recipe_desc = "It has a lot to say, and says it very fast.",
        describe = "It never shuts up. Neither do I, I suppose.",
        quotes =
        {
            WAXWELL = "Those shadows never were good listeners.",
            WENDY = "It whispers first. Then it screams.",
            WILLOW = "Ooh, it hums when it's angry.",
            WX78 = "RATE OF FIRE: EXCELLENT. RATE OF SANITY: IRRELEVANT",
        },
        ammo = "spellgun_ammo_shadow",

        uses = 600, capacity = 40, reload = 3.2, interval = 0.1, auto = true,
        forge = "VOIDCLOTH", -- не ломается насовсем, чинится набором из пустотной ткани
        damage = 10, planar = 0, pierce = 1, bonus_vs = "lunar_aligned",
        -- Разгон: каждые 10 попаданий +5 планарного урона, уровни 1..4 (10 → 10 + 15).
        -- 10 секунд без попаданий — минус уровень. Уровень виден по горящим глазам на пушке.
        stack = { hits = 10, planar_step = 5, max_level = 4, decay_time = 10,
            sound_up = "rifts4/nightmare_axe/levelup", -- как у теневого топора
            sound_down = "rifts4/goop/downgrade" },
        -- рассудок: выстрел тратит, убийство возвращает (босс — больше)
        sanity_shot = -0.5, sanity_kill = 4, sanity_kill_boss = 10,
        speed = 34, range = 14,
        spread_hip = 26, spread_aim = 6, aim_time = 1.0, recoil = 1.2, recover = 8, kick = 0.08,
        move_mult = 0.24,
        fire_move_mult = 0, fire_slow_time = 0.25, shake = 0.05, -- пока идёт очередь, стоит на месте

        bullet_symbol = "dreadstone", bullet_scale = 0.8,
        sound = "meta5/walter/ammo_gunpowder_shoot", -- пороховой хлопок

        -- Своя графика: art/materials/chatterbox.json. Символы в руке с номером уровня
        -- разгона (swap_spellgun_repeater_1 … _4, прицельные _aim_1 … _aim_4).
        image = "spellgun_repeater",
        image_atlas = "images/inventoryimages/spellgun_repeater.xml",
        bank = "spellgun_repeater", build = "swap_spellgun_repeater", anim = "idle",
        swap_build = "swap_spellgun_repeater", swap_symbol = "swap_spellgun_repeater",
        swap_symbol_aim = "swap_spellgun_repeater_aim",
        assets = { "anim/swap_spellgun_repeater.zip" },

        ingredients = { { "dreadstone", 4 }, { "horrorfuel", 4 }, { "gears", 4 }, { "wagpunk_bits", 4 } },
        tech = "SHADOWFORGING_TWO",
        station_tag = "shadow_forge",
    },
    ----------------------------------------------------------------------
    -- Т3 (луна). Точная, пробивающая, огромный урон — но заряды очень дорогие.
    {
        id = "spellgun_lunarrifle",
        name = "Moonshot",
        recipe_desc = "Aim for the moon. Hit everything in between.",
        describe = "A long shot. But a sure one.",
        quotes =
        {
            WALTER = "Shoot for the moon, Woby! Even if we miss, we'll hit... everything else.",
            WICKERBOTTOM = "Moonglass makes a remarkably true barrel.",
            WAXWELL = "Ugh. It's glowing at me.",
            WORMWOOD = "Long shiny stick. Goes far. Goes through.",
            WX78 = "LUNAR PRECISION INSTRUMENT. DO NOT LOOK DOWN BARREL",
        },
        ammo = "spellgun_ammo_lunar",

        uses = 50, capacity = 3, reload = 2.6, interval = 1.1, auto = false,
        forge = "LUNARPLANT", -- не ломается насовсем, чинится набором из лунной шелухи
        damage = 150, planar = 50, pierce = 4, bonus_vs = "shadow_aligned",
        -- Урон зависит от точности в момент выстрела: от конуса без сведения (min)
        -- до полностью сведённого (max). damage/planar выше — это максимум.
        aim_scaling = { damage = { 40, 150 }, planar = { 10, 50 } },
        sound_full = "WX_rework/charge/up", -- прицел сведён полностью: заряд, как у модулей WX-78
        speed = 44, range = 22,
        spread_hip = 16, spread_aim = 0.5, aim_time = 1.3, recoil = 6, recover = 6, kick = 0.8,
        move_mult = 0.15,
        fire_move_mult = 0, fire_slow_time = 0.8, shake = 0.3,

        bullet_symbol = "moonglass", bullet_scale = 1.2,
        sound = "monkeyisland/cannon/shoot", -- тяжёлый выстрел корабельной пушки

        -- Своя графика: art/materials/moonshot.json
        image = "spellgun_lunarrifle",
        image_atlas = "images/inventoryimages/spellgun_lunarrifle.xml",
        bank = "spellgun_lunarrifle", build = "swap_spellgun_lunarrifle", anim = "idle",
        swap_build = "swap_spellgun_lunarrifle", swap_symbol = "swap_spellgun_lunarrifle",
        swap_symbol_aim = "swap_spellgun_lunarrifle_aim",
        assets = { "anim/swap_spellgun_lunarrifle.zip" },

        ingredients = { { "purebrilliance", 4 }, { "alterguardianhatshard", 1 }, { "lunarplant_husk", 3 }, { "gears", 2 } },
        tech = "LUNARFORGING_TWO",
        station_tag = "lunar_forge",
    },
}

D.BY_ID = {}
for _, def in ipairs(D.WEAPONS) do
    D.BY_ID[def.id] = def
end

---------------------------------------------------------------------------
-- Владение оружием: некоторые персонажи стреляют из него лучше.
-- Ключ — префаб персонажа; all — бонус ко всему огнестрелу, иначе id оружия.
-- Все поля — множители:
--   spread   — разброс (меньше = точнее)       aim_time — время сведения
--   recoil   — отдача                           interval — пауза между выстрелами
--   reload   — перезарядка                      damage   — урон
--   slow     — доля замедления (0.7 = замедляет на 30% слабее)
-- Волтер — единственный, у кого бонус ко всему: стрельба остаётся его фишкой.
D.PERKS =
{
    walter =
    {
        all = { spread = 0.7, aim_time = 0.75, recoil = 0.7, slow = 0.7 },
        spellgun_revolver = { interval = 0.85, damage = 1.1 },
    },
    willow   = { spellgun_handcannon = { damage = 1.15, reload = 0.85 } },
    wolfgang = { spellgun_handcannon = { slow = 0.5 } },
    wx78     = { spellgun_revolver   = { reload = 0.7 } },
    waxwell  = { spellgun_repeater   = { recoil = 0.6, damage = 1.1 } },
    wormwood = { spellgun_lunarrifle = { spread = 0.7, aim_time = 0.7 } },
}

local PERK_FIELDS = { "spread", "aim_time", "recoil", "interval", "reload", "damage", "slow" }

local function Slowed(mult, k)
    -- k — какая доля замедления остаётся: 0.25 скорости при k=0.7 -> 1 - 0.75*0.7 = 0.475
    return 1 - (1 - mult) * k
end

local stats_cache = {}

-- Итоговые характеристики оружия в руках конкретного персонажа.
-- Возвращает таблицу с теми же полями, что и def (её можно передавать в CalcSpread/DecayRecoil).
function D.GetStats(def, prefab)
    local key = def.id .. "|" .. tostring(prefab)
    local cached = stats_cache[key]
    if cached ~= nil then return cached end

    local m = {}
    for _, f in ipairs(PERK_FIELDS) do m[f] = 1 end
    local perks = prefab ~= nil and D.PERKS[prefab] or nil
    local has_perk = false
    if perks ~= nil then
        for _, k in ipairs({ "all", def.id }) do
            local p = perks[k]
            if p ~= nil then
                for _, f in ipairs(PERK_FIELDS) do
                    if p[f] ~= nil then
                        m[f] = m[f] * p[f]
                        has_perk = true
                    end
                end
            end
        end
    end

    local s = setmetatable({}, { __index = def })
    s.has_perk = has_perk
    s.spread_hip = def.spread_hip * m.spread
    s.spread_aim = def.spread_aim * m.spread
    s.aim_time = def.aim_time * m.aim_time
    s.recoil = def.recoil * m.recoil
    s.interval = def.interval * m.interval
    s.reload = def.reload * m.reload
    s.damage_mult = m.damage
    -- настройки мода: доля замедления прицела и режим остановки после выстрела
    s.move_mult = Slowed(Slowed(def.move_mult, TUNING.SPELLGUN_AIM_SLOW or 1), m.slow)
    local fire = TUNING.SPELLGUN_FIRE_SLOW or "stop"
    local fire_mult = fire == "none" and nil or fire == "slow" and 0.5 or def.fire_move_mult
    s.fire_move_mult = fire_mult ~= nil and Slowed(fire_mult, m.slow) or nil

    stats_cache[key] = s
    return s
end

-- Текущий разброс (полный угол в градусах).
-- Звуки по умолчанию (ванильные)
-- сколько секунд персонаж ещё идёт медленно (move_mult) после конца прицеливания
D.AIM_LINGER = 1

D.SOUND_RELOAD = "rifts5/generic_metal/ratchet"
D.SOUND_READY  = "WX_rework/module_tray/toolclick"
-- звук наведения: петля станка снастей (Tackle Receptacle)
D.SOUND_AIM = "hookline/common/tackle_station/proximity_LP"
D.SOUND_AIM_VOLUME = 1

-- Выстрел сбивает прицел: возвращает новое время начала прицеливания, при котором
-- сведение уменьшилось на долю def.kick.
function D.KickAimStart(def, aimstart, now)
    local held = math.min(now - aimstart, def.aim_time)
    return now - held * (1 - (def.kick or 0))
end

-- aimtime — сколько уже держим прицел; recoil — накопленная отдача.
-- Точность 0..1: 0 — конус без сведения (spread_hip), 1 — полностью сведён (spread_aim).
function D.Accuracy(def, spread)
    local span = def.spread_hip - def.spread_aim
    if span <= 0 then return 1 end
    return math.max(0, math.min(1, (def.spread_hip - spread) / span))
end

function D.CalcSpread(def, aimtime, recoil)
    local k = def.aim_time > 0 and math.min(1, aimtime / def.aim_time) or 1
    local spread = def.spread_hip + (def.spread_aim - def.spread_hip) * k + (recoil or 0)
    return math.max(def.spread_aim, math.min(def.spread_hip, spread))
end

-- Отдача, оставшаяся спустя dt секунд.
function D.DecayRecoil(def, recoil, dt)
    return math.max(0, recoil - def.recover * dt)
end

return D
