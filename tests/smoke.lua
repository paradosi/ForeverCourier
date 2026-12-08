-- luacheck: ignore
-- (this file stubs the WoW API by assigning its globals; nothing here ships)
--
-- Headless test: loads the addon in TOC order against stubbed bags, item data
-- and a simulated mail server with a clock, then plays whole runs: routing,
-- suggestions from ForeverAlts, the 12-per-letter split, skipped items, a
-- refused letter, a closed mailbox, a busy Send Mail tab, postage. It does not
-- draw anything: layout still needs the game.
--
--   cd ForeverCourier && lua5.1 tests/smoke.lua

local failures = 0
local function check(cond, msg)
    if cond then print("ok   " .. msg) else failures = failures + 1; print("FAIL " .. msg) end
end

---- A permissive widget: unknown methods are no-ops

local methods = {}
local Widget = {
    __index = function(_, k)
        if methods[k] then return methods[k] end
        if type(k) == "string" and k:match("^%u") then return function() end end
    end,
}
local function NewWidget(kind, name)
    return setmetatable({ kind = kind, name = name, scripts = {}, shown = true, w = 100, h = 100,
                          children = {} }, Widget)
end
function methods.SetScript(self, k, fn) self.scripts[k] = fn end
function methods.GetScript(self, k) return self.scripts[k] end
function methods.HookScript(self, k, fn)
    local before = self.scripts[k]
    self.scripts[k] = function(...) if before then before(...) end fn(...) end
end
function methods.Show(self)
    local was = self.shown
    self.shown = true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function methods.Hide(self) self.shown = false end
function methods.SetShown(self, on) if on then self:Show() else self:Hide() end end
function methods.IsShown(self) return self.shown end
function methods.SetText(self, t) self.text = t end
function methods.GetText(self) return self.text or "" end
function methods.HasFocus(self) return self.focus end
function methods.SetFocus(self) self.focus = true end
function methods.ClearFocus(self)
    self.focus = false
    if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function methods.SetEnabled(self, on) self.enabled = on and true or false end
function methods.IsEnabled(self) return self.enabled ~= false end
function methods.SetHeight(self, h) self.h = h end
function methods.GetHeight(self) return self.h end
function methods.GetFrameLevel() return 1 end
function methods.CreateTexture(self) local t = NewWidget("Texture"); t.parent = self; return t end
function methods.CreateAnimationGroup() return NewWidget("AnimationGroup") end  -- LibDBIcon
function methods.CreateAnimation() return NewWidget("Animation") end
function methods.GetParent(self) return self.parent end
function methods.CreateFontString() return NewWidget("FontString") end
function methods.RegisterEvent(self, e) self.events = self.events or {}; self.events[e] = true end
function methods.UnregisterEvent(self, e) if self.events then self.events[e] = nil end end

function CreateFrame(kind, name, parent)
    local f = NewWidget(kind, name)
    if name then _G[name] = f end
    if parent then table.insert(parent.children, f) end
    if kind == "Frame" or kind == "Button" or kind == "EditBox" or kind == "ScrollFrame" then f.shown = true end
    return f
end
UIParent = NewWidget("Frame", "UIParent")
GameTooltip = NewWidget("GameTooltip", "GameTooltip")
Minimap = NewWidget("Frame", "Minimap")
function Minimap.GetWidth() return 140 end
function Minimap.GetHeight() return 140 end
function Minimap.GetCenter() return 100, 100 end
function Minimap.GetEffectiveScale() return 1 end
function GetCursorPosition() return 0, 0 end
UISpecialFrames = {}
local printed = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(printed, m) end }
local function Said(pattern)
    for _, m in ipairs(printed) do if m:find(pattern) then return true end end
    return false
end
function CreateColor(r, g, b, a) return { r, g, b, a } end
function canaccessvalue() return true end
function InCombatLockdown() return false end
SlashCmdList = {}

---- Clock and timers

local now = 0
local queue = {}   -- { at, fn }
C_AddOns = { GetAddOnMetadata = function(_, k) return ({ Version = "0.1.0", ["X-Website"] = "https://github.com/paradosi/ForeverCourier" })[k] end }
C_Timer = { After = function(sec, fn) table.insert(queue, { at = now + sec, fn = fn }) end }
local function RunAll(limit)
    for _ = 1, limit or 500 do
        if #queue == 0 then return end
        table.sort(queue, function(a, b) return a.at < b.at end)
        local e = table.remove(queue, 1)
        now = math.max(now, e.at)
        e.fn()
    end
