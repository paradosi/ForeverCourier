---- Send — mail the plan, one letter at a time
--
-- Each step plans again from the bags (Rules.lua's ns.Plan), so a letter that
-- went out is simply gone from the next plan, and items moved by hand mid-run
-- can't be sent twice. One step:
--   1. switch the mail window to Send Mail (attachments need it showing:
--      Blizzard calls SetSendMailShowing(false) on the Inbox tab)
--   2. attach up to 12 slots for the first recipient (pick up, click slot i)
--   3. wait for the attachments to register, check the postage is affordable
--   4. SendMail(to, subject) ourselves, with money and C.O.D. set to 0: Blizzard's
--      Send button reads the To/Subject boxes, which we leave alone
--   5. MAIL_SEND_SUCCESS -> short pause -> next step; MAIL_FAILED, a closed
--      mailbox or 15 s of silence stop the run and say why
-- A letter the server refused leaves its attachments in the Send Mail tab, in
-- sight, for the player to send or take back.
--
-- The run refuses to start while the Send Mail tab already holds items: that is
-- someone's letter in progress, and we'd mail it to the wrong person.

local _, ns = ...

local SETTLE = 0.3      -- seconds for attachments to register before checking them
local BETWEEN = 0.6     -- pause after a letter goes, so the bags catch up
local TIMEOUT = 15      -- no answer from the server: give up
local SUBJECT_MAX = 64  -- SendMailSubjectEditBox's letter limit

local run               -- the run in progress, or nil
local mailOpen = false

local function MaxSlots() return ATTACHMENTS_MAX_SEND or 12 end

local function Attached()
    local n = 0
    for i = 1, MaxSlots() do
        if HasSendMailItem(i) then n = n + 1 end
    end
    return n
end

function ns.IsSending() return run ~= nil end
function ns.IsMailOpen() return mailOpen end

-- "Peacebloom x40, Silverleaf x20, …" up to the subject limit
local function Subject(items)
    local parts = {}
    for id, n in pairs(items) do
        table.insert(parts, { name = C_Item.GetItemNameByID(id) or ("item " .. id), n = n })
    end
    table.sort(parts, function(a, b) return a.n > b.n end)
    local s = ""
    for _, p in ipairs(parts) do
        local piece = (s == "" and "" or ", ") .. p.name .. " x" .. p.n
        if #s + #piece > SUBJECT_MAX - 2 then return s .. ", …" end
        s = s .. piece
    end
    return s ~= "" and s or "Forever Mail Courier"
end

local function Summary()
    local parts = {}
    for _, t in ipairs(run.totals) do
        table.insert(parts, ("%s %d letter%s (%d item%s)"):format(t.to, t.letters,
            t.letters == 1 and "" or "s", t.items, t.items == 1 and "" or "s"))
    end
    return table.concat(parts, ", ")
end

local function Finish(msg)
    if not run then return end
    local summary = #run.totals > 0 and ("sent: " .. Summary() .. ".") or nil
    run = nil
    if msg then ns.Print(msg) end
    if summary then ns.Print(summary) end
    if ns.RefreshPanel then ns.RefreshPanel() end
end

function ns.StopSending(why)
    if run then Finish(why) end
end

local Step

-- Arm a timer that only fires if nothing has moved the run on in the meantime
local function After(sec, fn)
    run.token = run.token + 1
    local token, r = run.token, run
    C_Timer.After(sec, function()
        if run == r and run.token == token then fn() end
    end)
end

local function Credit(letter)
    for _, t in ipairs(run.totals) do
        if ns.Normal(t.to) == ns.Normal(letter.to) then
            t.letters, t.items = t.letters + 1, t.items + letter.count
            return
        end
    end
    table.insert(run.totals, { to = letter.to, letters = 1, items = letter.count })
end

local function Post(letter, tries)
    if not mailOpen then return Finish("the mailbox closed.") end
    local n = Attached()
    if n < letter.slots and tries < 3 then
        return After(SETTLE, function() Post(letter, tries + 1) end)
    end
    if n == 0 then
        -- the bags may not have caught up with the last letter yet: plan again, once
        if run.retried then return Finish("couldn't attach anything for " .. letter.to .. "; stopped.") end
        run.retried = true
        return After(1, Step)
    end
    run.retried = false
    if GetSendMailPrice() > GetMoney() then
        ClearSendMail()
        return Finish("not enough money for the postage; stopped.")
    end
    local items = {}
    letter.count = 0
    for i = 1, MaxSlots() do
        local _, itemID, _, count = GetSendMailItem(i)
        if itemID then
            items[itemID] = (items[itemID] or 0) + (count or 1)
            letter.count = letter.count + (count or 1)
        end
    end
    SetSendMailMoney(0)
    SetSendMailCOD(0)
    run.waiting, run.error = letter, nil
    After(TIMEOUT, function() Finish("no answer from the server for " .. TIMEOUT .. " s; stopped.") end)
    if ns.RefreshPanel then ns.RefreshPanel() end
    SendMail(letter.to, Subject(items), "")
end

function Step()
    if not run then return end
    if not mailOpen then return Finish("the mailbox closed.") end
    local mail = ns.Plan()[1]
    if not mail then return Finish(#run.totals == 0 and "nothing to send." or nil) end

    if not (SendMailFrame and SendMailFrame:IsShown()) and MailFrameTab_OnClick then
        MailFrameTab_OnClick(nil, 2)
    end
    if Attached() > 0 then
        return Finish("the Send Mail tab already holds items: send or clear them first.")
    end

    local slots = 0
    for i, s in ipairs(mail.slots) do
        if i > MaxSlots() then break end
        ClearCursor()
        C_Container.PickupContainerItem(s.bag, s.slot)
        ClickSendMailItemButton(i)
        if CursorHasItem() then ClearCursor() end
        slots = slots + 1
    end
    Post({ to = mail.to, slots = slots }, 0)
end

function ns.StartSending()
    if run then return ns.Print("already sending.") end
    if not mailOpen then return ns.Print("open a mailbox first.") end
    if InCombatLockdown() then return ns.Print("not in combat.") end
    local plan = ns.Plan()
    if #plan == 0 then return ns.Print("nothing in your bags matches a rule.") end
    run = { totals = {}, token = 0 }
    if ns.RefreshPanel then ns.RefreshPanel() end
    Step()
end

---- Server answers

ns:On("MAIL_SHOW", function()
    mailOpen = true
    if ns.RefreshPanel then ns.RefreshPanel() end
end)

ns:On("MAIL_CLOSED", function()
    mailOpen = false
    if run then Finish("the mailbox closed.") end
    if ns.RefreshPanel then ns.RefreshPanel() end
end)

ns:On("MAIL_SEND_SUCCESS", function()
    if not (run and run.waiting) then return end
    Credit(run.waiting)
    run.waiting = nil
    if ns.RefreshPanel then ns.RefreshPanel() end
    After(BETWEEN, Step)
end)

ns:On("MAIL_FAILED", function()
    if not (run and run.waiting) then return end
    local to = run.waiting.to
    Finish(("the letter to %s was refused%s. Its items are still in the Send Mail tab.")
        :format(to, run.error and (": " .. run.error) or ""))
end)

-- The reason a letter fails ("Cannot find player", "That player's mailbox is full")
ns:On("UI_ERROR_MESSAGE", function(_, _, message)
    if run and run.waiting and type(message) == "string" then run.error = message end
end)
