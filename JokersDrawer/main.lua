-- Joker's Drawer: an expandable inventory for large Joker and consumable counts.
JokersDrawer = {
    mod = SMODS.current_mod,
    config = SMODS.current_mod.config,
    tab = 'jokers',
    page = 1,
    show_hidden = false,
    confirm = false,
}
local D = JokersDrawer

D.inventory = assert(SMODS.load_file('src/inventory.lua'))()
D.organize = assert(SMODS.load_file('src/organize.lua'))()
assert(SMODS.load_file('src/view.lua'))()

SMODS.Keybind {
    key = 'toggle',
    key_pressed = D.config.key,
    action = function() D.toggle() end,
}

-- The button is a stage object, so the game removes it with the run.
local start_run = Game.start_run
function Game:start_run(args)
    D.organize.reset()
    D.show_hidden = false
    start_run(self, args)
    D.make_button()
end

local update = Game.update
function Game:update(dt)
    update(self, dt)
    D.update(love.timer.getDelta())
end

-- While a position is being typed, digits belong to the drawer and not to the
-- game or to other mods' shortcuts.
local key_press = Controller.key_press
function Controller:key_press(key)
    if D.key(key) then return end
    return key_press(self, key)
end
