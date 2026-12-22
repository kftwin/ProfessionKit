-- Drive the window with controller buttons through the real catcher frame.
local harness, addon = Harness, ProfessionKitAddon
local UI = addon.UI
harness.Event("ADDON_LOADED", "ProfessionKit")
addon.Open(186); harness.Advance(1)
local pad = addon.Gamepad.catcher
local function Press(button, holdSeconds) local propagated = harness.Pad(pad, button, holdSeconds); harness.Advance(0.3); return propagated end
local function SelectedIndex()
    for index, recipe in ipairs(UI.rows) do if recipe.id == addon.state.selected then return index end end
end

harness.Check("The ProfessionKit window takes controller buttons", pad.gamePadButtons == true)
harness.Check("Controller hints stay hidden without an active controller", not addon.Gamepad.hints:IsShown())

addon.state.selected = UI.rows[1].id; UI.RefreshList()
local propagated = Press("PADDDOWN")
harness.Check("D-pad down selects the next recipe and shows its details", SelectedIndex() == 2
    and UI.selectedRecipe == UI.rows[2], UI.recipeTitle:GetText())
harness.Check("A handled button is kept from the game and passing input on is restored at release",
    propagated == false and pad.propagatesInput == true)
harness.Check("Using the controller shows the controls strip under the window", addon.Gamepad.hints:IsShown()
    and addon.Gamepad.hints.label:GetText():find("A Create", 1, true) ~= nil)
harness.Snapshot("gamepad-controls")
Press("PADDUP"); Press("PADDUP")
harness.Check("D-pad up stops at the first recipe", SelectedIndex() == 1)
Press("PADDDOWN", 0.5)
harness.Check("Holding the D-pad repeats after a short delay", SelectedIndex() == 3, tostring(SelectedIndex()))
for _ = 1, #UI.rows do Press("PADDDOWN") end
harness.Check("D-pad down reaches the last recipe and scrolls it into view", SelectedIndex() == #UI.rows
    and (not UI.recipeScrollBar:IsShown() or UI.recipeScrollOffset > 0))
harness.Check("Unhandled controller buttons pass through to the game", Press("PAD5") == true)

addon.state.selected = 2657; UI.RefreshList(true)
UI.quantity:SetText("1")
Press("PADDRIGHT"); Press("PADDRIGHT")
harness.Check("D-pad right raises the craft quantity", UI.quantity:GetText() == "3", UI.quantity:GetText())
Press("PADDLEFT")
harness.Check("D-pad left lowers the craft quantity", UI.quantity:GetText() == "2", UI.quantity:GetText())

Press("PAD4")
harness.Check("Triangle pins the selected recipe", ProfessionKitDB.pinnedRecipes[2657] == true and UI.pinRecipe.label:GetText() == "Unpin recipe")
Press("PAD4")
harness.Check("Triangle again unpins it", ProfessionKitDB.pinnedRecipes[2657] == nil)

local sort = addon.state.sort
Press("PADRTRIGGER")
harness.Check("R2 moves to the next sort", addon.state.sort ~= sort and UI.priceSort.selectionActive, tostring(addon.state.sort))
Press("PADLTRIGGER")
harness.Check("L2 moves back to the previous sort", addon.state.sort == sort)

Press("PADBACK")
harness.Check("Back toggles Unlearned recipes", addon.state.showUnlearned == true and UI.showUnlearned:GetChecked())
Press("PADBACK")
harness.Check("Back toggles Unlearned off again", addon.state.showUnlearned == false)

Press("PADRSHOULDER"); harness.Advance(1)
harness.Check("R1 opens the next profession", addon.state.professionID == 197, tostring(addon.state.professionID))
Press("PADLSHOULDER"); harness.Advance(1)
harness.Check("L1 opens the previous profession", addon.state.professionID == 186, tostring(addon.state.professionID))
Press("PADLSHOULDER"); harness.Advance(1)
harness.Check("L1 on the first profession wraps to the last", addon.state.professionID == harness.professions[#harness.professions].id,
    tostring(addon.state.professionID))
Press("PADRSHOULDER"); harness.Advance(1)

addon.state.selected = 2657; UI.RefreshList(true)
UI.quantity:SetText("2")
local crafts = #harness.crafts
harness.Pad(pad, "PAD1")
harness.Check("Cross crafts the entered quantity on the button press", #harness.crafts == crafts + 1
    and harness.crafts[#harness.crafts].id == 2657 and harness.crafts[#harness.crafts].count == 2)
harness.Advance(0.3)
harness.Pad(pad, "PAD3")
harness.Check("Square does not start a second batch while one runs", #harness.crafts == crafts + 1)
pad:Run("OnGamePadButtonDown", "PAD1")
harness.Check("Releasing Cross is what crafts, as with a mouse click", #harness.crafts == crafts + 1)
pad:Run("OnGamePadButtonUp", "PAD3")
harness.Check("Releasing a different button never crafts", #harness.crafts == crafts + 1)
pad:Run("OnGamePadButtonUp", "PAD1")

pad:Run("OnGamePadButtonDown", "PADDDOWN")
harness.Event("PLAYER_REGEN_DISABLED")
harness.combat = true
harness.Check("Entering combat drops a held D-pad and passes input on", pad.held == nil and pad.propagatesInput == true)
local before = addon.state.selected
harness.Pad(pad, "PADDDOWN")
harness.Check("Controller buttons do nothing in the window during combat", addon.state.selected == before)
harness.combat = false

-- ProfessionKit_API: what another addon (PadSmith) reads and adds.
local API = ProfessionKit_API
local events = {}
API.RegisterCallback(function(event) events[#events + 1] = event end)
API.RegisterCallback(function() error("another addon's bug") end)
addon.state.selected = 2657; UI.RefreshList(true)
UI.quantity:SetText("3")
local selection = API.GetSelection()
harness.Check("The API reports the selected recipe, its quantity and materials per craft", selection and selection.id == 2657
    and selection.quantity == 3 and #selection.reagents > 0 and selection.reagents[1][2] > 0 and API.GetFrame() == UI.frame,
    selection and (selection.id .. " x" .. selection.quantity))
harness.Check("Changing recipe or quantity tells registered addons, even when one of them errors", #events > 0
    and events[#events] == "selection" and UI.frame:IsShown())
harness.Check("Addons may only claim the free stick buttons", API.AddGamepadAction("PAD1", "Steal", function() end) == false
    and API.AddGamepadAction("PADLSTICK", "Add to PadSmith", function() events[#events + 1] = "L3" end) == true
    and API.AddGamepadAction("PADLSTICK", "Again", function() end) == false)
local function Saw(name, from) for index = from, #events do if events[index] == name then return true end end end
local mark = #events + 1
propagated = Press("PADLSTICK")
harness.Check("L3 runs the added action and keeps the button from the game", Saw("L3", mark) and propagated == false)
harness.Check("The controls strip lists the added action on its own line", addon.Gamepad.hints.extra:IsShown()
    and addon.Gamepad.hints.extra:GetText():find("Add to PadSmith", 1, true) ~= nil
    and addon.Gamepad.hints.label:GetText():find("A Create", 1, true) ~= nil)
harness.combat = true
local count = #events
harness.Pad(pad, "PADLSTICK")
harness.Check("An added action never runs in combat", not Saw("L3", count + 1))
harness.combat = false

Press("PAD2")
harness.Check("Circle closes the window", not UI.frame:IsShown())
harness.Check("Closing tells registered addons and the API stops reporting a selection", Saw("hide", count + 1) and API.GetSelection() == nil)