end

---- Player, items, bags

local player = { "Vex", "Warden" }
function UnitName() return player[1], player[2] end

-- id -> name, class, subclass
local ITEMS = {
    [2447] = { "Peacebloom", 7, 9 }, [765] = { "Silverleaf", 7, 9 }, [785] = { "Mageroyal", 7, 9 },
    [2318] = { "Light Leather", 7, 6 }, [2589] = { "Linen Cloth", 7, 5 }, [2770] = { "Copper Ore", 7, 7 },
    [2840] = { "Copper Bar", 7, 7 }, [3371] = { "Empty Vial", 7, 11 }, [5000] = { "Quest Thing", 12, 0 },
    [10940] = { "Strange Dust", 7, 12 },
    [7000] = { "Rugged Boots of the Bear", 4, 2, bind = 2 }, [7001] = { "Sharp Axe", 2, 0, bind = 2 },
    [7002] = { "Dungeon Belt", 4, 1, bind = 1 },
}
C_Item = {
    GetItemInfoInstant = function(id)
        local i = ITEMS[id]
        if i then return id, "", "", "", 0, i[2], i[3] end
    end,
    GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end,
    GetItemIconByID = function() return 134400 end,
    GetItemSubClassInfo = function() return nil end,
    GetItemInfo = function(id)
        local i = ITEMS[tonumber(id) or tonumber(tostring(id):match("item:(%d+)"))]
        if i then return i[1], nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, i[2], i[3], i.bind or 0 end
    end,
}
Enum = { ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }, BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5 },
         TooltipDataType = { Item = 0 } }

local bags
local function Fill(contents)
    bags = { [0] = {}, {}, {}, {}, {}, {} }
    for _, e in ipairs(contents) do
        local b = bags[e.bag or 0]
        table.insert(b, { itemID = e.id, stackCount = e.n or 1, isBound = e.bound or false, isLocked = false,
                          quest = e.quest, quality = e.q or 1, hyperlink = "|Hitem:" .. e.id .. "|h" })
    end
end
C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag] and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local s = bags[bag] and bags[bag][slot]
        if s and s.itemID then return s end
    end,
    GetContainerItemQuestInfo = function(bag, slot)
        local s = bags[bag] and bags[bag][slot]
        return { isQuestItem = s and s.quest or false, isActive = false }
    end,
    PickupContainerItem = function(bag, slot) CURSOR = { bag = bag, slot = slot } end,
}
local function BagCount(id)
    local n = 0
    for b = 0, 5 do for _, s in pairs(bags[b]) do if s.itemID == id then n = n + s.stackCount end end end
    return n
end

---- The mail server

ATTACHMENTS_MAX_SEND = 12
local attach = {}          -- slot -> bag slot table
local sent = {}            -- { to, subject, items = { [id] = n }, slots }
local money = 100000
local postage = 30
local server = { refuse = {}, silent = false, slowAttach = false }
local mailMoney, cod = nil, nil

function ClearCursor() CURSOR = nil end
function CursorHasItem() return CURSOR ~= nil end
function GetCursorInfo() if CURSOR then return "item", CURSOR.id end end
function ClickSendMailItemButton(i)
    if not CURSOR then return end
    local s = bags[CURSOR.bag][CURSOR.slot]
    CURSOR = nil
    if not s or not s.itemID then return end
    s.isLocked = true
    if server.slowAttach then
        C_Timer.After(0.2, function() attach[i] = s end)
    else
        attach[i] = s
    end
end
function HasSendMailItem(i) return attach[i] ~= nil end
function GetSendMailItem(i)
    local s = attach[i]
    if s then return ITEMS[s.itemID][1], s.itemID, 134400, s.stackCount, 1 end
end
function GetSendMailPrice()
    local n = 0
    for i = 1, 12 do if attach[i] then n = n + 1 end end
    return postage * math.max(1, n)
end
function GetMoney() return money end
function ClearSendMail()
    for i, s in pairs(attach) do s.isLocked = false; attach[i] = nil end
end
function SetSendMailMoney(c) mailMoney = c end
function SetSendMailCOD(c) cod = c end

local function Fire(event, ...)
    local f = NS.events
    f.scripts.OnEvent(f, event, ...)
