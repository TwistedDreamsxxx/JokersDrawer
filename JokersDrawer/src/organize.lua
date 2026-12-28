-- On-demand sorting. It groups cards by what they do; it does not calculate the
-- best score. Nothing here runs unless the player presses a sort button.
local I = JokersDrawer.inventory
local O = { history = {} }

O.MODES = {
    { key = 'scoring', name = 'Scoring',    jokers_only = true },
    { key = 'similar', name = 'Similar' },
    { key = 'utility', name = 'Utility',    jokers_only = true },
    { key = 'rarity',  name = 'Rarity',     jokers_only = true },
}

local TIER = { chips = 1, mult = 2, xchips = 3, xmult = 4, exp = 5, copy = 6, other = 7, not_joker = 8 }
O.TIER = TIER

----------------------------------------------------------------------
-- Positional Jokers. What each one needs from its place in the row:
--   right / left / both  its neighbour(s) on that side
--   first / last         whichever Joker is leftmost / rightmost
--   hold                 its own position; it depends on more than a neighbour
----------------------------------------------------------------------
local POSITION = {
    j_blueprint = 'right', j_brainstorm = 'first', j_ceremonial = 'right',
    j_cry_oldblueprint = 'right', j_cry_demicolon = 'right', j_cry_oil_lamp = 'right',
    j_cry_candy_dagger = 'right', j_cry_pirate_dagger = 'right',
    j_cry_monkey_dagger = 'left', j_cry_unjust_dagger = 'left',
    j_cry_caeruleum = 'both', j_cry_cotton_candy = 'both', j_cry_jawbreaker = 'both',
    j_cry_altgoogol = 'first', j_cry_chad = 'first', j_cry_gemino = 'first',
    j_cry_spectrogram = 'last', j_cry_canvas = 'hold',
    j_aij_memory_card = 'hold', j_aij_run = 'hold',
    j_aij_infamous_machine = 'first', j_aij_circus_monkey = 'first', j_aij_pellesini = 'last',
}
local COPIES = { j_blueprint = true, j_brainstorm = true, j_cry_oldblueprint = true, j_aij_doodle = true, j_aij_crayon_rubbing = true }
local RETRIGGERS = { j_hanging_chad = true, j_dusk = true, j_hack = true, j_selzer = true, j_sock_and_buskin = true, j_mime = true }
local EFFECTS = { j_misprint = 'mult' } -- its description has no style tags

