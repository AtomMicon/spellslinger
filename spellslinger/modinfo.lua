name = "Don't Stop Shooting"
description = [[
Gunpowder, gears and a little bit of nightmare.

- Hold RMB to aim: you slow down and the spread tightens.
- LMB while aiming fires. R reloads (configurable).
- Load ammo into the gun's slot, just like Walter's slingshot.

Pork Barrel - cheap, loud, 100 damage a shot, falls apart after 20.
Six-Cogger - six shots of honest clockwork.
Umbral Chatterbox - warms up the longer it hits, feeds on your sanity. Shadow Forge.
Moonshot - pierces up to 4 targets, hits harder the steadier your aim. Lunar Forge.

Forge guns don't break for good: fix them with a repair kit.
Mouse and keyboard only, no gamepad support yet.
]]
author = "Atom Micon"
version = "1.0.3"

icon_atlas = "modicon.xml"
icon = "modicon.tex"

api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false

all_clients_require_mod = true
client_only_mod = false

server_filter_tags = { "weapon", "gun", "magic" }

-- modinfo.lua has no standard Lua functions (ipairs, pairs, ...), so the list is spelled out.
local KEYS =
{
    { description = "R", data = "KEY_R" },
    { description = "Z", data = "KEY_Z" },
    { description = "X", data = "KEY_X" },
    { description = "C", data = "KEY_C" },
    { description = "V", data = "KEY_V" },
    { description = "G", data = "KEY_G" },
    { description = "T", data = "KEY_T" },
    { description = "B", data = "KEY_B" },
    { description = "N", data = "KEY_N" },
    { description = "H", data = "KEY_H" },
    { description = "J", data = "KEY_J" },
    { description = "K", data = "KEY_K" },
    { description = "L", data = "KEY_L" },
}

local DAMAGE = {
    { description = "x0.5", data = 0.5 },
    { description = "x0.75", data = 0.75 },
    { description = "x1", data = 1 },
    { description = "x1.25", data = 1.25 },
    { description = "x1.5", data = 1.5 },
    { description = "x2", data = 2 },
}

local function Header(title)
    return { name = "header_" .. title, label = title, options = { { description = "", data = 0 } }, default = 0 }
end

configuration_options =
{
    Header("General"),
    {
        name = "language",
        label = "Language",
        hover = "Item names and lines. Auto: each player gets their own game language.",
        options =
        {
            { description = "Auto", data = "auto" },
            { description = "English", data = "en" },
            { description = "Русский", data = "ru" },
            { description = "简体中文", data = "zh" },
            { description = "Français", data = "fr" },
            { description = "Português", data = "pt" },
        },
        default = "auto",
    },
    {
        name = "reload_key",
        label = "Reload key",
        options = KEYS,
        default = "KEY_R",
    },

    Header("Damage"),
    {
        name = "dmg_handcannon",
        label = "Pork Barrel",
        hover = "Damage multiplier for Pork Barrel.",
        options = DAMAGE,
        default = 1,
    },
    {
        name = "dmg_revolver",
        label = "Six-Cogger",
        hover = "Damage multiplier for Six-Cogger.",
        options = DAMAGE,
        default = 1,
    },
    {
        name = "dmg_repeater",
        label = "Umbral Chatterbox",
        hover = "Damage multiplier for Umbral Chatterbox.",
        options = DAMAGE,
        default = 1,
    },
    {
        name = "dmg_lunarrifle",
        label = "Moonshot",
        hover = "Damage multiplier for Moonshot.",
        options = DAMAGE,
        default = 1,
    },

    Header("Crafting"),
    {
        name = "gun_cost",
        label = "Gun cost",
        hover = "Multiplies the ingredients of every gun.",
        options =
        {
            { description = "x0.5", data = 0.5 },
            { description = "x1", data = 1 },
            { description = "x1.5", data = 1.5 },
            { description = "x2", data = 2 },
        },
        default = 1,
    },
    {
        name = "ammo_cost",
        label = "Ammo cost",
        hover = "Higher cost gives fewer rounds per craft.",
        options =
        {
            { description = "x0.5", data = 0.5 },
            { description = "x1", data = 1 },
            { description = "x1.5", data = 1.5 },
            { description = "x2", data = 2 },
        },
        default = 1,
    },
    {
        name = "uses_mult",
        label = "Durability",
        options =
        {
            { description = "x0.5", data = 0.5 },
            { description = "x1", data = 1 },
            { description = "x1.5", data = 1.5 },
            { description = "x2", data = 2 },
        },
        default = 1,
    },

    Header("Movement"),
    {
        name = "aim_slow",
        label = "Slow while aiming",
        hover = "How much aiming slows you down.",
        options =
        {
            { description = "Full", data = 1 },
            { description = "Light", data = 0.6 },
            { description = "None", data = 0 },
        },
        default = 1,
    },
    {
        name = "fire_slow",
        label = "After a shot",
        hover = "Stop: you stand still for a moment after each shot.",
        options =
        {
            { description = "Stop", data = "stop" },
            { description = "Slow", data = "slow" },
            { description = "Keep moving", data = "none" },
        },
        default = "stop",
    },

    Header("Other"),
    {
        name = "debug",
        label = "Debug log",
        options =
        {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = false,
    },
}