end

function SendMail(to, subject)
    local letter = { to = to, subject = subject, items = {}, slots = 0, money = mailMoney, cod = cod }
    for i = 1, 12 do
        local s = attach[i]
        if s then
            letter.items[s.itemID] = (letter.items[s.itemID] or 0) + s.stackCount
            letter.slots = letter.slots + 1
        end
    end
    if server.silent then return end
    C_Timer.After(0.1, function()
        if server.refuse[to] then
            Fire("UI_ERROR_MESSAGE", 0, server.refuse[to])
            Fire("MAIL_FAILED")
            return
        end
        table.insert(sent, letter)
        money = money - GetSendMailPrice()
        for i, s in pairs(attach) do
            s.itemID, s.isLocked = nil, false   -- gone from the bags
            attach[i] = nil
        end
        Fire("MAIL_SEND_SUCCESS")
        C_Timer.After(0.05, function() Fire("BAG_UPDATE_DELAYED") end)
    end)
end

MailFrame = NewWidget("Frame", "MailFrame")
SendMailFrame = NewWidget("Frame", "SendMailFrame"); SendMailFrame.shown = false
local tabClicks = 0
function MailFrameTab_OnClick(_, tab) tabClicks = tabClicks + 1; SendMailFrame.shown = (tab == 2) end
MenuUtil = { CreateContextMenu = function() end }
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) TOOLTIP_HOOK = fn end }

---- ForeverAlts' saved data

ForeverAltsDB = { chars = {
    ["|Pella Doss"] = { name = "Pella Doss", profs = { { name = "Tailoring", skillLine = 197, rank = 50 },
                                                     { name = "Enchanting", skillLine = 333, rank = 40 } } },
    ["|Vex Cairn"] = { name = "Vex Cairn", profs = { { name = "Alchemy", skillLine = 171, rank = 60 } } },
    ["|Vex Fallow"] = { name = "Vex Fallow", profs = { { name = "Alchemy", skillLine = 171, rank = 40 } } },
    ["|Vex Warden"] = { name = "Vex Warden", profs = { { name = "Blacksmithing", skillLine = 164, rank = 30 },
                                                         { name = "Cooking", skillLine = 185, rank = 10 } } },
    ["|Kai Lu"] = { name = "Kai Lu", profs = { { name = "Skinning", skillLine = 393, rank = 70 },
                                               { name = "Cooking", skillLine = 185, rank = 60 } } },
} }

---- Load the addon

NS = {}
-- modified clicks on bag items, and the keys held
function HandleModifiedItemClick() return false end
KEYS = {}
function IsAltKeyDown() return KEYS.alt end
function IsShiftKeyDown() return KEYS.shift end
function IsControlKeyDown() return KEYS.ctrl end
function GetMouseButtonClicked() return KEYS.button or "LeftButton" end
if not rawget(_G, "hooksecurefunc") then
    function hooksecurefunc(a, b, c)
        local t, k, f = a, b, c
        if type(a) == "string" then t, k, f = _G, a, b end
        local orig = t[k]
        t[k] = function(...) local r = { orig(...) }; f(...); return unpack(r) end
    end
end
local function BagLoc() return { IsBagAndSlot = function() return true end } end

-- the vendored libraries (Libs/) expect these WoW string/table globals
strmatch = string.match
if not rawget(_G, "wipe") then wipe = function(t) for k in pairs(t) do t[k] = nil end return t end end
local toc = io.open("ForeverCourier.toc"):read("*a")
for file in toc:gmatch("\n([%w_\\%.%-]+%.lua)") do
    file = file:gsub("\\", "/")
    local chunk = assert(loadfile(file))
    chunk("ForeverCourier", NS)
end
local ns = NS
Fire("ADDON_LOADED", "ForeverCourier")
Fire("PLAYER_LOGIN")

---- Suggestions

