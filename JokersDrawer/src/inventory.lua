-- Inventory rules: which cards are listed, and what may be done to them.
-- No drawing and no UI state here. Everything operates on the live Card
-- objects in G.jokers / G.consumeables; cards are never cloned or re-parented.
local I = {}

-- Challenge/deck modifiers (Cryptid's "beta" area) can make both areas the same object.
function I.shared_area()
    return G.jokers ~= nil and G.jokers == G.consumeables
end

function I.area(tab)
    if tab == 'consumables' then return G.consumeables end
    return G.jokers
end

function I.index_of(area, card)
    if not (area and area.cards and card) then return nil end
    for i, c in ipairs(area.cards) do
        if c == card then return i end
    end
end

-- True when the game is idle enough to view and act on the inventory.
function I.ready()
    if not (G.STAGE == G.STAGES.RUN and G.GAME and G.jokers and G.jokers.cards and G.consumeables and G.consumeables.cards) then
        return false
    end
    local s = G.STATES
    local st = G.STATE
    if not (st == s.SELECTING_HAND or st == s.SHOP or st == s.BLIND_SELECT
        or st == s.SMODS_BOOSTER_OPENED or st == s.TAROT_PACK or st == s.PLANET_PACK
        or st == s.SPECTRAL_PACK or st == s.STANDARD_PACK or st == s.BUFFOON_PACK) then
        return false
    end
    if G.play and G.play.cards and #G.play.cards > 0 then return false end
    if G.CONTROLLER.locked or G.CONTROLLER.locks.selling_card or G.CONTROLLER.locks.use then return false end
    if (G.GAME.STOP_USE or 0) > 0 then return false end
    return not G.screenwipe
end

-- Same definition CardArea:align_cards sorts by. ability.aij_pinned is All in Jest's.
function I.is_pinned(card)
    return not not (((card.ability and card.ability.aij_pinned) or card.pinned) and not card.ignore_pinned)
end

-- Cryptid modifiers that take the order out of the player's hands.
function I.order_locked()
    local g = G.GAME
    return not not (g and (g.cry_fastened or (g.modifiers and g.modifiers.cry_conveyor)))
end

function I.can_move(area, card, target)
    local from = I.index_of(area, card)
    if not from or not target or target == from then return false end
    if target < 1 or target > #area.cards then return false end
    if I.order_locked() or card.REMOVED then return false end
    -- The area sorts pinned cards itself, so nothing may be moved onto or across one.
    for i = math.min(from, target), math.max(from, target) do
        if I.is_pinned(area.cards[i]) then return false end
    end
    return true
end

-- Furthest legal position in a direction (-1 or 1), stopping at pinned cards.
function I.furthest(area, card, dir)
    local i = I.index_of(area, card)
    if not i then return nil end
    while area.cards[i + dir] and not I.is_pinned(area.cards[i + dir]) do i = i + dir end
    return i
end

-- Reorders the real area. align_cards recomputes every T.x from the new index
-- before sorting by T.x, so the new order survives the game's own per-frame sort.
-- Returns the position the card really ended up in, or nil if nothing was done.
function I.move(area, card, target)
    if not I.can_move(area, card, target) then return nil end
    table.remove(area.cards, I.index_of(area, card))
    table.insert(area.cards, target, card)
    area:set_ranks()
    area:align_cards()
    return I.index_of(area, card)
end

-- Hide and Protect are kept beside the card's ability, not in it: copies of a
-- card do not inherit them, and a card that changes into another keeps them.
function I.flag(card, name)
    return not not (card and card.jdrawer and card.jdrawer[name])
end

function I.set_flag(card, name, on)
    card.jdrawer = card.jdrawer or {}
    card.jdrawer[name] = on and true or nil
    if not next(card.jdrawer) then card.jdrawer = nil end
end

local card_save, card_load = Card.save, Card.load
function Card:save(...)
    local t = card_save(self, ...)
    if t and self.jdrawer then t.jdrawer = { hidden = self.jdrawer.hidden, protected = self.jdrawer.protected } end
    return t
end
function Card:load(t, ...)
    local r = card_load(self, t, ...)
    self.jdrawer = t and t.jdrawer and { hidden = t.jdrawer.hidden, protected = t.jdrawer.protected } or nil
    return r
end

function I.can_sell(card)
    if not card or card.REMOVED or not card.area or I.flag(card, 'protected') then return false end
    return not not card:can_sell_card()
end

-- Goes through the native button callback, not card:sell_card(): the callback also
-- fires the selling_card context (Campfire etc.) and is what other mods hook.
function I.sell(card)
    if not I.can_sell(card) then return false end
    G.FUNCS.sell_card({ config = { ref_table = card, button = 'sell_card' } })
    return true
end

function I.is_consumable(card)
    return not not (card and card.ability and card.ability.consumeable)
end

function I.can_use(card)
    if not I.is_consumable(card) or card.REMOVED or not card.area then return false end
    return not not card:can_use_consumeable()
end

-- As with selling: the button callback is the entry point other mods hook.
function I.use(card)
    if not I.can_use(card) then return false end
    G.FUNCS.use_card({ config = { ref_table = card, button = 'use_card' } })
    return true
end

function I.name(card)
    if card.facing == 'back' then return 'Face-down card' end
    local center = card.config and card.config.center
    if center and center.key and center.set then
        local ok, res = pcall(localize, { type = 'name_text', set = center.set, key = center.key })
        if ok and type(res) == 'string' and res ~= '' and res ~= 'ERROR' then return res end
    end
    return tostring((card.ability and card.ability.name) or (center and center.name) or 'Unknown card')
end

-- sell_cost_label is what the native sell button shows ('?' for face-down cards).
-- With Talisman/Amulet the value may be a big number, hence number_format.
function I.price(card)
    local v = card.facing == 'back' and '?' or card.sell_cost_label or card.sell_cost
    if v == nil then return '?' end
    if type(v) == 'string' then return v end
    local ok, res = pcall(number_format, v)
    return tostring(ok and res or v)
end

return I
