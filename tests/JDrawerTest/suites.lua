local D = JokersDrawer
local I = D.inventory
local N = 34 -- enough Jokers for several pages at medium size

local function abilities(area)
    local out = {}
    for i, c in ipairs(area.cards) do out[c] = STR_PACK({ c.ability.extra or 0, c.ability.mult, c.ability.x_mult, c.edition or {}, c.sell_cost and tostring(c.sell_cost) }) end
    return out
end
local O = D.organize
local function panel()
    for _, s in ipairs(D.grid and D.grid.slots or {}) do if s.children.panel then return s.children.panel, s end end
end
-- An enabled drawer button: beside the selected card first, then the fixed ones.
local function footer_button(T, cb, v)
    return (panel() and T.button(panel(), cb, v)) or T.button(G.OVERLAY_MENU, cb, v)
end
local function press(T, cb, v) T.click(footer_button(T, cb, v)); T.frames(4) end
local function move_to(T, v) if not D.moving then press(T, 'jdrawer_moving') end; press(T, 'jdrawer_move', v) end
local function finish(T) T.wait_until(function() return not D.busy end, 1500, 'sale or use'); T.frames(10) end
local function open(T)
    T.idle(); T.key(D.config.key); T.frames(40)
    if not D.is_open() then
        local l = {}
        for k, v in pairs(G.CONTROLLER.locks) do if v then l[#l + 1] = tostring(k) end end
        T.log('OPEN FAILED ready=' .. tostring(I.ready()), 'overlay=' .. tostring(G.OVERLAY_MENU), 'paused=' .. tostring(G.SETTINGS.paused),
            'state=' .. tostring(G.STATE), 'locks=' .. table.concat(l, ','), 'text_hook=' .. tostring(G.CONTROLLER.text_input_hook))
    end
    return D.is_open()
end

local suites = {}
local function suite(name, f) suites[name] = f end

suite('environment', function(T)
    T.log('save dir', love.filesystem.getSaveDirectory())
    T.log('balatro', tostring(G.VERSION), 'smods', tostring(SMODS.version), 'lovely', tostring(require('lovely').version))
    for _, m in ipairs(SMODS.mod_list) do
        if m.can_load then T.log('mod', m.id, tostring(m.version)) end
    end
    T.check('drawer loaded', D and D.mod and D.mod.can_load)
    T.check('steam disabled in sandbox', G.STEAM == nil)
end)

suite('start run', function(T)
    T.key(D.config.key); T.frames(10)
    T.check('shortcut does nothing on the main menu', not G.OVERLAY_MENU)
    G.FUNCS.start_run(nil, { stake = 1, seed = 'JDRAWER1' })
    T.wait_until(function() return G.STAGE == G.STAGES.RUN and G.STATE == G.STATES.BLIND_SELECT and G.blind_select end, 4000, 'blind select')
    T.idle(); T.frames(60)
    T.check('in-run button created', D.hud and not D.hud.REMOVED)
    T.shot('01_button_blind_select')
    local hud_button = D.hud:get_UIE_by_ID('jdrawer_button')
    T.point(T.at(hud_button))
    T.click(hud_button); T.frames(40)
    T.check('button opens the drawer', D.is_open())
    T.shot('02_empty')
    T.key('escape'); T.frames(20)
    T.check('escape closes it', not D.is_open() and not G.OVERLAY_MENU and not G.SETTINGS.paused)
end)

suite('fill', function(T)
    G.jokers.config.card_limit = 60
    G.consumeables.config.card_limit = 12
    local keys, skip = {}, { j_joker_stencil = 1, j_ceremonial = 1, j_madness = 1, j_riff_raff = 1, j_marble = 1, j_burglar = 1, j_chicot = 1, j_perkeo = 1 }
    keys = { 'j_joker', 'j_campfire', 'j_blueprint', 'j_wee', 'j_square', 'j_half', 'j_photograph', 'j_caino', 'j_hologram' }
    local have = {}; for _, k in ipairs(keys) do have[k] = true end
    local cry, aij = 0, 0
    for _, c in ipairs(G.P_CENTER_POOLS.Joker) do
        if c.key:find('^j_cry_') and cry < 5 and type(c.rarity) == 'number' then keys[#keys + 1] = c.key; have[c.key] = true; cry = cry + 1 end
        if c.key:find('^j_aij_') and aij < 5 and type(c.rarity) == 'number' and c.key ~= 'j_aij_the_treachery_of_jokers' then keys[#keys + 1] = c.key; have[c.key] = true; aij = aij + 1 end
    end
    for _, c in ipairs(G.P_CENTER_POOLS.Joker) do
        if #keys >= N then break end
        if not c.key:find('_.*_.*_') and not have[c.key] and not skip[c.key] and c.order and c.order <= 60 and not c.mod then keys[#keys + 1] = c.key end
    end
    for i, k in ipairs(keys) do
        local ed = ({ [2] = 'e_foil', [3] = 'e_holo', [4] = 'e_polychrome', [5] = 'e_negative', [6] = 'e_cry_glitched', [12] = 'e_cry_mosaic' })[i]
        if ed and not G.P_CENTERS[ed] then ed = nil end -- Cryptid editions
        local ok, err = pcall(SMODS.add_card, { key = k, area = G.jokers, no_edition = not ed, edition = ed, skip_materialize = true })
        if not ok then T.log('could not add', k, err) end
        T.frames(1)
    end
    for _, k in ipairs { 'c_fool', 'c_mercury', 'c_hermit', 'c_magician', 'c_black_hole' } do
        SMODS.add_card { key = k, area = G.consumeables, skip_materialize = true }
    end
    T.idle(); T.frames(60)
    G.jokers.cards[7]:set_eternal(true)
    G.jokers.cards[8]:set_rental(true)
    G.jokers.cards[9].ability.perishable = true; G.jokers.cards[9].ability.perish_tally = 3
    T.idle(); T.frames(60)
    T.log('jokers', #G.jokers.cards, T.keys(G.jokers))
    T.check('enough jokers', #G.jokers.cards >= 30, #G.jokers.cards)
    T.shot('03_native_row')
end)

suite('viewing changes nothing', function(T)
    local cards, ab, count = {}, abilities(G.jokers), #G.I.CARD
    for i, c in ipairs(G.jokers.cards) do cards[i] = c end
    T.check('opens with key', open(T))
    T.shot('04_medium_p1')
    T.check('no Card objects created', #G.I.CARD == count, #G.I.CARD .. ' vs ' .. count)
    T.check('page 1 slots', #D.grid.slots == 30, #D.grid.slots)
    T.click(footer_button(T, 'jdrawer_page', 1))
    T.check('page 2', D.page == 2 and #D.grid.slots == #cards - 30, D.page .. ' ' .. #D.grid.slots)
    T.shot('05_medium_p2')
    T.click(footer_button(T, 'jdrawer_size'))
    T.check('large size', #D.grid.slots == 14 or D.page > 2, #D.grid.slots)
    T.shot('06_large')
    T.click(footer_button(T, 'jdrawer_size'))
    T.check('small shows everything', #D.grid.slots == #cards and D.page == 1)
    T.shot('07_small')
    T.click(footer_button(T, 'jdrawer_size'))
    T.click(footer_button(T, 'jdrawer_tab', 'consumables'))
    T.check('consumables tab', D.tab == 'consumables' and #D.grid.slots == #G.consumeables.cards)
    T.shot('08_consumables')
    T.click(footer_button(T, 'jdrawer_tab', 'jokers'))
    for n, name in ipairs { 'left', 'mid', 'right' } do
        T.point(T.at(D.grid.slots[({ 1, 15, 30 })[n]])); T.frames(20)
        T.check('tooltip ' .. name, D.grid.slots[({ 1, 15, 30 })[n]].children.h_popup ~= nil)
        T.shot('09_tooltip_' .. name)
    end
    local covered = {}
    for i, s in ipairs(D.grid.slots) do
        T.point(T.at(s)); T.frames(6)
        if G.CONTROLLER.hovering.target ~= s then covered[#covered + 1] = i end
    end
    T.check('no tooltip covers its own card', #covered == 0, table.concat(covered, ','))
    T.key(D.config.key); T.frames(30)
    T.check('key closes', not D.is_open() and not G.SETTINGS.paused)
    local same, same_ab = true, true
    local ab2 = abilities(G.jokers)
    for i, c in ipairs(cards) do
        if G.jokers.cards[i] ~= c or c.area ~= G.jokers then same = false end
        if ab[c] ~= ab2[c] then same_ab = false; T.log('ability differs', c.config.center.key) end
    end
    T.check('same objects, same order, same area', same)
    T.check('abilities and editions unchanged', same_ab)
end)

suite('moving', function(T)
    open(T)
    local c = G.jokers.cards[3]
    T.click(D.grid.slots[3])
    T.check('click selects', D.selected == c)
    T.shot('10_selected')
    move_to(T, #G.jokers.cards)
    T.check('Last moves and follows page', G.jokers.cards[#G.jokers.cards] == c and D.page == 2)
    local before = T.keys(G.jokers)
    D.close(); T.frames(120)
    T.check('order holds after native sorting', T.keys(G.jokers) == before)
    open(T); T.click(D.grid.slots[1])
    -- Pinned: cards sort themselves to the left; nothing may cross them.
    D.close(); T.frames(10)
    local p = G.jokers.cards[1]
    p.pinned = true
    T.frames(30)
    T.check('pinned card cannot move', not I.can_move(G.jokers, p, 5))
    T.check('cannot cross a pinned card', not I.can_move(G.jokers, G.jokers.cards[4], 1) and I.can_move(G.jokers, G.jokers.cards[4], 2))
    T.check('First stops at pinned', I.furthest(G.jokers, G.jokers.cards[4], -1) == 2)
    p.pinned = nil
    G.GAME.cry_fastened = true
    T.check('cry_fastened locks order', not I.can_move(G.jokers, G.jokers.cards[4], 2))
    G.GAME.cry_fastened = nil
end)

-- Real press, movement and release through the game's own controller.
local function drag(T, slot, x, y, shot)
    T.point(T.at(slot)); T.press()
    T.point(x, y); T.frames(15)
    if shot then T.shot(shot) end
    T.release(); T.frames(6)
end

suite('dragging', function(T)
    D.page = 1; open(T)
    local a, before = G.jokers, {}
    for i, c in ipairs(a.cards) do before[i] = c end
    local c = a.cards[3]
    local x, y = T.at(D.grid.slots[6])
    drag(T, D.grid.slots[3], x, y, '14_dragging')
    T.check('drag forward lands on the drop position', a.cards[6] == c, I.index_of(a, c))
    T.check('cards between shift by one', a.cards[3] == before[4] and a.cards[5] == before[6] and a.cards[7] == before[7])
    x, y = T.at(D.grid.slots[2])
    drag(T, D.grid.slots[6], x, y)
    T.check('drag backward', a.cards[2] == c, I.index_of(a, c))
    x, y = T.at(D.grid, 1.04, 0.5)
    drag(T, D.grid.slots[2], x, y)
    T.check('drop right of the grid goes to next page', I.index_of(a, c) == 31 and D.page == 2, I.index_of(a, c))
    x, y = T.at(D.grid, -0.04, 0.5)
    drag(T, D.grid.slots[1], x, y)
    T.check('drop left of the grid goes to previous page', I.index_of(a, c) == 30 and D.page == 1, I.index_of(a, c))
    a.cards[1].pinned = true
    local m = a.cards[5]
    x, y = T.at(D.grid.slots[1])
    drag(T, D.grid.slots[5], x, y)
    T.check('drag stops at a pinned card', I.index_of(a, m) == 2, I.index_of(a, m))
    a.cards[1].pinned = nil
    local order = T.keys(a)
    T.point(T.at(D.grid.slots[4])); T.press(); T.point(T.at(D.grid.slots[9])); T.frames(5)
    T.key(D.config.key); T.release(); T.frames(30)
    T.check('closing mid-drag changes nothing', T.keys(a) == order and not D.is_open() and not G.SETTINGS.paused)
    G.GAME.cry_fastened = true
    open(T)
    x, y = T.at(D.grid.slots[9])
    drag(T, D.grid.slots[4], x, y)
    T.check('locked order cannot be dragged', T.keys(a) == order)
    G.GAME.cry_fastened = nil
    D.close(); T.frames(120)
    T.check('order holds after dragging', T.keys(a) == order)
end)

suite('card controls', function(T)
    D.page = 1; open(T)
    T.check('no selling controls at the bottom', not T.button(G.OVERLAY_MENU, 'jdrawer_sell') and not T.button(G.OVERLAY_MENU, 'jdrawer_move'))
    local bad = {}
    for _, i in ipairs { 1, 5, 6, 10, 11, 21, 25, 26, 30 } do
        T.click(D.grid.slots[i]); T.frames(10)
        local p, s = panel()
        local ok = p and s == D.grid.slots[i] and p.T.x + G.ROOM.T.x >= 0 and p.T.y + G.ROOM.T.y >= 0
            and (p.T.x + p.T.w + G.ROOM.T.x) * G.TILESCALE * G.TILESIZE <= love.graphics.getWidth() and (p.T.y + p.T.h + G.ROOM.T.y) * G.TILESCALE * G.TILESIZE <= love.graphics.getHeight()
            and (p.T.x + p.T.w <= s.T.x or p.T.x >= s.T.x + s.T.w)
        if ok then
            local x = p.T.x + p.T.w < s.T.x and s.T.x - p.T.x - p.T.w or p.T.x - s.T.x - s.T.w
            ok = x < 0.4 -- right beside the card
        end
        if not ok then bad[#bad + 1] = i end
        -- Every button must be reachable, also over the footer.
        for _, cb in ipairs { 'jdrawer_sell', 'jdrawer_moving', 'jdrawer_flag' } do
            local b = p and T.button(p, cb)
            if b then
                T.point(T.at(b))
                if G.CONTROLLER.hovering.target ~= b then bad[#bad + 1] = i .. cb end
            end
        end
        if i == 1 or i == 30 then T.shot('19_controls_' .. i) end
        T.click(D.grid.slots[i])
    end
    T.check('controls sit beside the card and on screen', #bad == 0, table.concat(bad, ','))
    T.click(D.grid.slots[12]); T.frames(6)
    local before, p = D.selected, panel()
    T.point(T.at(p, 0.02, 0.5)); T.press(); T.release(); T.frames(4)
    T.check('clicking between the controls does nothing', D.selected == before and panel() ~= nil)

    press(T, 'jdrawer_moving')
    T.shot('20_move_to')
    T.key('2'); T.key('1')
    T.check('typed digits reach the drawer', D.typed == '21', D.typed)
    T.key('backspace'); T.key('5'); T.key('return')
    T.check('typed position moves the card', I.index_of(G.jokers, before) == 25, I.index_of(G.jokers, before))
    T.key('9'); T.key('9')
    T.shot('20_go')
    press(T, 'jdrawer_go')
    T.check('too large a number goes to the end', I.index_of(G.jokers, before) == #G.jokers.cards and D.page == 2)
    T.key('escape')
    T.check('Escape leaves typing but not the drawer', D.is_open() and not D.moving)

    -- Tooltips must not take part in cursor collision at all.
    D.page = 1; D.selected = nil; D.refresh(true); T.frames(5)
    local hits = 0
    for _, i in ipairs { 2, 5, 6, 9, 15, 16, 22, 29 } do
        T.point(T.at(D.grid.slots[i])); T.frames(8)
        local pop = D.grid.slots[i].children.h_popup
        local boxes = { [pop] = true }
        if pop.UIRoot.children[1] and pop.UIRoot.children[1].children.info then boxes[pop.UIRoot.children[1].children.info] = true end
        for box in pairs(boxes) do
            T.point(T.at(box))
            for _, n in ipairs(G.CONTROLLER.collision_list) do if n == box or boxes[n.UIBox] then hits = hits + 1 end end
            T.point(T.at(D.grid.slots[i])); T.frames(4)
        end
    end
    T.check('cursor passes through tooltips', hits == 0, hits)
    -- Drag a card that lies underneath its neighbour's tooltip.
    T.point(T.at(D.grid.slots[13])); T.frames(10)
    local c = D.grid.slots[14].card
    T.point(T.at(D.grid.slots[14])); T.press()
    T.point(T.at(D.grid.slots[18])); T.frames(10); T.release(); T.frames(6)
    T.check('drag starts under a tooltip', I.index_of(G.jokers, c) == 18, I.index_of(G.jokers, c))
    D.close(); T.idle()
end)

suite('hide and protect', function(T)
    D.page = 1; open(T)
    for i, c in ipairs(G.jokers.cards) do if c.ability.eternal then I.move(G.jokers, c, 9); break end end
    D.refresh(true)
    local a, before = G.jokers, T.keys(G.jokers)
    local c, n = a.cards[2], #a.cards
    T.click(D.grid.slots[2]); press(T, 'jdrawer_flag', 'hidden')
    T.check('hidden card leaves the grid', D.grid.slots[2].card == a.cards[3] and D.grid.slots[2].index == 3)
    T.check('hidden card keeps its place in the game', a.cards[2] == c and #a.cards == n and T.keys(a) == before and c.area == a)
    T.shot('21_hidden')
    -- Moving across a hidden card.
    local m = a.cards[3]
    T.click(D.grid.slots[2]); press(T, 'jdrawer_moving'); press(T, 'jdrawer_move', 1)
    T.check('move past a hidden card', a.cards[1] == m and I.flag(c, 'hidden'))
    press(T, 'jdrawer_show_hidden')
    T.check('Show Hidden shows it', D.show_hidden and #D.cards() == n)
    T.shot('22_show_hidden')
    local slot
    for _, s in ipairs(D.grid.slots) do if s.card == c then slot = s end end
    T.click(slot); press(T, 'jdrawer_flag', 'hidden')
    T.check('Unhide', not I.flag(c, 'hidden') and D.selected == c)
    press(T, 'jdrawer_flag', 'protected')
    T.check('protected card has no Sell', I.flag(c, 'protected') and not footer_button(T, 'jdrawer_sell'))
    G.FUNCS.jdrawer_sell(); G.FUNCS.jdrawer_sell(); T.frames(10)
    T.check('protected card cannot be sold by the drawer', not c.REMOVED and #a.cards == n and not D.busy)
    T.check('the game itself could still sell it', c:can_sell_card())
    T.shot('23_protected')
    press(T, 'jdrawer_flag', 'protected')
    T.check('Unprotect brings Sell back', footer_button(T, 'jdrawer_sell') ~= nil)
    press(T, 'jdrawer_show_hidden' ) -- off again; nothing is hidden
    D.show_hidden = false
    D.close(); T.idle()
end)

suite('selling', function(T)
    D.page = 1 -- the drawer remembers the last page
    open(T)
    for _, s in ipairs(D.grid.slots) do if s.card.ability.eternal then T.click(s); break end end
    T.check('eternal cannot be sold', D.selected and D.selected.ability.eternal and not footer_button(T, 'jdrawer_sell'))
    D.close()
    local campfire
    for _, c in ipairs(G.jokers.cards) do if c.config.center.key == 'j_campfire' then campfire = c end end
    local x0, money, n = campfire.ability.x_mult, to_number and to_number(G.GAME.dollars) or G.GAME.dollars, #G.jokers.cards
    local victim, idx
    for i, c in ipairs(G.jokers.cards) do if c.config.center.key == 'j_joker' then victim, idx = c, i end end
    I.set_flag(campfire, 'hidden', true)
    open(T)
    D.show_hidden = true
    D.page = math.ceil(idx / D.page_size()); D.refresh(true)
    local page, size, overlay = D.page, D.config.size, D.overlay
    T.click(D.grid.slots[(idx - 1) % D.page_size() + 1])
    local cost = to_number and to_number(victim.sell_cost) or victim.sell_cost
    T.click(footer_button(T, 'jdrawer_sell'))
    T.check('first click only asks', D.is_open() and D.confirm and not victim.REMOVED)
    T.shot('11_confirm_sell')
    T.click(footer_button(T, 'jdrawer_sell'))
    T.check('drawer waits for the sale', D.is_open() and D.busy ~= nil and not footer_button(T, 'jdrawer_sort', 'similar'))
    T.shot('12_selling')
    finish(T)
    T.check('drawer is still open after the sale', D.is_open() and D.overlay == overlay and G.SETTINGS.paused)
    T.check('tab, page, size and Show Hidden kept', D.tab == 'jokers' and D.page == page and D.config.size == size and D.show_hidden)
    T.check('sold card left the grid', #D.grid.slots == math.min(D.page_size(), #G.jokers.cards - (page - 1) * D.page_size()))
    T.shot('12_after_sale')
    local now = to_number and to_number(G.GAME.dollars) or G.GAME.dollars
    T.check('card sold', victim.REMOVED and #G.jokers.cards == n - 1, #G.jokers.cards)
    T.check('money received', now == money + cost, now .. ' vs ' .. money .. '+' .. cost)
    T.check('Campfire saw the sale while hidden', campfire.ability.x_mult > x0, tostring(campfire.ability.x_mult))
    -- Two sales in a row without reopening.
    local n2 = #G.jokers.cards
    for _, s in ipairs(D.grid.slots) do if I.can_sell(s.card) and s.card ~= campfire then T.click(s); break end end
    press(T, 'jdrawer_sell'); press(T, 'jdrawer_sell'); finish(T)
    T.check('second sale without reopening', #G.jokers.cards == n2 - 1 and D.is_open(), #G.jokers.cards)
    D.close(); T.idle()
    -- The last page empties: only then does the page change.
    I.set_flag(campfire, 'hidden', false)
    while #G.jokers.cards > 31 do G.jokers.cards[#G.jokers.cards]:remove(); T.frames(1) end
    T.idle()
    D.page = 2; open(T)
    T.check('one card on page 2', D.page == 2 and #D.grid.slots == 1, #D.grid.slots)
    T.click(D.grid.slots[1]); press(T, 'jdrawer_sell'); press(T, 'jdrawer_sell'); finish(T)
    T.check('page changes when it becomes empty', D.is_open() and D.page == 1 and #D.grid.slots == 30, D.page)
    -- Simulated: a card that leaves the game in another state needs the main screen.
    D.busy = { card = G.jokers.cards[1], text = '', state = -1, quiet = 0, total = 0 }
    G.SETTINGS.paused = false
    T.wait_until(function() return not D.is_open() end, 300, 'close for interaction')
    T.check('closes when the game needs the player', not D.is_open() and not G.SETTINGS.paused)
end)

suite('scoring order', function(T)
    -- Reduce to a few simple Jokers so the hand resolves quickly.
    for i = #G.jokers.cards, 1, -1 do G.jokers.cards[i]:remove() end
    T.frames(20)
    for _, k in ipairs { 'j_joker', 'j_stuntman', 'j_cavendish', 'j_gros_michel' } do
        SMODS.add_card { key = k, area = G.jokers, no_edition = true, skip_materialize = true }
    end
    T.idle(); T.frames(30)
    open(T)
    T.click(D.grid.slots[4])
    T.shot('11_scoring_select')
    T.check('click under a win-sticker tooltip selects', D.selected == G.jokers.cards[4])
    move_to(T, 1)
    D.close(); T.idle()
    local want = T.keys(G.jokers)
    T.check('gros michel first', want:find('^j_gros_michel'), want)
    local btn = G.blind_select_opts.small:get_UIE_by_ID('select_blind_button')
    T.click(btn)
    T.wait_until(function() return G.STATE == G.STATES.SELECTING_HAND and #G.hand.cards > 0 end, 3000, 'hand')
    T.idle(); T.frames(60)
    T.shot('12_button_in_blind')
    open(T); T.shot('13_open_in_blind'); D.close(); T.frames(20)
    T.check('hand intact after viewing', #G.hand.cards > 0 and G.STATE == G.STATES.SELECTING_HAND)
    local seen = {}
    local calc = Card.calculate_joker
    function Card:calculate_joker(ctx)
        if ctx and ctx.joker_main and self.area == G.jokers and not seen[self] then
            seen[self] = true; seen[#seen + 1] = self.config.center.key
        end
        return calc(self, ctx)
    end
    G.hand:add_to_highlighted(G.hand.cards[1])
    T.frames(10)
    T.click(G.buttons:get_UIE_by_ID('play_button'))
    T.frames(30)
    T.check('drawer refuses to open while scoring', not D.open())
    T.wait_until(function() return #seen >= 4 end, 3000, 'scoring')
    Card.calculate_joker = calc
    T.check('real scoring order matches drawer order', table.concat(seen, ',') == want, table.concat(seen, ',') .. ' vs ' .. want)
    T.wait_until(function() return G.STATE == G.STATES.SELECTING_HAND or G.STATE == G.STATES.ROUND_EVAL end, 4000, 'after hand')
    T.frames(60)
end)

local function num(v) return to_number and to_number(v) or v end
local function find(area, key) for i, c in ipairs(area.cards) do if c.config.center.key == key then return c, i end end end
local function pick(T, key)
    if D.is_open() then D.close(); T.frames(20) end
    D.tab, D.page = 'consumables', 1
    open(T)
    local _, i = find(G.consumeables, key)
    T.click(D.grid.slots[i])
end

suite('shop and booster', function(T)
    local cash
    T.wait_until(function()
        for _, b in ipairs(G.I.UIBOX) do cash = cash or (b.UIRoot and b:get_UIE_by_ID('cash_out_button')) end
        return cash
    end, 2000, 'cash out')
    T.frames(60)
    T.click(cash)
    T.wait_until(function() return G.STATE == G.STATES.SHOP and G.shop_booster and G.shop_booster.cards[1] end, 2000, 'shop')
    T.idle(); T.frames(60)
    T.shot('15_button_in_shop')
    T.click(D.hud:get_UIE_by_ID('jdrawer_button')); T.frames(30)
    T.check('button opens in shop', D.is_open())
    D.close(); T.frames(20)
    local n = #G.jokers.cards
    D.tab, D.page = 'jokers', 1; open(T)
    T.click(D.grid.slots[1]); T.click(footer_button(T, 'jdrawer_sell')); T.click(footer_button(T, 'jdrawer_sell'))
    finish(T)
    T.check('sell in shop, drawer open', #G.jokers.cards == n - 1 and D.is_open(), #G.jokers.cards)
    D.close(); T.idle()
    local pack = G.shop_booster.cards[1]
    pack.cost = 0
    G.FUNCS.use_card({ config = { ref_table = pack } })
    T.wait_until(function() return G.pack_cards and G.pack_cards.cards and G.pack_cards.cards[1] end, 2000, 'pack')
    T.idle(); T.frames(60)
    T.check('opens in booster pack', open(T), tostring(G.STATE))
    T.shot('16_booster')
    D.close(); T.frames(30)
    T.check('pack intact after viewing', G.pack_cards and #G.pack_cards.cards > 0)
end)

suite('using', function(T)
    for _, k in ipairs { 'c_magician', 'c_hermit', 'c_mercury' } do
        G.consumeables.config.card_limit = 5
        SMODS.add_card { key = k, area = G.consumeables, no_edition = true, skip_materialize = true }
    end
    for _, k in ipairs { 'j_joker', 'j_wee', 'j_square' } do
        SMODS.add_card { key = k, area = G.jokers, no_edition = true, skip_materialize = true }
    end
    T.idle(); T.frames(30)
    pick(T, 'c_magician')
    T.check('card needing a target cannot be used', D.selected and not footer_button(T, 'jdrawer_use'))
    T.shot('17_use')
    D.close()
    local money = num(G.GAME.dollars)
    pick(T, 'c_hermit')
    T.click(footer_button(T, 'jdrawer_use'))
    finish(T)
    T.check('drawer stays open on the same tab after use', D.is_open() and G.SETTINGS.paused and D.tab == 'consumables' and #D.grid.slots == #G.consumeables.cards)
    T.shot('18_after_use')
    T.check('Hermit doubles money and is used up', num(G.GAME.dollars) == money + math.min(money, 20) and not find(G.consumeables, 'c_hermit'), money .. ' -> ' .. num(G.GAME.dollars))
    local level = num(G.GAME.hands.Pair.level)
    pick(T, 'c_mercury')
    T.click(footer_button(T, 'jdrawer_use'))
    finish(T)
    T.check('Mercury levels up Pair', num(G.GAME.hands.Pair.level) == level + 1, num(G.GAME.hands.Pair.level))
    D.close(); T.idle()
    T.click(G.blind_select_opts.small:get_UIE_by_ID('select_blind_button'))
    T.wait_until(function() return G.STATE == G.STATES.SELECTING_HAND and #G.hand.cards > 0 end, 3000, 'hand')
    T.idle(); T.frames(60)
    local target = G.hand.cards[1]
    G.hand:add_to_highlighted(target); T.frames(10)
    pick(T, 'c_magician')
    T.click(footer_button(T, 'jdrawer_use'))
    finish(T)
    T.check('Magician enhances the selected hand card', target.config.center.key == 'm_lucky', target.config.center.key)
    D.close(); T.idle()
    D.tab = 'jokers'
end)

suite('save and reload', function(T)
    if G.STATE ~= G.STATES.SELECTING_HAND then T.log('SKIP not in a hand'); return end
    T.idle()
    open(T)
    T.click(D.grid.slots[1]); move_to(T, 3); D.close(); T.idle()
    local want = T.keys(G.jokers)
    I.set_flag(G.jokers.cards[1], 'hidden', true); I.set_flag(G.jokers.cards[2], 'protected', true)
    local clone = copy_card(G.jokers.cards[1])
    T.check('copies do not inherit Hide', not I.flag(clone, 'hidden'))
    clone:remove()
    save_run()
    local saved = STR_UNPACK(STR_PACK(G.culled_table))
    G:delete_run()
    G:start_run { savetext = saved }
    T.wait_until(function() return G.STATE == G.STATES.SELECTING_HAND end, 3000, 'reload')
    T.idle(); T.frames(60)
    T.check('order survives save and reload', T.keys(G.jokers) == want, T.keys(G.jokers) .. ' vs ' .. want)
    local c = G.jokers.cards
    T.check('Hide and Protect survive save and reload', I.flag(c[1], 'hidden') and not I.flag(c[1], 'protected')
        and I.flag(c[2], 'protected') and not I.flag(c[2], 'hidden') and not c[3].jdrawer)
    T.check('button back after reload', D.hud and not D.hud.REMOVED)
    T.check('drawer opens after reload', open(T))
    D.close()
end)

suite('organize', function(T)
    G.jokers.config.card_limit = 60
    local a = G.jokers
    local function setup(list)
        for i = #a.cards, 1, -1 do a.cards[i]:remove() end
        T.frames(3)
        for _, k in ipairs(list) do
            local key, ed = k:match('^([^+]+)%+?(.*)$')
            if G.P_CENTERS[key] then SMODS.add_card { key = key, area = a, no_edition = ed == '', edition = ed ~= '' and ed or nil, skip_materialize = true } end
        end
        T.frames(10); T.idle()
    end
    local all = function() return true end
    -- Without Cryptid its Jokers are simply left out of every row.
    local function present(want)
        local out = {}
        for k in want:gmatch('[^,]+') do if G.P_CENTERS[k] then out[#out + 1] = k end end
        return table.concat(out, ',')
    end
    local cryptid = G.P_CENTERS.j_cry_exponentia ~= nil
    local function check_order(name, want) want = present(want); T.check(name, T.keys(a) == want, T.keys(a) .. ' wanted ' .. want) end

    -- What the classifier makes of every Joker installed.
    local count, sample, positions = {}, {}, {}
    for _, c in ipairs(G.P_CENTER_POOLS.Joker) do
        local fake = { ability = { set = 'Joker' }, config = { center = c } }
        local t = O.tiers(fake)
        count[t] = (count[t] or 0) + 1
        sample[t] = sample[t] or {}
        if c.mod and #sample[t] < 6 then table.insert(sample[t], c.key) end
        local p = O.position(fake)
        if p then positions[#positions + 1] = c.key .. '=' .. p end
        O.utility(fake); O.rarity(fake)
    end
    for t = 1, 7 do T.log('tier', t, tostring(count[t]), table.concat(sample[t] or {}, ',')) end
    T.log('positional', table.concat(positions, ' '))
    local function tier_of(key) return O.tiers { ability = { set = 'Joker' }, config = { center = G.P_CENTERS[key] } } end
    local wrong = {}
    for key, t in pairs { j_joker = 2, j_stuntman = 1, j_cavendish = 4, j_misprint = 2, j_blueprint = 6, j_brainstorm = 6, j_golden = 7,
        j_scholar = 2, j_hologram = 4, j_abstract = 2, j_runner = 1, j_banner = 1, j_steel_joker = 4, j_vampire = 4, j_egg = 7,
        j_cry_exponentia = 5, j_cry_primus = 5 } do
        if G.P_CENTERS[key] and tier_of(key) ~= t then wrong[#wrong + 1] = key .. '=' .. tier_of(key) end
    end
    T.check('known Jokers are classified correctly', #wrong == 0, table.concat(wrong, ' '))
    local xchips
    for _, c in ipairs(G.P_CENTER_POOLS.Joker) do
        local f = { ability = { set = 'Joker' }, config = { center = c } }
        if not xchips and O.tiers(f) == 3 and not O.position(f) and c.key:find('^j_cry_') then xchips = c.key end
    end
    if cryptid then T.check('Cryptid XChips Joker found', xchips ~= nil) else T.log('SKIP no Cryptid'); xchips = 'none' end

    setup { 'j_cavendish', 'j_golden', 'j_joker', 'j_cry_exponentia', 'j_stuntman', xchips or 'j_joker' }
    local start = T.keys(a)
    open(T); press(T, 'jdrawer_sort', 'scoring')
    local sorted = 'j_stuntman,j_joker,' .. xchips .. ',j_cavendish,j_cry_exponentia,j_golden'
    check_order('scoring order: chips, mult, xchips, xmult, exponent, utility', sorted)
    T.shot('24_sorted')
    T.frames(120)
    check_order('sorted order holds', sorted)
    press(T, 'jdrawer_undo')
    check_order('Undo Sort restores the order', start)
    T.check('nothing left to undo', not footer_button(T, 'jdrawer_undo'))
    press(T, 'jdrawer_sort', 'scoring'); press(T, 'jdrawer_sort', 'utility')
    T.check('second sort changes the row', T.keys(a) ~= present(sorted))
    press(T, 'jdrawer_undo')
    check_order('undo goes back one sort at a time', sorted)
    D.close(); T.idle(); O.undo(a)

    setup { 'j_cavendish', 'j_blueprint', 'j_joker', 'j_stuntman' }
    O.sort(a, 'scoring', all)
    check_order('Blueprint keeps its target', 'j_stuntman,j_blueprint,j_joker,j_cavendish')
    setup { 'j_cavendish', 'j_joker', 'j_brainstorm', 'j_stuntman' }
    O.sort(a, 'scoring', all)
    check_order('Brainstorm keeps its leftmost target', 'j_cavendish,j_stuntman,j_joker,j_brainstorm')
    setup { 'j_golden', 'j_ceremonial', 'j_cavendish', 'j_joker', 'j_stuntman' }
    O.sort(a, 'scoring', all)
    local _, at = 0, nil
    for i, c in ipairs(a.cards) do if c.config.center.key == 'j_ceremonial' then at = i end end
    T.check('Ceremonial Dagger keeps its victim', a.cards[at + 1].config.center.key == 'j_cavendish', T.keys(a))
    setup { 'j_golden', 'j_joker', 'j_ceremonial' }
    O.sort(a, 'similar', all)
    T.check('Dagger with no victim stays last', a.cards[3].config.center.key == 'j_ceremonial', T.keys(a))
    setup { 'j_cavendish', 'j_joker+e_polychrome', 'j_abstract' }
    O.sort(a, 'scoring', all)
    check_order('add-and-multiply card sits between the two', 'j_abstract,j_joker,j_cavendish')
    local stacking = SMODS.Mods.StackingJokers and SMODS.Mods.StackingJokers.config
    if stacking then stacking.combine_and_stack = false end -- it would merge these
    setup { 'j_joker', 'j_cavendish', 'j_joker', 'j_golden', 'j_joker', 'j_cavendish' }
    O.sort(a, 'similar', all)
    check_order('duplicates together', 'j_joker,j_joker,j_joker,j_cavendish,j_cavendish,j_golden')
    if stacking then stacking.combine_and_stack = true end
    setup { 'j_joker', 'j_golden', 'j_hanging_chad', 'j_cavendish', 'j_cartomancer' }
    O.sort(a, 'utility', all)
    check_order('utility groups first', 'j_golden,j_cartomancer,j_hanging_chad,j_joker,j_cavendish')
    setup { 'j_joker', 'j_blueprint', 'j_cavendish', 'j_cry_exponentia', 'j_perkeo' }
    O.sort(a, 'rarity', all)
    local ok = true
    for i = 2, #a.cards do if O.rarity(a.cards[i]) > O.rarity(a.cards[i - 1]) and not O.position(a.cards[i - 1]) and not O.position(a.cards[i]) then ok = false end end
    T.check('rarest first', ok and a.cards[1].config.center.key == (cryptid and 'j_cry_exponentia' or 'j_perkeo'), T.keys(a))

    setup { 'j_cavendish', 'j_golden', 'j_joker', 'j_stuntman' }
    a.cards[1].pinned = true; T.frames(10)
    O.sort(a, 'scoring', all); T.frames(20)
    check_order('pinned card stays first', 'j_cavendish,j_stuntman,j_joker,j_golden')
    a.cards[1].pinned = nil
    setup { 'j_cavendish', 'j_golden', 'j_joker', 'j_stuntman' }
    I.set_flag(a.cards[2], 'hidden', true)
    open(T); press(T, 'jdrawer_sort', 'scoring')
    check_order('hidden card keeps its exact place', 'j_stuntman,j_golden,j_joker,j_cavendish')
    D.close(); T.idle()
    G.GAME.cry_fastened = true
    start = T.keys(a)
    open(T)
    T.check('locked order cannot be sorted', not footer_button(T, 'jdrawer_sort', 'scoring') and O.sort(a, 'rarity', all) == 'locked' and T.keys(a) == start)
    G.GAME.cry_fastened = nil
    D.close(); T.idle()
    O.sort(a, 'rarity', all)
    a.cards[2]:remove(); T.frames(10)
    SMODS.add_card { key = 'j_egg', area = a, no_edition = true, skip_materialize = true }
    T.frames(20)
    O.undo(a)
    T.check('undo copes with sold and new cards', #a.cards == 4 and a.cards[4].config.center.key == 'j_egg', T.keys(a))

    -- A merged stack is one card and is sold as one.
    setup { 'j_golden', 'j_joker', 'j_joker', 'j_joker' }
    T.frames(120)
    if #a.cards == 2 then
        D.page = 1; open(T)
        for _, s in ipairs(D.grid.slots) do if s.card.config.center.key == 'j_joker' then T.click(s); break end end
        press(T, 'jdrawer_sell'); press(T, 'jdrawer_sell'); finish(T)
        T.check('StackingJokers stack sells with the drawer open', D.is_open() and #a.cards == 1)
        D.close(); T.idle()
    else T.log('SKIP no stack formed') end

    -- Random rows: whatever the mix, every promise must hold.
    local list = { 'j_blueprint', 'j_brainstorm', 'j_ceremonial', 'j_cry_monkey_dagger', 'j_cry_oil_lamp', 'j_cry_canvas', 'j_cry_jawbreaker', 'j_cry_spectrogram' }
    for _, c in ipairs(G.P_CENTER_POOLS.Joker) do if #list < 24 and not c.mod and not c.key:find('stencil') then list[#list + 1] = c.key end end
    setup(list)
    T.log('random row', #a.cards)
    local fails, moved = {}, 0
    math.randomseed(7)
    for round = 1, 400 do
        local row = {}
        for i, c in ipairs(a.cards) do row[i] = c end
        for i = #row, 2, -1 do local j = math.random(i); row[i], row[j] = row[j], row[i] end
        for i = #row, math.random(3, #row) + 1, -1 do row[i] = nil end
        local held = {}
        for i, c in ipairs(row) do if math.random() < 0.12 then held[c] = i end end
        local mode = O.MODES[round % 4 + 1].key
        local new = O.plan(row, mode, function(c) return not held[c] end)
        local pos = {}
        for i, c in pairs(new or {}) do pos[c] = i end
        local good = new and #new == #row
        for i, c in ipairs(row) do
            if not pos[c] or (held[c] and pos[c] ~= i) then good = false; break end
            if pos[c] ~= i then moved = moved + 1 end
            local p = O.position(c)
            if (p == 'right' or p == 'both') and new[pos[c] + 1] ~= row[i + 1] then good = false end
            if (p == 'left' or p == 'both') and new[pos[c] - 1] ~= row[i - 1] then good = false end
            if p == 'hold' and pos[c] ~= i then good = false end
            if p == 'first' and new[1] ~= row[1] then good = false end
            if p == 'last' and new[#new] ~= row[#row] then good = false end
        end
        if not good then fails[#fails + 1] = round .. mode end
    end
    T.check('400 random rows keep pins, hidden cards and neighbours', #fails == 0 and moved > 500, #fails .. ' ' .. tostring(fails[1]) .. ' moved ' .. moved)
end)

-- Each group starts its own run and shares nothing, so groups can run in parallel.
suites.groups = {
    view = { 'environment', 'start run', 'fill', 'viewing changes nothing' },
    act = { 'start run', 'fill', 'moving', 'dragging', 'hide and protect', 'selling' },
    controls = { 'start run', 'fill', 'card controls' },
    organize = { 'start run', 'organize' },
    play = { 'start run', 'scoring order', 'shop and booster' },
    use = { 'start run', 'using', 'save and reload' },
}

return suites