check(ns.db.categories[9] == "Vex Cairn", "Suggest: herbs to the best alchemist (Vex Cairn 60 over Vex Fallow 40)")
check(ns.db.categories[5] == "Pella Doss", "Suggest: cloth to the tailor")
check(ns.db.categories[12] == "Pella Doss", "Suggest: enchanting to the enchanter")
check(ns.db.categories[7] == "Vex Warden", "Suggest: metal & stone to the blacksmith")
check(ns.db.categories[8] == "Kai Lu", "Suggest: cooking to the best cook")
check(ns.db.categories[6] == nil, "Suggest: no leatherworker, so leather stays empty")
check(ns.db.categories[11] == nil, "Suggest: never fills Other")
check(ns.db.categories[10] == "Vex Cairn", "Suggest: elemental falls to the alchemist")
check(Said("filled 6 category rules"), "login says what it filled")
printed = {}
ns.SetCategoryRule(10, "")
ns.db.suggested = nil
Fire("PLAYER_LOGIN")
check(not Said("filled"), "a second login with rules set suggests nothing")

---- Rules and the plan

ns.SetCategoryRule(6, "  kai   lu ")
check(ns.db.categories[6] == "Kai Lu", "a typed name is tidied (spaces, capitals)")
ns.SetItemRule(3371, "Vex Fallow")
ns.SetItemRule(785, "keep")
check(ns.db.items[3371] == "Vex Fallow" and ns.db.items[785] == false, "item rules: a name and keep")
check(select(1, ns.Route(3371)) == "Vex Fallow" and select(2, ns.Route(3371)) == "item", "Route: item rule")
check(select(1, ns.Route(765)) == "Vex Cairn" and select(2, ns.Route(765)) == "category", "Route: category")
check(ns.Route(785) == false, "Route: keep beats the herb category")
check(ns.Route(5000) == nil, "Route: no rule for a quest item")

local contents = {}
for _ = 1, 14 do table.insert(contents, { id = 2447, n = 20 }) end   -- 14 herb stacks: 2 letters
table.insert(contents, { id = 2318, n = 10, bag = 1 })                -- leather to Kai Lu
table.insert(contents, { id = 2589, n = 20, bag = 5 })                -- cloth, reagent bag
table.insert(contents, { id = 2589, n = 7, bag = 1, bound = true })   -- soulbound: never
table.insert(contents, { id = 5000, n = 1, bag = 1 })                 -- quest class
table.insert(contents, { id = 2770, n = 1, bag = 1, quest = true })   -- marked as a quest item
table.insert(contents, { id = 2840, n = 5, bag = 2 })                 -- copper bar: to me, the blacksmith
table.insert(contents, { id = 785, n = 5, bag = 2 })                  -- kept by rule
table.insert(contents, { id = 3371, n = 3, bag = 2 })                 -- vial: item rule
Fill(contents)

