-- Линия прицела (только на клиенте, по сети не передаётся).
-- Графика — стрелка прицеливания рогатки Волтера (reticulelong).
local assets =
{
    Asset("ANIM", "anim/reticulelong.zip"),
}

local function fn()
    local inst = CreateEntity()

    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    --[[Non-networked entity]]
    inst.entity:SetCanSleep(false)
    inst.persists = false

    inst.entity:AddTransform()
    inst.entity:AddAnimState()

    inst.AnimState:SetBank("reticulelong")
    inst.AnimState:SetBuild("reticulelong")
    inst.AnimState:PlayAnimation("idle")
    inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    inst.AnimState:SetLayer(LAYER_WORLD_BACKGROUND)
    inst.AnimState:SetSortOrder(3)
    inst.AnimState:SetScale(1.5, 1.2)

    return inst
end

return Prefab("spellgun_aimline", fn, assets)