----------------------------------------------------------------------
-- Reading a card's effects from its description. The style tags ({X:mult},
-- {C:chips}...) are the same in every language and in modded cards.
----------------------------------------------------------------------
local function collect(t, out)
    for _, v in ipairs(t or {}) do
        if type(v) == 'string' then out[#out + 1] = v elseif type(v) == 'table' then collect(v, out) end
    end
    return out
end

local described = setmetatable({}, { __mode = 'k' })
local function describe(set, key)
    local d = G.localization.descriptions[set]
    local entry = d and d[key]
    if type(entry) ~= 'table' then return { effects = {}, tags = {}, plain = '' } end
    if described[entry] then return described[entry] end
    local effects, tags, plain = {}, {}, {}
    for _, line in ipairs(collect(entry.text, {})) do
        plain[#plain + 1] = line:gsub('{[^}]*}', '')
        -- Greyed-out text repeats current values or gives examples.
        local active = line:gsub('{C:inactive[^}]*}.*', '')
        for tag, body in active:gmatch('{([^}]*)}([^{]*)') do
            local x, c = tag:match('X:([%w_]+)'), tag:match('C:([%w_]+)')
            if c then tags[c] = true end
            if (x and (x:find('emult') or x:find('echips'))) or body:match('^%s*%^') then effects.exp = true
            elseif x == 'chips' or x == 'blue' then effects.xchips = true
            elseif x == 'mult' or x == 'red' then effects.xmult = true
            elseif c == 'chips' and body:match('^%s*%+') then effects.chips = true
            elseif c == 'mult' and body:match('^%s*%+') then effects.mult = true end
        end
    end
    local r = { effects = effects, tags = tags, plain = table.concat(plain, ' '):lower():gsub('%s+', ' ') }
    described[entry] = r
    return r
end

local CONFIG = {
    chips = 'chips', t_chips = 'chips', chip_mod = 'chips', mult = 'mult', t_mult = 'mult', s_mult = 'mult', mult_mod = 'mult',
    xchips = 'xchips', x_chips = 'xchips', xmult = 'xmult', x_mult = 'xmult', xmult_mod = 'xmult',
    emult = 'exp', e_mult = 'exp', echips = 'exp', e_chips = 'exp', eemult = 'exp', ee_mult = 'exp',
}
local function from_config(t, out, depth)
    for k, v in pairs(type(t) == 'table' and t or {}) do
        local e = type(k) == 'string' and CONFIG[k:lower()]
        if type(v) == 'number' then
            if e and v ~= 0 and not (v == 1 and (e == 'xmult' or e == 'xchips' or e == 'exp')) then out[e] = true end
        elseif type(v) == 'table' and depth < 2 then from_config(v, out, depth + 1) end
    end
end

local function is_joker(card) return card.ability and card.ability.set == 'Joker' end

-- Highest and lowest scoring tier of a card, its edition included. A card that
-- both adds and multiplies goes at the start of its multiplying tier: its bonus
-- comes before the pure multipliers, its multiplier after the pure bonuses.
function O.tiers(card)
    if not is_joker(card) then return TIER.not_joker, TIER.not_joker end
    local center = card.config.center
    if COPIES[center.key] then return TIER.copy, TIER.copy end
    local d = describe(center.set, center.key)
    if d.plain:find('copies ability') then return TIER.copy, TIER.copy end
    local found = {}
    for e in pairs(d.effects) do found[e] = true end
    if EFFECTS[center.key] then found[EFFECTS[center.key]] = true end
    if not next(found) then from_config(center.config, found, 0) end
    if card.edition and card.edition.key then
        for e in pairs(describe('Edition', card.edition.key).effects) do found[e] = true end
    end
    local high, low
    for e in pairs(found) do
        local t = TIER[e]
        high, low = math.max(high or t, t), math.min(low or t, t)
    end
    return high or TIER.other, low or TIER.other
end

-- 1 money, 2 creates cards, 3 hands/discards, 4 retriggers, 5 other, 6 scoring
function O.utility(card)
    if not is_joker(card) then return 7 end
    if O.tiers(card) < TIER.other then return 6 end
    local c = card.config.center
    local d = describe(c.set, c.key)
    local t = d.tags
    if RETRIGGERS[c.key] or d.plain:find('retrigger') then return 4 end
    if t.money then return 1 end
    if t.tarot or t.planet or t.spectral or t.cry_code then return 2 end
    if t.blue or t.red then return 3 end
    return 5
end

function O.position(card)
    if not is_joker(card) then return nil end
    local c = card.config.center
    if POSITION[c.key] then return POSITION[c.key] end
    -- Unlisted modded Jokers: go by the wording. Only works on English text.
    local s = describe(c.set, c.key).plain
    s = s:gsub('pinned to the left', '')
    if s:find('leftmost position') or s:find('rightmost position') or s:find('jokers to the %a+') then return 'hold' end
    if s:find('leftmost joker') then return 'first' end
    if s:find('rightmost joker') then return 'last' end
    if s:find('adjacent joker') or (s:find('adjacent') and not s:find('cards? adjacent') and not s:find('adjacent cards?')) then return 'both' end
    local l, r = s:find('joker to the left'), s:find('joker to the right')
    if l and r then return 'both' elseif l then return 'left' elseif r then return 'right' end
    if s:find('to the left') or s:find('to the right') then return 'hold' end
end

local RARITY = { [1] = 1, [2] = 2, [3] = 3, [4] = 5, Common = 1, Uncommon = 2, Rare = 3, Legendary = 5,
    cry_epic = 4, cry_exotic = 6, cry_candy = 0.5, cry_cursed = 0 }
function O.rarity(card)
    if not is_joker(card) then return -1 end
    local r = card.config.center.rarity
    if RARITY[r] then return RARITY[r] end
    local def = SMODS.Rarities and SMODS.Rarities[r]
    local w = def and tonumber(def.default_weight) or 0
    return w >= 0.7 and 1 or w >= 0.25 and 2 or w >= 0.05 and 3 or w > 0 and 3.5 or 5.5
end

----------------------------------------------------------------------
-- Planning a new order
----------------------------------------------------------------------
local function keys_for(cards, mode)
    local first = {} -- order of first appearance, so existing arrangement breaks ties
    local function seen(v) if not first[v] then first[#first + 1] = v; first[v] = #first end return first[v] end
    local out = {}
    for i, c in ipairs(cards) do
        local key = c.config.center.key
        if mode == 'scoring' then
            local high, low = O.tiers(c)
            out[c] = { high, low, i }
        elseif mode == 'utility' then
            out[c] = { O.utility(c), i }
        elseif mode == 'rarity' then
            out[c] = { -O.rarity(c), seen('k' .. key), i }
        else
            local kind = is_joker(c) and O.utility(c) * 10 + O.tiers(c) or tostring(c.ability.set)
            out[c] = { seen('g' .. kind), seen('k' .. key), seen('e' .. tostring(c.edition and c.edition.key)), i }
        end
    end
    return out
end

local function before(a, b)
    for i = 1, #a do if a[i] ~= b[i] then return a[i] < b[i] end end
    return false
end

-- movable(card) says whether the sort may touch a card. Returns the new order and
-- the number of positional Jokers that shaped it.
function O.plan(cards, mode, movable)
    local n = #cards
    local fixed, joined, positional = {}, {}, 0 -- joined[i]: i and i+1 stay together
    for i, c in ipairs(cards) do
        if I.is_pinned(c) or not movable(c) then fixed[i] = true end
        local p = O.position(c)
        if p then positional = positional + 1 end
        if p == 'hold' then fixed[i] = true
        elseif p == 'first' then fixed[1] = true
        elseif p == 'last' then fixed[n] = true end
        -- With no neighbour to keep, the empty side is what has to be kept.
        if p == 'right' or p == 'both' then if i < n then joined[i] = true else fixed[i] = true end end
        if p == 'left' or p == 'both' then if i > 1 then joined[i - 1] = true else fixed[i] = true end end
    end
    for i = 1, n - 1 do if joined[i] and fixed[i] then fixed[i + 1] = true end end
    for i = n - 1, 1, -1 do if joined[i] and fixed[i + 1] then fixed[i] = true end end

    -- Units are runs of joined cards; segments are runs of free places.
    local keys, units, segments = keys_for(cards, mode), {}, {}
    local i = 1
    while i <= n do
        if fixed[i] then i = i + 1 else
            if i == 1 or fixed[i - 1] then segments[#segments + 1] = { start = i, size = 0 } end
            local unit = { cards[i], segment = #segments }
            while joined[i] do i = i + 1; unit[#unit + 1] = cards[i] end
            -- A joined run sorts by the card its positional Jokers act on.
            unit.key = keys[unit[#unit]]
            for _, c in ipairs(unit) do if not O.position(c) then unit.key = keys[c]; break end end
            units[#units + 1] = unit
            segments[#segments].size = segments[#segments].size + #unit
            i = i + 1
        end
    end
    table.sort(units, function(a, b) return before(a.key, b.key) end)

    local function fill(same_segment)
        local out, used = {}, {}
        for k, c in ipairs(cards) do if fixed[k] then out[k] = c end end
        for s, seg in ipairs(segments) do
            local at, left = seg.start, seg.size
            for u, unit in ipairs(units) do
                if not used[u] and #unit <= left and (not same_segment or unit.segment == s) then
                    used[u] = true
                    for _, c in ipairs(unit) do out[at] = c; at = at + 1 end
                    left = left - #unit
                end
            end
            if left > 0 then return nil end
        end
        return out
    end
    -- Joined runs may not fit around fixed cards; then sort between them instead.
    return fill(false) or fill(true), positional
end

local function same(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end
local function copy(t) local o = {}; for i, v in ipairs(t) do o[i] = v end return o end

local function apply(area, order)
    for i = 1, #order do area.cards[i] = order[i] end
    area:set_ranks()
    area:align_cards()
end

-- Returns 'locked', 'same' or 'sorted', and the number of positional Jokers.
function O.sort(area, mode, movable)
    if I.order_locked() then return 'locked' end
    local order, positional = O.plan(area.cards, mode, movable)
    if same(order, area.cards) then return 'same', positional end
    O.history[#O.history + 1] = { area = area, order = copy(area.cards) }
    if #O.history > 20 then table.remove(O.history, 1) end
    apply(area, order)
    return 'sorted', positional
end

local function last_for(area)
    for i = #O.history, 1, -1 do if O.history[i].area == area then return i end end
end
function O.can_undo(area) return not I.order_locked() and last_for(area) ~= nil end

-- Back to the order before the last sort. Cards sold since are skipped, cards
-- gained since go to the end, and pinned cards stay where the game keeps them.
function O.undo(area)
    if not O.can_undo(area) then return false end
    local old = table.remove(O.history, last_for(area)).order
    local free, listed = {}, {}
    local function add(c)
        if not listed[c] and I.index_of(area, c) then
            listed[c] = true
            if not I.is_pinned(c) then free[#free + 1] = c end
        end
    end
    for _, c in ipairs(old) do add(c) end
    for _, c in ipairs(copy(area.cards)) do add(c) end
    local order, k = {}, 0
    for i, c in ipairs(area.cards) do
        if I.is_pinned(c) then order[i] = c else k = k + 1; order[i] = free[k] end
    end
    apply(area, order)
    return true
end

function O.reset() O.history = {} end

return O