local plan = ns.Plan()
local by = {}
for _, m in ipairs(plan) do by[m.to] = m end
check(#plan == 4, "plan: four recipients (got " .. #plan .. ")")
check(by["Vex Cairn"] and #by["Vex Cairn"].slots == 14 and ns.Letters(by["Vex Cairn"]) == 2,
      "plan: 14 herb stacks are two letters")
check(by["Pella Doss"] and by["Pella Doss"].items[2589] == 20, "plan: only the unbound cloth, from the reagent bag")
check(by["Kai Lu"] and by["Kai Lu"].items[2318] == 10, "plan: leather")
check(by["Vex Fallow"] and by["Vex Fallow"].items[3371] == 3, "plan: the vial by item rule")
check(not by["Vex Warden"] and plan.skipped.self == 1, "plan: copper bar addressed to me is skipped and counted")
check(plan[1].to == "Kai Lu" and plan[4].to == "Vex Fallow", "plan: sorted by name")

---- Tooltip line

local lines = {}
local tip = { AddLine = function(_, t) table.insert(lines, t) end }
GameTooltip = tip
TOOLTIP_HOOK(tip, { id = 2447 })
TOOLTIP_HOOK(tip, { id = 785 })
check(lines[1] and lines[1]:find("Vex Cairn") and lines[1]:find("category"), "tooltip: herb names its alchemist")
check(lines[2] and lines[2]:find("kept"), "tooltip: kept item says so")

---- A whole run

printed = {}
ns.StartSending()
check(Said("open a mailbox first"), "refuses with no mailbox open")

Fire("MAIL_SHOW")
check(ForeverCourierPanel and ForeverCourierPanel:IsShown(), "panel shows at the mailbox")
ns.StartSending()
RunAll()
check(#sent == 5, "five letters went out (got " .. #sent .. ")")
local per = {}
for _, l in ipairs(sent) do per[l.to] = (per[l.to] or 0) + 1 end
check(per["Vex Cairn"] == 2 and per["Kai Lu"] == 1 and per["Pella Doss"] == 1 and per["Vex Fallow"] == 1,
      "letters per recipient: 2 Vex Cairn, 1 each for the others")
local maxSlots = 0
for _, l in ipairs(sent) do maxSlots = math.max(maxSlots, l.slots) end
check(maxSlots == 12, "no letter carries more than 12 attachments")
check(sent[1].money == 0 and sent[1].cod == 0, "money and C.O.D. are zeroed before sending")
check(sent[1].subject:find("Light Leather x10"), "subject lists what's inside: " .. tostring(sent[1].subject))
check(#sent[2].subject <= 64, "subjects stay within 64 letters")
check(BagCount(2447) == 0 and BagCount(2318) == 0, "herbs and leather left the bags")
check(BagCount(2840) == 5 and BagCount(785) == 5 and BagCount(5000) == 1 and BagCount(2770) == 1,
      "copper bar (mine), mageroyal (kept) and quest items stayed")
check(BagCount(2589) == 7, "the soulbound cloth stayed")
check(not ns.IsSending(), "the run finished")
check(Said("sent: Kai Lu 1 letter %(10 items%)") and Said("Vex Cairn 2 letters %(280 items%)"),
      "summary names letters and items per recipient")
check(tabClicks == 1 and SendMailFrame:IsShown(), "switched to the Send Mail tab once")

---- Nothing to send

printed = {}
ns.StartSending()
check(Said("nothing in your bags"), "a second run has nothing to send")

---- A refused letter stops the run and leaves the attachments

Fill({ { id = 2447, n = 5 }, { id = 2318, n = 5 } })
server.refuse["Kai Lu"] = "Cannot find player"
sent, printed = {}, {}
ns.StartSending()
RunAll()
check(#sent == 0, "the refused letter didn't count, and nothing after it went")
check(Said("refused: Cannot find player"), "the server's reason is shown")
check(HasSendMailItem(1), "its items are still in the Send Mail tab")
check(not ns.IsSending(), "the run stopped")

---- A busy Send Mail tab: refuse to start

printed = {}
ns.StartSending()
RunAll()
check(Said("already holds items") and #sent == 0, "won't add to a letter already in progress")
ClearSendMail()
server.refuse["Kai Lu"] = nil

---- Attachments that register late are waited for

server.slowAttach = true
sent, printed = {}, {}
ns.StartSending()
RunAll()
server.slowAttach = false
check(#sent == 2 and sent[1].slots == 1, "late attachments are waited for, letters still go")

---- Closing the mailbox mid-run

Fill({ { id = 2447, n = 1 }, { id = 2318, n = 1 }, { id = 2589, n = 1 } })
sent, printed = {}, {}
server.silent = true
ns.StartSending()
Fire("MAIL_CLOSED")
check(Said("mailbox closed") and not ns.IsSending(), "closing the mailbox stops the run")
check(not ForeverCourierPanel:IsShown(), "panel hides with the mailbox")
RunAll()
check(not ns.IsSending(), "the stale timeout does nothing afterwards")

---- No answer from the server

Fire("MAIL_SHOW")
ClearSendMail()
printed = {}
ns.StartSending()
RunAll()
check(Said("no answer from the server"), "15 s of silence stops the run")
server.silent = false
ClearSendMail()

---- Postage

money = 10
printed = {}
ns.StartSending()
RunAll()
check(Said("not enough money"), "stops when the postage can't be paid")
check(not HasSendMailItem(1), "and takes the attachments back")
money = 100000

---- Slash commands

printed = {}
SlashCmdList.FOREVERCOURIER("item |cff9d9d9d|Hitem:2770::::::::|h[Copper Ore]|h|r Vex Warden")
check(ns.db.items[2770] == "Vex Warden", "/courier item with a link sets the rule")
SlashCmdList.FOREVERCOURIER("item 2770 clear")
check(ns.db.items[2770] == nil, "/courier item <id> clear removes it")
SlashCmdList.FOREVERCOURIER("panel")
check(ns.settings.panel == false and not ForeverCourierPanel:IsShown(), "/courier panel turns it off")
SlashCmdList.FOREVERCOURIER("panel")
check(ForeverCourierPanel:IsShown(), "and on again")
SlashCmdList.FOREVERCOURIER("")
check(ForeverCourierRules and ForeverCourierRules:IsShown(), "/courier opens the rules window")
ns.RefreshRules()
SlashCmdList.FOREVERCOURIER("rules")
check(not ForeverCourierRules:IsShown(), "and closes it")

---- Minimap button

local mb = ForeverCourierMinimapButton
check(mb and mb.shown, "minimap: the button is there")
check(ns.settings.minimapAngle == 265, "minimap: its default place")
SlashCmdList.FOREVERCOURIER("minimap")
check(not mb.shown and ns.settings.minimap == false, "minimap: /courier minimap hides it")
SlashCmdList.FOREVERCOURIER("rules")
local tick = ForeverCourierRules.minimapTick
check(tick and tick.checked == false, "minimap: the rules window's tick follows /courier minimap")
tick.scripts.OnClick(tick)
check(mb.shown and ns.settings.minimap == true, "minimap: the tick shows the button again")
GameTooltip = NewWidget("GameTooltip", "GameTooltip")  -- the tooltip test above swapped it
mb.scripts.OnEnter(mb); mb.scripts.OnDragStart(mb); mb.scripts.OnUpdate(mb); mb.scripts.OnDragStop(mb)
check(type(ns.settings.minimapAngle) == "number" and ns.settings.minimapAngle ~= 265, "minimap: dragging saves its place")
printed = {}
mb.scripts.OnClick(mb, "RightButton")
check(#printed > 0, "minimap: right-click prints what the bags would send")
mb.scripts.OnClick(mb, "LeftButton")
check(not ForeverCourierRules:IsShown(), "minimap: left-click closes the rules window")

---- Alt-click in the bags: keep
ns.SetItemRule(2589, "clear")
KEYS.alt = true
HandleModifiedItemClick("|cff1eff00|Hitem:2589::|h[Linen Cloth]|h|r", BagLoc())
check(ns.db.items[2589] == false, "Alt-click: kept (never sent)")
HandleModifiedItemClick("|cff1eff00|Hitem:2589::|h[Linen Cloth]|h|r", BagLoc())
check(ns.db.items[2589] == nil, "Alt-click again: not kept any more")
KEYS.shift = true
HandleModifiedItemClick("|Hitem:2589::|h[Linen Cloth]|h", BagLoc())
check(ns.db.items[2589] == nil, "Alt+Shift-click: left to Blizzard")
KEYS.shift, KEYS.button = nil, "RightButton"
HandleModifiedItemClick("|Hitem:2589::|h[Linen Cloth]|h", BagLoc())
check(ns.db.items[2589] == nil, "Alt-right-click: left alone")
KEYS.button = nil
ns.settings.altKeep = false
HandleModifiedItemClick("|Hitem:2589::|h[Linen Cloth]|h", BagLoc())
check(ns.db.items[2589] == nil, "Alt-click does nothing when turned off")
ns.settings.altKeep = true
KEYS.alt = nil

---- Bind on equip gear
Fill({ { id = 7000, q = 2 }, { id = 7001, q = 3 }, { id = 7001, q = 3, bound = true }, { id = 7002, q = 3 },
       { id = 7000, q = 1 }, { id = 2589, n = 5 } })
local function Has(p, to, id)
    for _, m in ipairs(p) do if m.to == to and m.items[id] then return m.items[id] end end
end
ns.db.boe = nil
check(not Has(ns.Plan(), "Pella Doss", 7000), "BoE: nothing sent without the rule")
ns.SetBoERule("pella doss")
local p = ns.Plan()
check(ns.db.boe == "Pella Doss", "BoE: the rule saves a tidy name")
check(Has(p, "Pella Doss", 7000) == 1 and Has(p, "Pella Doss", 7001) == 1,
      "BoE: unbound green+ armour and weapons go (one each: bound and white copies stay)")
check(not Has(p, "Pella Doss", 7002), "BoE: bind on pickup gear never goes")
ns.SetItemRule(7001, "keep")
check(not Has(ns.Plan(), "Pella Doss", 7001), "BoE: an item rule (keep) beats it")
ns.SetItemRule(7001, "clear")
check(ns.Route(7000) == nil, "BoE: the tooltip (no bag slot) shows no BoE route")
ns.SetBoERule("clear")
check(ns.db.boe == nil, "BoE: cleared")

print(failures == 0 and "\nall passed" or ("\n" .. failures .. " FAILED"))
os.exit(failures == 0 and 0 or 1)
