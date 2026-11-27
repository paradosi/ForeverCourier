---- Minimap — Forever Courier's button on the minimap's edge (MinimapButton.lua)
--
-- Left-click opens or closes the rules window (sending itself needs the mailbox,
-- where the panel's Send all button is). Right-click prints what the bags would
-- send now, to whom, in how many letters. settings.minimap shows or hides it
-- (the tick in the rules window, /courier minimap); settings.minimapAngle is
-- where it sits. Created from Core's PLAYER_LOGIN: ns:On keeps one handler per event.

local _, ns = ...

local button

function ns.UpdateMinimapButton()
    if button then button:Update() end
end

-- What a Send all would do right now
local function PrintPlan()
    local plan = ns.Plan()
    if #plan == 0 then
        ns.Print("nothing in your bags has a rule sending it to someone else.")
        return
    end
    for _, mail in ipairs(plan) do
        local n = 0
        for _, slot in ipairs(mail.slots) do n = n + slot.count end
        local letters = ns.Letters(mail)
        ns.Print(("%s: %d item%s, %d letter%s."):format(mail.to, n, n == 1 and "" or "s",
            letters, letters == 1 and "" or "s"))
    end
end

function ns.CreateMinimapButton()
    button = ns.MinimapButton({
        name = "ForeverCourierMinimapButton",
        icon = "Interface\\AddOns\\ForeverCourier\\media\\textures\\logo",
        title = "Forever Mail Courier",
        lines = { "Left-click: open or close the rules", "Right-click: what your bags would send" },
        db = ns.settings,
        onClick = function(mouseButton)
            if mouseButton == "RightButton" then PrintPlan() else ns.ToggleRules() end
        end,
    })
end
