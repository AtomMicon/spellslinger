-- Патроны: обычные складываемые предметы. Если у патрона нет своей графики (bank в описании),
-- вид берётся у снарядов рогатки Волтера.
local DEFS = require("spellgun_defs")

local function MakeAmmo(name, def)
    local assets = {}
    if def.bank ~= nil then
        table.insert(assets, Asset("ANIM", "anim/" .. def.build .. ".zip"))
    else
        table.insert(assets, Asset("ANIM", "anim/slingshotammo.zip"))
    end
    if def.image_atlas ~= nil then
        table.insert(assets, Asset("ATLAS", def.image_atlas))
        table.insert(assets, Asset("IMAGE", (def.image_atlas:gsub("%.xml$", ".tex"))))
    end

    local function fn()
        local inst = CreateEntity()

        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddNetwork()

        MakeInventoryPhysics(inst)

        if def.bank ~= nil then
            inst.AnimState:SetBank(def.bank)
            inst.AnimState:SetBuild(def.build)
            inst.AnimState:PlayAnimation(def.anim or "idle")
            if def.ground_scale ~= nil then
                inst.AnimState:SetScale(def.ground_scale, def.ground_scale)
            end
        else
            inst.AnimState:SetBank("slingshotammo")
            inst.AnimState:SetBuild("slingshotammo")
            inst.AnimState:PlayAnimation("idle")
            inst.AnimState:OverrideSymbol("rock", "slingshotammo", def.symbol)
        end

        inst:AddTag("spellgun_ammo")

        MakeInventoryFloatable(inst, "small", 0.2, { 0.85, 0.9, 0.85 })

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

        inst:AddComponent("stackable")
        inst.components.stackable.maxsize = TUNING[def.stacksize or "STACK_SIZE_TINYITEM"]

        MakeHauntableLaunch(inst)

        return inst
    end

    return Prefab(name, fn, assets)
end

local ret = {}
for name, def in pairs(DEFS.AMMO) do
    table.insert(ret, MakeAmmo(name, def))
end
return unpack(ret)
