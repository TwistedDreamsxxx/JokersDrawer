-- The drawer overlay. Cards are shown by drawing the live Card object a second
-- time through a graphics transform, so artwork, edition shaders, stickers and
-- modded draw steps are the game's own and nothing is copied.
local D = JokersDrawer
local I = D.inventory
local O = D.organize

local GRID_W, GRID_H = 15.6, 6.1
D.SIZES = {
    { name = 'Small',  cols = 14, rows = 4 },
    { name = 'Medium', cols = 10, rows = 3 },
    { name = 'Large',  cols = 7,  rows = 2 },
}
local LABEL_H = 0.24

local PURPLE = HEX('6B3F7A')

local function size() return D.SIZES[D.config.size] or D.SIZES[2] end
function D.page_size() return size().cols * size().rows end

local function units() return G.TILESCALE * G.TILESIZE end

-- The cards the grid shows, each with its real position in the area.
function D.cards()
    local out = {}
    for i, c in ipairs(I.area(D.tab).cards) do
        if D.show_hidden or not I.flag(c, 'hidden') then out[#out + 1] = { card = c, index = i } end
    end
    return out
end

local function hidden_count()
    local n = 0
    for _, c in ipairs(I.area(D.tab).cards) do if I.flag(c, 'hidden') then n = n + 1 end end
    return n
end

-- Where a card is among the shown cards, or nil.
local function shown_at(card)
    for n, e in ipairs(D.cards()) do if e.card == card then return n end end
end

----------------------------------------------------------------------
-- Slot: one position in the grid, showing one live card
----------------------------------------------------------------------
local Slot = Moveable:extend()
D.Slot = Slot

-- index: position in the real area. n: cell on this page.
function Slot:init(grid, card, index, n, k, below)
    local w, h = card.T.w * k, card.T.h * k
    Moveable.init(self, grid.T.x, grid.T.y, w, h)
    self.grid, self.parent = grid, grid
    self.card, self.index, self.n, self.k = card, index, n, k
    self.hidden, self.protected = I.flag(card, 'hidden'), I.flag(card, 'protected')
    self.below = below * k
    self.zoom = true
    self.config.force_focus = true -- lets gamepads navigate to the slot
    self.states.collide.can = true
    self.states.drag.can = not I.order_locked() and not I.is_pinned(card)
    self.states.release_on.can = false
    local font = G.LANG.font
    self.label = love.graphics.newText(font.FONT, index .. (self.protected and ' P' or '') .. (self.hidden and ' H' or ''))
end

function Slot:draw_card()
    local card, u = self.card, units()
    if card.REMOVED or not card.children then return end
    local lp = card.layered_parallax or { x = 0, y = 0 }
    local cx = card.VT.x + card.VT.w / 2 + lp.x
    local cy = card.VT.y + card.VT.h / 2 + lp.y
    local k = self.k * self.VT.scale / (card.VT.scale > 0.01 and card.VT.scale or 1)

    -- State that depends on where the card is on screen is lent the slot's
    -- values for the duration of the draw, then put back.
    local hover, focus = card.states.hover.is, card.states.focus.is
    local highlighted, ambient, tilt = card.highlighted, card.ambient_tilt, card.tilt_var
    local shadow_x = card.shadow_parrallax.x
    local drawn = #G.DRAW_HASH

    local t = self.tilt
    if not t then t = { mx = 0, my = 0, dx = 0, dy = 0, amt = 0 }; self.tilt = t end
    if self.states.hover.is and not self.states.drag.is then
        t.mx, t.my = G.CONTROLLER.cursor_position.x, G.CONTROLLER.cursor_position.y
        t.amt = math.abs(self.hover_offset.y + self.hover_offset.x - 1) * 0.3
    else
        local a = ambient or 0.2
        local angle = G.TIMERS.REAL * (1.56 + (card.ID / 1.14212) % 1) + card.ID / 1.35122
        t.mx = ((0.5 + 0.5 * a * math.cos(angle)) * self.VT.w + self.VT.x + G.ROOM.T.x) * u
        t.my = ((0.5 + 0.5 * a * math.sin(angle)) * self.VT.h + self.VT.y + G.ROOM.T.y) * u
        t.amt = a * (0.5 + math.cos(angle)) * 0.3
    end
    card.states.hover.is, card.states.focus.is = false, false
    card.highlighted, card.ambient_tilt, card.tilt_var = false, nil, t
    card.shadow_parrallax.x = self.shadow_parrallax.x

    love.graphics.push()
    love.graphics.translate((self.VT.x + self.VT.w / 2) * u, (self.VT.y + self.VT.h / 2) * u)
    love.graphics.rotate(self.VT.r - card.VT.r)
    love.graphics.scale(k)
    love.graphics.translate(-cx * u, -cy * u)
    card:draw()
    love.graphics.pop()

    card.states.hover.is, card.states.focus.is = hover, focus
    card.highlighted, card.ambient_tilt, card.tilt_var = highlighted, ambient, tilt
    card.shadow_parrallax.x = shadow_x
    -- The card is not really here: keep it out of cursor collision.
    for i = #G.DRAW_HASH, drawn + 1, -1 do G.DRAW_HASH[i] = nil end
end

function Slot:draw()
    if self.REMOVED or not self.states.visible then return end
    local u = units()
    if D.selected == self.card then
        love.graphics.push()
        love.graphics.scale(u)
        love.graphics.setColor(G.C.GOLD)
        love.graphics.rectangle('fill', self.VT.x - 0.07, self.VT.y - 0.07, self.VT.w + 0.14, self.VT.h + 0.14, 0.08)
        love.graphics.pop()
    end

    self:draw_card()

    if self.hidden and not self.card.REMOVED then
        love.graphics.push()
        love.graphics.scale(u)
        love.graphics.setColor(0, 0, 0, 0.5)
        love.graphics.rectangle('fill', self.VT.x, self.VT.y, self.VT.w, self.VT.h, 0.08)
        love.graphics.pop()
    end

    if not self.states.drag.is then
        local font = G.LANG.font
        local s = 0.26 * font.FONTSCALE / G.TILESIZE
        local w = self.label:getWidth() * s * font.squish
        love.graphics.push()
        love.graphics.scale(u)
        love.graphics.setColor(D.selected == self.card and G.C.GOLD or self.protected and G.C.GREEN or G.C.UI.TEXT_LIGHT)
        love.graphics.draw(self.label, self.VT.x + self.VT.w / 2 - w / 2,
            self.label_y + font.TEXT_OFFSET.y * s, 0, s * font.squish, s)
        love.graphics.pop()
    end

    add_to_drawhash(self)
    self:draw_boundingrect()
end

-- Tooltips are for reading only: the cursor goes straight through them, so they
-- can never take a click, a hover or a drag from the cards and buttons below.
local function pass_through(node, seen)
    if type(node) ~= 'table' or seen[node] or not node.states then return end
    seen[node] = true
    node.states.collide.can, node.states.hover.can = false, false
    node.states.click.can, node.states.drag.can = false, false
    pass_through(node.UIRoot, seen)
    if node.config then pass_through(node.config.object, seen) end
    for _, c in pairs(node.children or {}) do pass_through(c, seen) end
end

function Slot:move(dt)
    Moveable.move(self, dt)
    -- Every frame, because the game adds parts of a tooltip after creating it.
    if self.children.h_popup then pass_through(self.children.h_popup, {}) end
end

-- The tooltip opens towards the middle of the screen, the controls away from it.
function Slot:on_right()
    return self.T.x + self.T.w / 2 > G.ROOM.T.w / 2
end

function Slot:hover()
    self:juice_up(0.05, 0.03)
    play_sound('paper1', math.random() * 0.2 + 0.9, 0.35)
    local card = self.card
    if card.facing ~= 'front' or card.no_ui or card.REMOVED or self.states.drag.is
        or (card.ability and card.ability.jest_got_no_ui) then return end
    -- Same calls Card:hover makes, but anchored to the slot.
    card.ability_UIBox_table = card:generate_UIBox_ability_table()
    self.config.h_popup = G.UIDEF.card_h_popup(card)
    local right = self:on_right()
    -- The game picks the side for extra info boxes from the card's real position.
    -- Send them away from the slot instead, so the card stays visible.
    local body = self.config.h_popup and self.config.h_popup.nodes[1]
    local info = body and body.config.ref_table
    if info and info[1] then info[1].config.card_pos = right and 1000 or -1000 end
    self.config.h_popup_config = {
        major = self, parent = self, type = right and 'cl' or 'cr',
        xy_bond = 'Strong', r_bond = 'Weak', wh_bond = 'Weak',
        offset = { x = right and -0.1 or 0.1, y = 0 },
    }
    Node.hover(self)
    if self.children.h_popup then pass_through(self.children.h_popup, {}) end
    -- The layer draws in order of creation; keep the controls on top.
    local panel = self.grid.panel
    if panel and not panel.REMOVED then
        for i, v in ipairs(G.I.POPUP) do if v == panel then table.remove(G.I.POPUP, i); break end end
        table.insert(G.I.POPUP, panel)
    end
end

function Slot:click()
    D.select(self.card)
end

-- Called by the game's controller on release, before it decides on a click.
function Slot:stop_drag()
    Moveable.stop_drag(self)
    local c = G.CONTROLLER
    if self.REMOVED or D.busy or not D.is_open() or D.grid ~= self.grid then return end
    if Vector_Dist(c.cursor_down.T, c.cursor_up.T) < G.MIN_CLICK_DIST then return end -- a click
    local target = self.grid:drop_index(self)
    if not target or target == self.index then return end
    D.selected, D.confirm, D.message, D.moving = self.card, false, nil, false
    D.move(self.card, target)
    -- Rebuilding the page removed this slot, which clears dragging.target, and the
    -- controller still writes to it after this call. It lets go of it itself.
    c.dragging.target = self
end

function Slot:remove()
    if self.REMOVED then return end
    Moveable.remove(self)
    self.children = {}
end

----------------------------------------------------------------------
-- Grid: lays out the slots for the current page
----------------------------------------------------------------------
local Grid = Moveable:extend()
D.Grid = Grid

function Grid:init()
    Moveable.init(self, 0, 0, GRID_W, GRID_H)
    self.states.hover.can, self.states.click.can, self.states.drag.can = false, false, false
    self.slots = {}
    self:populate(D.cards())
end

-- JokerDisplay hangs its readout below the card. Height to leave for it, in the
-- card's own scale, so the whole page keeps one card size.
local function readout_height(cards, first, last)
    local h = 0
    for i = first, math.min(last, #cards) do
        local card = cards[i].card
        for _, name in ipairs { 'joker_display', 'joker_display_small', 'joker_display_debuff' } do
            local box = card.children and card.children[name]
            if box and box.states.visible then h = math.max(h, box.T.h) end
        end
    end
    return math.min(h, G.CARD_H * 0.5)
end

function Grid:populate(cards)
    for _, s in ipairs(self.slots) do s:remove() end
    self.slots = {}
    local sz = size()
    local cw, ch = GRID_W / sz.cols, GRID_H / sz.rows
    local first = (D.page - 1) * D.page_size()
    local below = readout_height(cards, first + 1, first + D.page_size())
    local room_w, room_h = cw - 0.16, ch - LABEL_H - 0.1
    for n = 1, D.page_size() do
        local entry = cards[first + n]
        if not entry then break end
        local card = entry.card
        local k = math.min(room_w / card.T.w, room_h / (card.T.h + below))
        -- Keep odd-sized cards (Wee, Jumbo...) in proportion to normal ones.
        k = math.min(k, room_w / G.CARD_W, room_h / (G.CARD_H + below))
        self.slots[n] = Slot(self, card, entry.index, n, k, below)
    end
    self:layout(true)
end

-- The selected card's controls, attached to its slot.
-- It lives on the tooltips' layer, above everything in the drawer.
function Grid:set_panel(definition)
    self.panel = nil
    for _, s in ipairs(self.slots) do
        if s.children.panel then s.children.panel:remove(); s.children.panel = nil end
        if definition and s.card == D.selected then
            local right = s:on_right()
            local panel = UIBox { definition = definition, config = {
                align = right and 'cr' or 'cl', offset = { x = right and 0.1 or -0.1, y = 0 },
                major = s, parent = s, bond = 'Strong', instance_type = 'POPUP' } }
            -- Keep tall panels on screen beside the top and bottom rows.
            local mid, h = s.T.y + s.T.h / 2, panel.T.h / 2
            panel.alignment.offset.y = math.max(0.2 + h, math.min(G.ROOM.T.h - 0.2 - h, mid)) - mid
            -- Gaps between buttons must not click the card underneath.
            local root = panel.UIRoot.states
            root.collide.can, root.hover.can, root.click.can = true, true, false
            s.children.panel, self.panel = panel, panel
        end
    end
end

-- Centre of the nth cell of the page, relative to the grid.
function Grid:cell(n)
    local sz = size()
    local cw, ch = GRID_W / sz.cols, GRID_H / sz.rows
    return ((n - 1) % sz.cols + 0.5) * cw, (math.floor((n - 1) / sz.cols) + 0.5) * ch, cw, ch
end

-- Position in the area a dragged slot would land on. Dropping beside the grid
-- sends the card to the neighbouring page; pinned cards limit how far it can go.
function Grid:drop_index(slot)
    local sz, cards = size(), D.cards()
    local first = (D.page - 1) * D.page_size()
    local x = slot.T.x + slot.T.w / 2 - self.T.x
    local y = slot.T.y + slot.T.h / 2 - self.T.y
    local n
    if x < -0.2 then n = first
    elseif x > GRID_W + 0.2 then n = first + D.page_size() + 1
    else
        local col = math.max(0, math.min(sz.cols - 1, math.floor(x / GRID_W * sz.cols)))
        local row = math.max(0, math.min(sz.rows - 1, math.floor(y / GRID_H * sz.rows)))
        n = first + math.min(row * sz.cols + col + 1, #self.slots)
    end
    local a, entry = I.area(D.tab), cards[math.max(1, math.min(#cards, n))]
    local low, high = I.furthest(a, slot.card, -1), I.furthest(a, slot.card, 1)
    if not entry or not low or I.order_locked() then return nil end
    return math.max(low, math.min(high, entry.index))
end

function Grid:layout(snap)
    -- While dragging, the other cards make room at the drop position.
    local from, to
    local dragged = G.CONTROLLER.dragging.target
    if dragged and dragged.grid == self and not dragged.REMOVED then
        local target = self:drop_index(dragged)
        from = dragged.n
        if target then
            to = from
            for _, s in ipairs(self.slots) do
                if s.index > dragged.index and s.index <= target then to = math.max(to, s.n) end
                if s.index < dragged.index and s.index >= target then to = math.min(to, s.n) end
            end
        end
    end
    for n, s in ipairs(self.slots) do
        if not s.states.drag.is then
            local cell = n
            if to and n > from and n <= to then cell = n - 1
            elseif to and n < from and n >= to then cell = n + 1 end
            local x, y, _, ch = self:cell(cell)
            s.T.x = self.T.x + x - s.T.w / 2
            s.T.y = self.T.y + y + (LABEL_H - s.T.h - s.below) / 2
            s.label_y = self.VT.y + y - ch / 2 + 0.02
            if snap then s:hard_set_VT() end
        end
    end
end

function Grid:move(dt)
    Moveable.move(self, dt)
    self:layout()
    if self.panel and not self.panel.REMOVED then
        self.panel.states.visible = not (G.CONTROLLER.dragging.target and G.CONTROLLER.dragging.target.states.drag.is
            and G.CONTROLLER.dragging.target.grid == self)
    end
end

function Grid:draw()
    if not self.states.visible then return end
    add_to_drawhash(self)
    for _, s in ipairs(self.slots) do
        if G.CONTROLLER.dragging.target ~= s then s:draw() end
    end
end

function Grid:remove()
    for _, s in ipairs(self.slots) do s:remove() end
    self.slots = {}
    Moveable.remove(self)
end

----------------------------------------------------------------------
-- UI definitions
----------------------------------------------------------------------
local function text(t, scale, colour)
    return { n = G.UIT.T, config = { text = tostring(t), scale = scale or 0.35, colour = colour or G.C.UI.TEXT_LIGHT, shadow = true } }
end

local function button(label, callback, ref, enabled, colour, w)
    return { n = G.UIT.C, config = {
        align = 'cm', padding = 0.08, r = 0.1, minw = w or 1.5, minh = 0.5, shadow = true,
        colour = enabled and (colour or G.C.BLUE) or G.C.UI.BACKGROUND_INACTIVE,
        button = enabled and callback or nil, hover = enabled, ref_table = { value = ref },
    }, nodes = { text(label, 0.32) } }
end

local function gap(w) return { n = G.UIT.B, config = { w = w, h = 0.1 } } end
local function row(nodes) return { n = G.UIT.R, config = { align = 'cm', padding = 0.04 }, nodes = nodes } end

local function pages()
    return math.max(1, math.ceil(#D.cards() / D.page_size()))
end

local function tab_button(label, tab, area)
    local limit = area.config.card_limit
    local ok, lim = pcall(number_format, limit)
    return button(label .. ' ' .. #area.cards .. '/' .. (ok and lim or tostring(limit)), 'jdrawer_tab', tab, true,
        D.tab == tab and PURPLE or G.C.BLUE, 3.3)
end

local function header()
    local tabs
    if I.shared_area() then
        tabs = { tab_button('Jokers & Consumables', 'jokers', G.jokers) }
    else
        tabs = { tab_button('Jokers', 'jokers', G.jokers), gap(0.1), tab_button('Consumables', 'consumables', G.consumeables) }
    end
    local n = pages()
    local nodes = {}
    for _, t in ipairs(tabs) do nodes[#nodes + 1] = t end
    nodes[#nodes + 1] = gap(0.5)
    nodes[#nodes + 1] = button('<', 'jdrawer_page', -1, D.page > 1, G.C.RED, 0.8)
    nodes[#nodes + 1] = { n = G.UIT.C, config = { align = 'cm', minw = 2.2 }, nodes = { text('Page ' .. D.page .. '/' .. n, 0.36) } }
    nodes[#nodes + 1] = button('>', 'jdrawer_page', 1, D.page < n, G.C.RED, 0.8)
    nodes[#nodes + 1] = gap(0.5)
    nodes[#nodes + 1] = button('Size: ' .. size().name, 'jdrawer_size', nil, true, G.C.ORANGE, 2.3)
    return { n = G.UIT.ROOT, config = { align = 'cm', colour = G.C.CLEAR, minw = GRID_W }, nodes = {
        { n = G.UIT.R, config = { align = 'cm' }, nodes = nodes } } }
end

-- Controls beside the selected card, or nil.
local function panel()
    local a, c = I.area(D.tab), D.selected
    local i = I.index_of(a, c)
    if not i or D.busy then return nil end
    local rows = {}
    if D.moving then
        local cards, n = D.cards(), shown_at(c)
        local left, right = cards[n - 1] and cards[n - 1].index, cards[n + 1] and cards[n + 1].index
        local function step(label, to) return button(label, 'jdrawer_move', to, I.can_move(a, c, to), nil, 1.05) end
        rows[1] = row { text('Move to', 0.3) }
        rows[2] = row { { n = G.UIT.C, config = { align = 'cm', minw = 2.1, minh = 0.45, r = 0.1, colour = G.C.BLACK }, nodes = {
            text((D.typed == '' and '_' or D.typed) .. ' / ' .. #a.cards, 0.34, G.C.GOLD) } } }
        rows[3] = row { step('First', I.furthest(a, c, -1)), step('Last', I.furthest(a, c, 1)) }
        rows[4] = row { step('Left', left), step('Right', right) }
        rows[5] = row { button('Go', 'jdrawer_go', nil, D.typed ~= '', G.C.GREEN, 1.05),
            button('Back', 'jdrawer_moving', nil, true, G.C.ORANGE, 1.05) }
    else
        local function add(...) rows[#rows + 1] = row { button(...) } end
        local protected = I.flag(c, 'protected')
        if I.is_consumable(c) then add('Use', 'jdrawer_use', nil, I.can_use(c), G.C.RED, 2.1) end
        add(protected and 'Protected' or (D.confirm and 'Confirm $' or 'Sell $') .. I.price(c), 'jdrawer_sell', nil,
            I.can_sell(c), D.confirm and G.C.RED or G.C.GREEN, 2.1)
        add('Move...', 'jdrawer_moving', nil, #a.cards > 1 and not I.order_locked() and not I.is_pinned(c), G.C.BLUE, 2.1)
        add(protected and 'Unprotect' or 'Protect', 'jdrawer_flag', 'protected', true, PURPLE, 2.1)
        add(I.flag(c, 'hidden') and 'Unhide' or 'Hide', 'jdrawer_flag', 'hidden', true, G.C.ORANGE, 2.1)
    end
    return { n = G.UIT.ROOT, config = { align = 'cm', padding = 0.06, r = 0.1, colour = G.C.UI.BACKGROUND_DARK,
        emboss = 0.05, outline = 1, outline_colour = G.C.GOLD }, nodes = rows }
end

local function footer()
    local a, c = I.area(D.tab), D.selected
    local i, hidden = I.index_of(a, c), hidden_count()
    local line = D.message
    if D.busy then line = D.busy.text
    elseif line then -- keep it
    elseif D.moving then line = 'Type a position and press Enter, or use the buttons.'
    elseif i then line = '#' .. i .. '  ' .. I.name(c)
    elseif #a.cards == 0 then line = 'Nothing here yet.'
    elseif #D.cards() == 0 then line = 'Every card here is hidden.'
    else line = 'Hover for details. Click for options, drag to move.' end
    if I.order_locked() then line = line .. '  (order is locked)' end

    local free = not D.busy
    local sortable = free and #a.cards > 1 and not I.order_locked()
    local nodes = { text('Organize:', 0.34), gap(0.15) }
    for _, m in ipairs(O.MODES) do
        nodes[#nodes + 1] = button(m.name, 'jdrawer_sort', m.key, sortable and (not m.jokers_only or a == G.jokers), G.C.BLUE, 1.7)
        nodes[#nodes + 1] = gap(0.08)
    end
    nodes[#nodes + 1] = button('Undo Sort', 'jdrawer_undo', nil, free and O.can_undo(a), G.C.ORANGE, 2)
    nodes[#nodes + 1] = gap(0.4)
    nodes[#nodes + 1] = button((D.show_hidden and 'Hide Hidden (' or 'Show Hidden (') .. hidden .. ')', 'jdrawer_show_hidden', nil,
        free and (hidden > 0 or D.show_hidden), PURPLE, 2.9)
    return { n = G.UIT.ROOT, config = { align = 'cm', colour = G.C.CLEAR, minw = GRID_W, minh = 1.05 }, nodes = {
        { n = G.UIT.R, config = { align = 'cm', minh = 0.42, maxw = GRID_W }, nodes = { text(line, 0.34) } },
        { n = G.UIT.R, config = { align = 'cm', minh = 0.6 }, nodes = nodes },
    } }
end

----------------------------------------------------------------------
-- Overlay lifecycle
----------------------------------------------------------------------
function D.is_open()
    return D.overlay ~= nil and G.OVERLAY_MENU == D.overlay
end

local function rebuild(id, def)
    local holder = G.OVERLAY_MENU:get_UIE_by_ID(id)
    if not holder then return end
    holder.config.object:remove()
    holder.config.object = UIBox { definition = def, config = { align = 'cm', offset = { x = 0, y = 0 }, parent = holder } }
    holder.UIBox:recalculate()
end

local function deselect() D.selected, D.confirm, D.moving = nil, false, false end

-- cards_changed: the page's contents differ, not just the selection.
function D.refresh(cards_changed)
    if not D.is_open() then return end
    D.page = math.max(1, math.min(D.page, pages()))
    if not shown_at(D.selected) then deselect() end
    if cards_changed then
        D.grid:populate(D.cards())
        rebuild('jdrawer_header', header())
    end
    D.grid:set_panel(panel())
    rebuild('jdrawer_footer', footer())
end

function D.open()
    if D.is_open() or G.OVERLAY_MENU or G.SETTINGS.paused or not I.ready() then return false end
    if I.shared_area() then D.tab = 'jokers' end
    deselect()
    D.message, D.busy = nil, nil
    D.page = math.max(1, math.min(D.page or 1, pages()))
    -- Pause first: objects made while paused are the ones that keep moving.
    G.SETTINGS.paused = true
    D.grid = Grid()
    G.FUNCS.overlay_menu { definition = create_UIBox_generic_options { back_func = 'jdrawer_close', padding = 0.05, contents = {
        { n = G.UIT.R, config = { align = 'cm', padding = 0.05 }, nodes = {
            { n = G.UIT.O, config = { id = 'jdrawer_header', object = UIBox { definition = header(), config = { align = 'cm' } } } } } },
        { n = G.UIT.R, config = { align = 'cm', padding = 0.1, r = 0.1, colour = G.C.BLACK, emboss = 0.05 }, nodes = {
            { n = G.UIT.O, config = { id = 'jdrawer_grid', object = D.grid } } } },
        { n = G.UIT.R, config = { align = 'cm', padding = 0.02 }, nodes = {
            { n = G.UIT.O, config = { id = 'jdrawer_footer', object = UIBox { definition = footer(), config = { align = 'cm' } } } } } },
    } } }
    D.overlay = G.OVERLAY_MENU
    return true
end

function D.close()
    if not D.is_open() then return end
    deselect()
    D.overlay, D.grid, D.message, D.busy = nil, nil, nil, nil
    G.FUNCS.exit_overlay_menu()
end

function D.toggle()
    if D.is_open() then D.close() else D.open() end
end

function D.select(card)
    if not D.is_open() or D.busy then return end
    local on = D.selected ~= card
    deselect()
    D.selected, D.message = on and card or nil, nil
    play_sound(on and 'cardSlide1' or 'cardSlide2')
    D.refresh()
end

-- Moves the card and follows it to the page it lands on.
function D.move(card, target)
    local at = I.move(I.area(D.tab), card, target)
    if at then
        D.page = math.ceil((shown_at(card) or 1) / D.page_size())
        play_sound('cardSlide1')
    end
    D.refresh(true)
    return at
end

----------------------------------------------------------------------
-- Selling and using without closing. Both run on the game's event queue, which
-- stands still while paused, so the game is unpaused behind the open drawer until
-- the queue has dealt with the card, then paused again.
----------------------------------------------------------------------
local QUIET, QUIET_KEPT, LIMIT = 0.3, 2, 20 -- seconds

local function run_native(card, label, action, must_go)
    D.busy = { card = card, text = label, must_go = must_go, state = G.STATE, quiet = 0, total = 0 }
    deselect()
    D.message = nil
    D.refresh(true)
    G.SETTINGS.paused = false
    action(card)
end

function D.update(dt)
    local b = D.busy
    if not b then return end
    if not D.is_open() then D.busy = nil; return end -- closed, or another menu took over
    b.total = b.total + dt
    b.quiet = I.ready() and b.quiet + dt or 0
    -- A sold card normally disappears; allow longer in case a mod keeps it.
    if b.quiet >= ((b.must_go and not b.card.REMOVED) and QUIET_KEPT or QUIET) then
        if G.STATE ~= b.state then D.close(); return end -- the card opened something to deal with
        D.busy = nil
        G.SETTINGS.paused = true -- before rebuilding: only things made while paused keep moving
        D.refresh(true)
    elseif b.total > LIMIT then
        D.close() -- the game is waiting for something; do not stand in the way
    end
end

----------------------------------------------------------------------
-- Button callbacks
----------------------------------------------------------------------
local function usable() return D.is_open() and not D.busy end

G.FUNCS.jdrawer_open = function() D.open() end
G.FUNCS.jdrawer_close = function() D.close() end

G.FUNCS.jdrawer_tab = function(e)
    if not usable() or D.tab == e.config.ref_table.value then return end
    D.tab, D.page = e.config.ref_table.value, 1
    deselect()
    D.message = nil
    D.refresh(true)
end

G.FUNCS.jdrawer_page = function(e)
    if not usable() then return end
    D.page = D.page + e.config.ref_table.value
    D.confirm, D.message = false, nil
    D.refresh(true)
end

G.FUNCS.jdrawer_size = function()
    if not usable() then return end
    local first = (D.page - 1) * D.page_size() + 1
    D.config.size = D.config.size % #D.SIZES + 1
    D.page = math.ceil(first / D.page_size()) -- keep the same cards in view
    SMODS.save_mod_config(D.mod)
    D.refresh(true)
end

G.FUNCS.jdrawer_move = function(e)
    if not usable() or not D.selected then return end
    D.confirm, D.message = false, nil
    D.move(D.selected, e.config.ref_table.value)
end

G.FUNCS.jdrawer_moving = function()
    if not usable() or not D.selected then return end
    D.moving, D.typed, D.confirm, D.message = not D.moving, '', false, nil
    D.refresh()
end

G.FUNCS.jdrawer_go = function()
    local card, want = D.selected, tonumber(D.typed or '')
    if not usable() or not card or not want then return end
    local a = I.area(D.tab)
    local target = math.max(I.furthest(a, card, -1), math.min(I.furthest(a, card, 1), want))
    D.typed = ''
    D.move(card, target)
    D.message = (target ~= want and 'Position ' .. want .. ' is out of reach. ' or '')
        .. I.name(card) .. ' is at ' .. I.index_of(a, card) .. '.'
    D.refresh()
end

-- Typing a position. Returns true when the key was meant for the drawer.
function D.key(key)
    if not usable() or not D.moving then return false end
    local digit = key:match('^k?p?(%d)$')
    if digit then D.typed = (D.typed .. digit):sub(1, 5)
    elseif key == 'backspace' then D.typed = D.typed:sub(1, -2)
    elseif key == 'return' or key == 'kpenter' then G.FUNCS.jdrawer_go(); return true
    elseif key == 'escape' then D.moving = false
    else return false end
    D.message = nil
    D.refresh()
    return true
end

G.FUNCS.jdrawer_sell = function()
    if not usable() then return end
    local card = D.selected
    if not I.can_sell(card) then return end
    if not D.confirm then
        D.confirm = true
        D.refresh()
        return
    end
    run_native(card, 'Selling ' .. I.name(card) .. '...', I.sell, true)
end

G.FUNCS.jdrawer_use = function()
    if not usable() then return end
    local card = D.selected
    if not I.can_use(card) then return end
    run_native(card, 'Using ' .. I.name(card) .. '...', I.use)
end

G.FUNCS.jdrawer_flag = function(e)
    local card, name = D.selected, e.config.ref_table.value
    if not usable() or not card then return end
    local on = not I.flag(card, name)
    I.set_flag(card, name, on)
    D.confirm = false
    D.message = on and name == 'hidden' and I.name(card) .. ' is hidden but still works. Use Show Hidden to see it.' or nil
    play_sound('cardSlide1')
    D.refresh(true)
end

G.FUNCS.jdrawer_show_hidden = function()
    if not usable() then return end
    D.show_hidden, D.message = not D.show_hidden, nil
    D.refresh(true)
end

local SORTED = {
    scoring = 'Sorted by effect type: a starting point, not always the best score.',
    similar = 'Duplicates and similar cards are together.',
    utility = 'Utility Jokers first: money, card creation, hands, retriggers, other.',
    rarity = 'Sorted by rarity, rarest first.',
}
G.FUNCS.jdrawer_sort = function(e)
    if not usable() then return end
    local mode = e.config.ref_table.value
    -- Hidden cards keep their exact place unless they are being shown.
    local result, positional = O.sort(I.area(D.tab), mode, function(c) return D.show_hidden or not I.flag(c, 'hidden') end)
    D.confirm, D.moving, D.message = false, false, nil
    if result == 'same' then D.message = 'Already in this order.'
    elseif result == 'sorted' then
        D.message = SORTED[mode] .. (positional > 0 and ' Positional Jokers kept their neighbours.' or '')
        play_sound('cardSlide1')
    end
    D.refresh(true)
end

G.FUNCS.jdrawer_undo = function()
    if not usable() then return end
    D.confirm, D.moving = false, false
    if O.undo(I.area(D.tab)) then
        D.message = 'Previous order restored.'
        play_sound('cardSlide2')
    end
    D.refresh(true)
end

----------------------------------------------------------------------
-- In-run button
----------------------------------------------------------------------
G.FUNCS.jdrawer_button_state = function(e)
    local on = I.ready() and not G.OVERLAY_MENU
    e.config.button = on and 'jdrawer_open' or nil
    e.config.colour = on and PURPLE or G.C.UI.BACKGROUND_INACTIVE
end

function D.make_button()
    if D.hud and not D.hud.REMOVED then D.hud:remove() end
    D.hud = UIBox {
        definition = { n = G.UIT.ROOT, config = { align = 'cm', colour = G.C.CLEAR }, nodes = {
            { n = G.UIT.C, config = { id = 'jdrawer_button', align = 'cm', padding = 0.05, r = 0.1, minw = 1.7, minh = 0.36,
                hover = true, shadow = true, colour = PURPLE, button = 'jdrawer_open', func = 'jdrawer_button_state' },
                nodes = { text('Drawer [' .. string.upper(D.config.key) .. ']', 0.28) } } } },
        -- Under the consumables: JokerDisplay writes under the Jokers. Low enough to
        -- clear the area's own UIBox, which is drawn later and would take the clicks.
        config = { align = 'bli', offset = { x = 0, y = 0.62 }, major = G.consumeables, bond = 'Weak' },
    }
end
