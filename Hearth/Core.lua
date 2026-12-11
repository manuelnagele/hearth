-- Hearth core: the everyday numbers, no WoW calls (tests/run.lua under LuaJIT).
local _, ns = ...
ns = ns or {}
local Core = {}
ns.Core = Core

-- World buffs worth a glance (classic spell ids); short names for the tooltip.
Core.WORLD = {
    [22888] = "Onyxia / Nefarian", [16609] = "Warchief's Blessing", [24425] = "Spirit of Zandalar",
    [15366] = "Songflower", [22817] = "Fengus' Ferocity", [22818] = "Mol'dar's Moxie", [22820] = "Slip'kik's Savvy",
    [23768] = "Darkmoon: damage", [23736] = "Darkmoon: agility", [23766] = "Darkmoon: intelligence",
    [23738] = "Darkmoon: spirit", [23737] = "Darkmoon: stamina", [23735] = "Darkmoon: strength",
    [23767] = "Darkmoon: armor", [23769] = "Darkmoon: resistance",
}
-- Food buffs; "Well Fed" by name as well.
Core.FOOD = {
    [19705] = true, [19706] = true, [19708] = true, [19709] = true, [19710] = true, [19711] = true,
    [24799] = true, [18192] = true, [18194] = true, [22730] = true, [25661] = true, [18125] = true,
    [18141] = true, [24870] = true, [18191] = true, [18193] = true,
}

