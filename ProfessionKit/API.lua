local _, addon = ...
local UI = addon.UI

-- A small read-only window into ProfessionKit for other addons (Ken's PadSmith uses it to add a recipe's
-- materials to its shopping list). Nothing here crafts, buys or changes ProfessionKit's own state.
local API = {version = 1}
ProfessionKit_API = API
addon.API = API

local callbacks = {}

local function Notify(event)
    local handler = geterrorhandler and geterrorhandler()
    for _, callback in ipairs(callbacks) do
        -- Another addon's error must not break this window; report it the normal way and carry on.
        local ok, problem = pcall(callback, event)
        if not ok and handler then handler(problem) end
    end
end

-- callback(event): "show", "hide", or "selection" (a different recipe, or a new quantity).
function API.RegisterCallback(callback)
    if type(callback) == "function" then callbacks[#callbacks + 1] = callback end
end

function API.GetFrame()
    return UI.frame
end

-- The selected recipe while the window is shown: id, name, learned, quantity (what Create would make,
-- at least 1) and the required materials per craft as { {itemID, count}, ... }. nil when closed.
function API.GetSelection()
    local recipe = UI.frame and UI.frame:IsShown() and UI.selectedRecipe
    if not recipe then return nil end
    local quantity = recipe.canCreateMultiple and UI.quantity and tonumber(UI.quantity:GetText()) or 1
    local reagents = {}
    for _, reagent in ipairs(recipe.reagents or {}) do
        if reagent.id and (reagent.required or 0) > 0 then reagents[#reagents + 1] = {reagent.id, reagent.required} end
    end
    return {id = recipe.id, name = recipe.name, learned = recipe.learned and true or false,
        quantity = math.max(1, quantity), reagents = reagents, complete = recipe.knownReagents ~= false}
end

-- Lets another addon use a controller button ProfessionKit leaves free (the stick clicks) while the window
-- is open. fn runs on the button press, out of combat only; label is shown in the controls strip.
function API.AddGamepadAction(button, label, fn)
    return addon.Gamepad.AddAction(button, label, fn)
end

function API.Attach(frame)
    frame:HookScript("OnShow", function() Notify("show") end)
    frame:HookScript("OnHide", function() Notify("hide") end)
    local detail = UI.Detail
    function UI.Detail(...)
        local before = UI.selectedRecipe
        detail(...)
        if UI.selectedRecipe ~= before then Notify("selection") end
    end
    UI.quantity:HookScript("OnTextChanged", function() Notify("selection") end)
end
