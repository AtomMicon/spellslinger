-- Все виды огнестрела создаются из описаний в spellgun_defs.lua.
-- Внешний вид временно взят у ванильных предметов (духовая трубка, посох и т.п.).
local DEFS = require("spellgun_defs")

local function Log(...)
    if SpellgunLog ~= nil then SpellgunLog(...) end
end

local function MakeWeapon(def)
    local assets =
    {
        Asset("ANIM", "anim/ui_cookpot_1x2.zip"), -- окно патронов, как у рогатки
    }
    for _, path in ipairs(def.assets) do
        table.insert(assets, Asset("ANIM", path))
    end
    if def.image_atlas ~= nil then
        -- своя иконка: images/inventoryimages/<id>.xml + .tex
        table.insert(assets, Asset("ATLAS", def.image_atlas))
        table.insert(assets, Asset("IMAGE", (def.image_atlas:gsub("%.xml$", ".tex"))))
    end

    local prefabs = { def.id .. "_bullet", def.ammo }

    local function onequip(inst, owner)
        owner.AnimState:OverrideSymbol("swap_object", def.swap_build, inst.components.spellgun:HeldSymbol(false))
        owner.AnimState:Show("ARM_carry")
        owner.AnimState:Hide("ARM_normal")
        if inst.components.container ~= nil then
            inst.components.container:Open(owner)
        end
    end

    local function onunequip(inst, owner)
        -- сначала прицел (он может вернуть картинку в руку), потом чистим руку
        inst.components.spellgun:OnUnequip()
        owner.AnimState:Hide("ARM_carry")
        owner.AnimState:Show("ARM_normal")
        owner.AnimState:ClearOverrideSymbol("swap_object")
        if inst.components.container ~= nil then
            inst.components.container:Close()
        end
    end

    local function onequiptomodel(inst, owner)
        if inst.components.container ~= nil then
            inst.components.container:Close()
        end
    end

    -- Компоненты, которые есть только у целого оружия
    local function SetupEquip(inst)
        if inst.components.equippable == nil then
            inst:AddComponent("equippable")
            inst.components.equippable:SetOnEquip(onequip)
            inst.components.equippable:SetOnUnequip(onunequip)
            inst.components.equippable:SetOnEquipToModel(onequiptomodel)
        end
        if inst.components.weapon == nil then
            -- удар прикладом по ЛКМ без прицеливания
            inst:AddComponent("weapon")
            inst.components.weapon:SetDamage(TUNING.SPELLGUN_MELEE_DAMAGE)
        end
    end

    local function DisableEquip(inst)
        inst:RemoveComponent("equippable")
        inst:RemoveComponent("weapon")
    end

    -- Дешёвое оружие ломается насовсем. Патроны из окна уходят владельцу в инвентарь
    -- (если места нет, инвентарь сам бросит их рядом); без владельца падают на землю.
    -- Патроны из окна сломанной пушки — владельцу в инвентарь (нет места — инвентарь сам
    -- бросит их рядом); если пушка ни у кого не в руках — на землю.
    local function ReturnAmmo(inst, owner)
        local container = inst.components.container
        if container == nil or container:IsEmpty() then return end
        local inv = owner ~= nil and owner.components.inventory or nil
        if inv == nil then
            container:DropEverything()
            return
        end
        local pos = owner:GetPosition()
        -- окно закрываем, а «откуда взят» стираем: иначе GiveItem вернёт патроны
        -- обратно в окно этой же пушки
        container:Close()
        for _, item in ipairs(container:RemoveAllItems()) do
            item.prevcontainer = nil
            item.prevslot = nil
            inv:GiveItem(item, nil, pos)
        end
        Log("server: ammo returned to inventory from broken", inst.prefab)
    end

    local function onfinished(inst)
        local owner = inst.components.inventoryitem.owner
        if owner ~= nil then
            owner:PushEvent("toolbroke", { tool = inst })
        end
        ReturnAmmo(inst, owner)
        inst:Remove()
    end

    -- Дорогое оружие при 0% остаётся, но им нельзя пользоваться до ремонта
    local function onbroken(inst)
        local owner = inst.components.inventoryitem.owner
        -- сломанную пушку в руку не взять, и её окно больше не открыть: патроны отдаём сразу
        ReturnAmmo(inst, owner)
        if owner ~= nil and inst.components.equippable ~= nil and inst.components.equippable:IsEquipped() then
            local inv = owner.components.inventory
            if inv ~= nil then
                local item = inv:Unequip(EQUIPSLOTS.HANDS)
                if item ~= nil then
                    inv:GiveItem(item)
                end
            end
        end
        inst.components.spellgun:OnUnequip()
        DisableEquip(inst)
        inst:AddTag("broken")
        inst.components.inspectable.nameoverride = "BROKEN_FORGEDITEM"
    end

    local function onrepaired(inst)
        SetupEquip(inst)
        inst:RemoveTag("broken")
        inst.components.inspectable.nameoverride = nil
    end

    local function fn()
        local inst = CreateEntity()

        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddSoundEmitter()
        inst.entity:AddNetwork()

        MakeInventoryPhysics(inst)

        inst.AnimState:SetBank(def.bank)
        inst.AnimState:SetBuild(def.build)
        inst.AnimState:PlayAnimation(def.anim, def.animloop == true)
        if def.tint ~= nil then
            inst.AnimState:SetMultColour(def.tint[1], def.tint[2], def.tint[3], 1)
        end

        inst:AddTag("spellgun")
        inst:AddTag("weapon")
        -- поза с прямой рукой для всех пушек (см. modmain, «Поза прицеливания»)
        inst:AddTag("spellgun_aimpose")
        if def.forge ~= nil then
            inst:AddTag("show_broken_ui")
        end

        MakeInventoryFloatable(inst, "med", 0.1, { 0.9, 0.4, 0.9 })

        -- Состояние для HUD и прицела на клиентах
        inst._spellgun_rounds = net_byte(inst.GUID, "spellgun._rounds", "spellgundirty")
        inst._spellgun_reloading = net_bool(inst.GUID, "spellgun._reloading", "spellgundirty")
        inst.spellgun_def = def

        inst.entity:SetPristine()

        if not TheWorld.ismastersim then
            return inst
        end

        inst:AddComponent("inspectable")

        inst:AddComponent("inventoryitem")
        inst.components.inventoryitem.imagename = def.image
        if def.image_atlas ~= nil then
            inst.components.inventoryitem.atlasname = def.image_atlas
        end

        SetupEquip(inst)

        -- окно патронов (открывается, пока оружие в руках)
        inst:AddComponent("container")
        inst.components.container:WidgetSetup(def.id)
        inst.components.container.canbeopened = false
        inst.components.container.stay_open_on_hide = true

        local uses = math.max(1, math.floor(def.uses * (TUNING.SPELLGUN_USES_MULT or 1) + 0.5))
        inst:AddComponent("finiteuses")
        inst.components.finiteuses:SetMaxUses(uses)
        inst.components.finiteuses:SetUses(uses)
        -- удар прикладом прочность не тратит, её тратят только выстрелы (spellgun:Fire)
        inst.components.finiteuses:SetIgnoreCombatDurabilityLoss(true)

        if def.forge ~= nil then
            MakeForgeRepairable(inst, FORGEMATERIALS[def.forge], onbroken, onrepaired)
        else
            inst.components.finiteuses:SetOnFinished(onfinished)
        end

        inst:AddComponent("spellgun")
        inst.components.spellgun:SetDef(def)
        inst.components.spellgun:Sync()

        MakeHauntableLaunch(inst)

        return inst
    end

    return Prefab(def.id, fn, assets, prefabs)
end

local ret = {}
for _, def in ipairs(DEFS.WEAPONS) do
    table.insert(ret, MakeWeapon(def))
end
return unpack(ret)