-- auras: { {id, name, icon, left}, ... } -> world buffs sorted by time left, food?
function Core.scan(auras)
    local world, food = {}, false
    for _, a in ipairs(auras) do
        if Core.WORLD[a.id] then world[#world + 1] = a end
        if Core.FOOD[a.id] or a.name == "Well Fed" then food = true end
    end
    table.sort(world, function(x, y) return (x.left or 0) < (y.left or 0) end)
    return world, food
end

-- The raid kit: what a character brings to a raid, by class (no `classes`: everyone).
--   buff:   an aura from one of `items` (the game tells which: GetItemSpell), or one of the classic spell `ids`
--   food:   a food buff
--   weapon: a temporary enchant on the main hand (an oil or a stone)
--   bag:    at least `min` of `items` together in the bags
-- Forever-only items (Greater Mageblood, Owl, Natural Aggression) have no spell id here: the game resolves them.
local CASTER = { WARLOCK = true, MAGE = true }
Core.KIT = {
    { key = "flask", label = "Flask", short = "flask", kind = "buff",
      items = { 13512, 274274, 13510, 13511, 13513, 13506 }, ids = { 17628, 17626, 17627, 17629, 17624 } },
    { key = "arcane", label = "Greater Arcane Elixir", short = "arcane", kind = "buff", items = { 13454 }, ids = { 17539 },
      classes = CASTER },
    { key = "shadow", label = "Elixir of Shadow Power", short = "shadow", kind = "buff", items = { 9264 }, ids = { 11474 },
      classes = { WARLOCK = true } },
    { key = "mana", label = "Mageblood or Owl elixir", short = "mageblood", kind = "buff", items = { 250341, 250337, 20007 },
      ids = { 24363 }, classes = CASTER },
    { key = "food", label = "Food buff", short = "food", kind = "food" },
    { key = "weapon", label = "Weapon oil or stone", short = "oil", kind = "weapon", classes = CASTER },
    { key = "spellblasting", label = "Major Spellblasting Potion", short = "potions", kind = "bag", items = { 250937 },
      min = 3, classes = CASTER },
    { key = "manapot", label = "Major Mana Potion", short = "mana pots", kind = "bag", items = { 13444 }, min = 3,
      classes = CASTER },
    { key = "runes", label = "Demonic or Dark Rune", short = "runes", kind = "bag", items = { 12662, 20520 }, min = 3,
      classes = CASTER },
    { key = "shards", label = "Soul Shard", short = "shards", kind = "bag", items = { 6265 }, min = 10,
      classes = { WARLOCK = true } },
}
Core.SOON = 300                       -- a buff with less than 5 minutes left: renew it before the pull

-- the kit entries for a class
function Core.kitFor(class)
    local out = {}
    for _, e in ipairs(Core.KIT) do
        if not e.classes or (class and e.classes[class]) then out[#out + 1] = e end
    end
    return out
end

local function has(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end

-- One row per enabled entry and the bar's value.
--   auras: as for scan · weapon: { has, left } · counts: key -> number in the bags
--   known: key -> { ids = {...}, names = {...} } resolved in the game · off: key -> true · mins: key -> number
-- rows: { entry, ok, left, have, need, state } · value, state: "no shadow +2"/bad, "shadow 3m"/warn, "2 runes"/warn, "ready"/good
function Core.kit(entries, auras, weapon, counts, known, off, mins)
    known, off, mins, counts = known or {}, off or {}, mins or {}, counts or {}
    local rows, missing, soon, low = {}, {}, nil, nil
    for _, e in ipairs(entries) do
        if not off[e.key] then
            local r = { entry = e, ok = false, state = "bad" }
            if e.kind == "buff" or e.kind == "food" then
                local k = known[e.key] or {}
                for _, a in ipairs(auras) do
                    local hit
                    if e.kind == "food" then hit = Core.FOOD[a.id] or a.name == "Well Fed"
                    else hit = has(e.ids, a.id) or has(k.ids, a.id) or (a.name ~= nil and has(k.names, a.name)) end
                    if hit then r.ok, r.left = true, a.left break end
                end
            elseif e.kind == "weapon" then
                r.ok, r.left = weapon and weapon.has or false, weapon and weapon.left
            elseif e.kind == "bag" then
                r.have, r.need = counts[e.key] or 0, mins[e.key] or e.min or 1
                r.ok = r.have >= r.need
                r.state = r.ok and "good" or "warn"
                if not r.ok and not low then low = r end
            end
            if e.kind ~= "bag" then
                if not r.ok then missing[#missing + 1] = e.short
                elseif r.left and r.left < Core.SOON then
                    r.state = "warn"
                    if not soon or r.left < soon.left then soon = r end
                else r.state = "good" end
            end
            rows[#rows + 1] = r
        end
    end
    if #missing > 0 then
        return rows, "no " .. missing[1] .. (#missing > 1 and (" +" .. (#missing - 1)) or ""), "bad", missing
    end
    if soon then return rows, soon.entry.short .. " " .. Core.short(soon.left), "warn", missing end
    if low then return rows, low.have .. " " .. low.entry.short, "warn", missing end
    return rows, "ready", "good", missing
end

-- durability: { {slot, cur, max, link}, ... } -> lowest share (0..1, nil without durable items), worst 3 items
function Core.durability(items)
    local worst = {}
    for _, it in ipairs(items) do
        if it.max and it.max > 0 then worst[#worst + 1] = { link = it.link, share = it.cur / it.max } end
    end
    table.sort(worst, function(a, b) return a.share < b.share end)
    while #worst > 3 do table.remove(worst) end
    return worst[1] and worst[1].share, worst
end

-- Today's gold: the day's start per character (date key "2026-11-22"); returns the new day table and the change.
function Core.today(days, key, money)
    days = days or {}
    if not days[key] then
        for k in pairs(days) do days[k] = nil end           -- keep only today
        days[key] = money
    end
    return days, money - days[key]
end

-- "1:12" for minutes and seconds under an hour, "2h" above
function Core.short(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds >= 3600 then return ("%dh"):format(math.floor(seconds / 3600)) end
    if seconds >= 60 then return ("%dm"):format(math.floor(seconds / 60)) end
    return ("%ds"):format(seconds)
end

-- "2d 4h", "5h 12m", "12m"
function Core.until_(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local d, h, m = math.floor(seconds / 86400), math.floor(seconds / 3600) % 24, math.floor(seconds / 60) % 60
    if d > 0 then return ("%dd %dh"):format(d, h) end
    if h > 0 then return ("%dh %dm"):format(h, m) end
    return ("%dm"):format(m)
end

-- a colour level: "ok", "low", "bad"
function Core.level(value, low, bad)
    if value == nil then return "ok" end
    if value <= bad then return "bad" end
    if value <= low then return "low" end
    return "ok"
end

return Core
