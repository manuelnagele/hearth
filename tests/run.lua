-- luajit tests/run.lua  (from the repo root)
local ns = {}
assert(loadfile("Hearth/Core.lua"))("Hearth", ns)
local Core = ns.Core
local failures = 0
local function check(name, cond)
    if not cond then failures = failures + 1 print("FAIL " .. name) else print("ok   " .. name) end
end

local world, food = Core.scan({
    { id = 22888, name = "Rallying Cry", left = 4000 }, { id = 15366, name = "Songflower", left = 900 },
    { id = 17628, name = "Supreme Power", left = 3000 }, { id = 1, name = "Well Fed", left = 100 },
    { id = 2, name = "Arcane Intellect", left = 1000 },
})
check("world buffs, shortest first", #world == 2 and world[1].id == 15366)
check("food by name", food)
local _, fo2 = Core.scan({ { id = 19709, name = "Increased Stamina" } })
check("food by id", fo2)

-- the raid kit
local function keys(list) local t = {} for _, e in ipairs(list) do t[#t + 1] = e.key end return table.concat(t, " ") end
check("a warrior's kit: flask and food", keys(Core.kitFor("WARRIOR")) == "flask food")
check("no class: flask and food", keys(Core.kitFor(nil)) == "flask food")
check("a warlock's kit", keys(Core.kitFor("WARLOCK")) == "flask arcane shadow mana food weapon spellblasting manapot runes shards")
check("a mage has no shadow or shards", not keys(Core.kitFor("MAGE")):find("shadow") and not keys(Core.kitFor("MAGE")):find("shards"))

local lock = Core.kitFor("WARLOCK")
local full = { { id = 17628, left = 5000 }, { id = 17539, left = 3000 }, { id = 11474, left = 1500 },
               { id = 999, name = "Greater Mageblood", left = 1600 }, { id = 1, name = "Well Fed", left = 800 } }
local known = { mana = { ids = {}, names = { "Greater Mageblood" } } }
local bags = { spellblasting = 5, manapot = 4, runes = 6, shards = 20 }
local rows, value, state = Core.kit(lock, full, { has = true, left = 1700 }, bags, known)
check("everything there: ready", value == "ready" and state == "good" and #rows == 10)

local _, v2, s2, missing = Core.kit(lock, { { id = 11474, left = 1500 } }, { has = false }, bags, known)
check("missing buffs: the first and how many more", v2 == "no flask +4" and s2 == "bad" and #missing == 5)

local _, v3 = Core.kit(lock, { { id = 1, name = "Well Fed", left = 800 } }, nil, bags, {},
    { flask = true, arcane = true, shadow = true, mana = true, weapon = true })
check("switched-off checks don't count", v3 == "ready")

local soon = { { id = 17628, left = 5000 }, { id = 17539, left = 3000 }, { id = 11474, left = 170 },
               { id = 999, name = "Greater Mageblood", left = 1600 }, { id = 1, name = "Well Fed", left = 800 } }
local _, v4, s4 = Core.kit(lock, soon, { has = true, left = 1700 }, bags, known)
check("a buff running out: renew it", v4 == "shadow 2m" and s4 == "warn")

local _, v5, s5 = Core.kit(lock, full, { has = true, left = 1700 }, { spellblasting = 5, manapot = 4, runes = 1, shards = 20 }, known)
check("low on runes", v5 == "1 runes" and s5 == "warn")
local _, v6 = Core.kit(lock, full, { has = true, left = 1700 }, { spellblasting = 5, manapot = 4, runes = 1, shards = 20 }, known,
    nil, { runes = 1 })
check("your own minimum", v6 == "ready")
local _, v7 = Core.kit(lock, { { id = 17628 } }, nil, bags, { flask = { ids = {}, names = {} } }, nil, nil)
check("a flask with no end time counts", not v7:find("flask"))

local low, worst = Core.durability({ { cur = 50, max = 100, link = "a" }, { cur = 10, max = 100, link = "b" },
    { cur = 100, max = 100, link = "c" }, { cur = 70, max = 100, link = "d" }, { cur = 0, max = 0 } })
check("lowest durability", low == 0.1 and worst[1].link == "b" and #worst == 3)
check("no durable items", Core.durability({}) == nil)

local days, change = Core.today(nil, "2026-11-22", 50000)
check("first look today: no change", change == 0 and days["2026-11-22"] == 50000)
days, change = Core.today(days, "2026-11-22", 68000)
check("gold up today", change == 18000)
days, change = Core.today(days, "2026-11-23", 60000)
check("a new day starts over", change == 0 and days["2026-11-22"] == nil)

check("short times", Core.short(4000) == "1h" and Core.short(900) == "15m" and Core.short(42) == "42s")
check("until", Core.until_(2 * 86400 + 4 * 3600 + 5) == "2d 4h" and Core.until_(5 * 3600 + 720) == "5h 12m")
check("levels", Core.level(2, 8, 3) == "bad" and Core.level(6, 8, 3) == "low" and Core.level(20, 8, 3) == "ok")

print(failures == 0 and "all passed" or (failures .. " failed"))
os.exit(failures == 0 and 0 or 1)
