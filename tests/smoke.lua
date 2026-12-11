-- luajit tests/smoke.lua: Hearth on Deadbeat (sibling repo) on the shared harness (deadbeat-spec).
local W = dofile(os.getenv("HARNESS") or "../deadbeat-spec/harness/wowstub.lua")   -- the shared harness
W.loadDeadbeat(os.getenv("DEADBEAT") or "../deadbeat")

function GetNetStats() return 0, 0, 80, 140 end
function GetFramerate() return 90 end
function HasNewMail() return true end
function GetLatestThreeSenders() return "A Friend", nil, nil end
function GetInventoryItemDurability(slot) if slot == 5 then return 20, 100 end if slot == 1 then return 90, 100 end end
function GetInventoryItemLink(_, slot) return "[item " .. slot .. "]" end
local raid = false
function GetInstanceInfo() if raid then return "Blackwing Lair", "raid" end return "Orgrimmar", "none" end
function IsInInstance() return raid, raid and "raid" or "none" end
function IsResting() return not raid end
function GetZoneText() return raid and "Blackwing Lair" or "Orgrimmar" end
function GetNumSavedInstances() return 1 end
function GetSavedInstanceInfo() return "Blackwing Lair", 1, 300000, 9, true, false, 0, true, 40, "40", 8, 5 end
local buffs = { { name = "Rallying Cry", icon = 1, spellId = 22888, expirationTime = GetTime() + 4000 },
                { name = "Well Fed", icon = 2, spellId = 1, expirationTime = GetTime() + 900 } }
C_UnitAuras = { GetAuraDataByIndex = function(_, i) return buffs[i] end }
function UnitClass() return "Warlock", "WARLOCK" end
local bagItems = { [250937] = 5, [13444] = 4, [12662] = 2, [20520] = 2, [6265] = 20 }
C_Item.GetItemCount = function(id) return bagItems[id] or 0 end
local itemData = false                                          -- item data arrives late
C_Item.GetItemSpell = function(id)
    if itemData and id == 250341 then return "Greater Mageblood", 912345 end
end
local oil = false
function GetWeaponEnchantInfo() return oil, oil and 1700000 or nil end
local warned = {}
RaidWarningFrame, ChatTypeInfo = {}, { RAID_WARNING = {} }
function RaidNotice_AddMessage(_, msg) warned[#warned + 1] = msg end
C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
                GetContainerNumFreeSlots = function(bag) return bag == 0 and 2 or 0, 0 end }

local ns = {}
for _, f in ipairs({ "Hearth/Core.lua", "Hearth/Hearth.lua" }) do assert(loadfile(f))("Hearth", ns) end
for _, fr in ipairs(W.frames) do fr:_fire("ADDON_LOADED", "Hearth") end
for _, fr in ipairs(W.frames) do fr:_fire("PLAYER_LOGIN") end
for _, fr in ipairs(W.frames) do fr:_fire("PLAYER_ENTERING_WORLD") end
assert(Deadbeat.Context() == "city", "city: " .. Deadbeat.Context())
local function item(id) for _, it in ipairs(Deadbeat.Items()) do if it.key == "Hearth." .. id then return it end end end
local function visible(id) return item(id) and item(id).frame:IsShown() and Deadbeat.Items and item(id).wanted end
for _, t in ipairs(W.tickers) do t() end
assert(item("gold") and item("gold").value ~= "", "gold item")
assert(item("bags").value == "2" and item("bags").state == "bad", "2 free slots: bad")
assert(item("durability").value == "20%" and item("durability").state == "bad", "20% durability: bad")
assert(not item("raid").wanted, "no raid item outside a raid")
local tip = W.tooltip(item("durability"))
assert(tip:find("Durability") and tip:find("%[item 5%]"), "durability tooltip: the worst items: " .. tip)
raid = true
for _, fr in ipairs(W.frames) do fr:_fire("PLAYER_ENTERING_WORLD") end
for _, t in ipairs(W.tickers) do t() end
assert(Deadbeat.Context() == "raid", "raid context")
assert(item("raid").wanted and item("raid").value:find("^5/8"), "raid item: bosses and time: " .. tostring(item("raid").value))
assert(item("consumables").value == "no flask +4" and item("consumables").state == "bad", "kit missing: "
    .. tostring(item("consumables").value))
tip = W.tooltip(item("consumables"))
assert(tip:find("Raid kit"), "kit tooltip: " .. tip)
for _, fr in ipairs(W.frames) do fr:_fire("READY_CHECK") end
assert(warned[1] == "Hearth: no flask, arcane, shadow, mageblood, oil", "ready check warning: " .. tostring(warned[1]))
-- everything on, the Forever elixir found once its item data arrives
oil, itemData = true, true
buffs[3] = { name = "Supreme Power", spellId = 17628, expirationTime = GetTime() + 5000 }
buffs[4] = { name = "Greater Arcane Elixir", spellId = 17539, expirationTime = GetTime() + 3000 }
buffs[5] = { name = "Shadow Power", spellId = 11474, expirationTime = GetTime() + 1500 }
buffs[6] = { name = "Greater Mageblood", spellId = 912345, expirationTime = GetTime() + 1600 }
for _, t in ipairs(W.tickers) do t() end
assert(item("consumables").value == "ready" and item("consumables").state == "good", "kit ready: "
    .. tostring(item("consumables").value))
for _, fr in ipairs(W.frames) do fr:_fire("READY_CHECK") end
assert(#warned == 1, "no warning when all is there")
-- a ready check at the summoning stone: a raid group outside the instance
raid, buffs[3] = false, { name = "Rallying Cry", spellId = 22888, expirationTime = GetTime() + 4000 }
function IsInRaid() return true end
for _, fr in ipairs(W.frames) do fr:_fire("PLAYER_ENTERING_WORLD") end
for _, fr in ipairs(W.frames) do fr:_fire("READY_CHECK") end
assert(warned[2] == "Hearth: no flask", "ready check in a raid group outside: " .. tostring(warned[2]))
function IsInRaid() return false end
for _, fr in ipairs(W.frames) do fr:_fire("READY_CHECK") end
assert(#warned == 2, "no warning outside a raid group")
buffs[3] = { name = "Supreme Power", spellId = 17628, expirationTime = GetTime() + 5000 }
raid = true
for _, fr in ipairs(W.frames) do fr:_fire("PLAYER_ENTERING_WORLD") end
bagItems[12662], bagItems[20520] = 0, 1
for _, t in ipairs(W.tickers) do t() end
assert(item("consumables").value == "1 runes" and item("consumables").state == "warn", "low on runes: "
    .. tostring(item("consumables").value))
tip = W.tooltip(item("raid"))
assert(tip:find("Blackwing Lair 5/8"), "raid tooltip: the lockout (the stub keeps left columns only): " .. tip)
item("bags").frame:_script("OnClick", "LeftButton")
Deadbeat.OpenSettings("Hearth")
Deadbeat.OpenSettings("Bar")
SlashCmdList.HEARTH("")
print("hearth smoke ok")
