-- In-game tests for Joker's Drawer. Runs only when the sandbox launcher sets
-- JDRAWER_SANDBOX and the save directory really is inside that sandbox.
local sandbox = os.getenv('JDRAWER_SANDBOX')
local save_dir = love.filesystem.getSaveDirectory():gsub('\\', '/')
if not sandbox or not save_dir:lower():find(sandbox:gsub('\\', '/'):lower(), 1, true) then
    error('JDrawerTest must only run inside the sandbox (save dir: ' .. save_dir .. ')')
end

local LOG = 'jdtest.log'
love.filesystem.write(LOG, '')
local passed, failed = 0, 0
local T = {}
function T.log(...)
    local s = table.concat({ ... }, ' ')
    love.filesystem.append(LOG, s .. '\n')
end
function T.check(name, ok, detail)
    if ok then passed = passed + 1 else failed = failed + 1 end
    T.log(ok and 'PASS' or 'FAIL', name, (not ok and detail) and ('-- ' .. tostring(detail)) or '')
    return ok
end

-- Input: the game polls love.mouse.getPosition, so that is what gets faked.
local mx, my = 5, 5
love.mouse.getPosition = function() return mx, my end
function T.frames(n) for _ = 1, n or 1 do coroutine.yield() end end
function T.wait_until(f, limit, what)
    for _ = 1, limit or 1200 do
        if f() then return true end
        coroutine.yield()
    end
    T.log('TIMEOUT', what or '?', 'state=' .. tostring(G.STATE), 'locked=' .. tostring(G.CONTROLLER.locked))
    return false
end
function T.at(node, dx, dy)
    local u = G.TILESCALE * G.TILESIZE
    return (node.T.x + node.T.w * (dx or 0.5) + G.ROOM.T.x) * u, (node.T.y + node.T.h * (dy or 0.5) + G.ROOM.T.y) * u
end
function T.point(x, y) mx, my = x, y; T.frames(4) end
function T.press() love.mousepressed(mx, my, 1); T.frames(3) end
function T.release() love.mousereleased(mx, my, 1); T.frames(3) end
function T.click(node)
    T.point(T.at(node))
    T.press(); T.release(); T.frames(4)
end
function T.key(k) love.keypressed(k); T.frames(3); love.keyreleased(k); T.frames(3) end
function T.shot(name)
    T.frames(3)
    love.graphics.captureScreenshot(function(img) img:encode('png', name .. '.png') end)
    T.frames(3)
end
-- Finds an enabled button by callback and value, anywhere under a UIBox.
function T.button(root, callback, value)
    local function walk(n)
        if not n then return end
        if n.config and n.config.button == callback
            and (value == nil or (n.config.ref_table and n.config.ref_table.value == value)) then return n end
        if n.config and n.config.object and n.config.object.UIRoot then
            local r = walk(n.config.object.UIRoot)
            if r then return r end
        end
        for _, c in pairs(n.children or {}) do
            if type(c) == 'table' and c.UIBox then local r = walk(c); if r then return r end end
        end
    end
    return walk(root.UIRoot)
end
function T.keys(area)
    local out = {}
    for i, c in ipairs(area.cards) do out[i] = c.config.center.key end
    return table.concat(out, ',')
end
function T.idle()
    -- The base event queue is never empty for long, so ask for a quiet spell instead.
    local quiet = 0
    return T.wait_until(function()
        quiet = (JokersDrawer.inventory.ready() and not G.CONTROLLER.locked) and quiet + 1 or 0
        return quiet >= 20
    end, 900, 'idle')
end
JDrawerTest = T

local suites = assert(SMODS.load_file('suites.lua'))()
local co = coroutine.create(function()
    T.wait_until(function() return G.STAGE == G.STAGES.MAIN_MENU and G.MAIN_MENU_UI end, 6000, 'menu')
    T.frames(60)
    local wanted = assert(suites.groups[os.getenv('JDRAWER_GROUP')], 'unknown test group')
    for _, name in ipairs(wanted) do
        local t0 = love.timer.getTime()
        T.log('== ' .. name)
        suites[name](T)
        T.log(('   (%.1fs)'):format(love.timer.getTime() - t0))
    end
end)

local update = Game.update
function Game:update(dt)
    update(self, dt)
    if not co then return end
    local ok, err = coroutine.resume(co)
    if not ok then
        failed = failed + 1
        T.log('ERROR', err, debug.traceback(co))
    end
    if not ok or coroutine.status(co) == 'dead' then
        co = nil
        T.log(('DONE passed=%d failed=%d'):format(passed, failed))
        love.event.quit()
    end
end

-- A crash in the game itself must end the run, not sit on the crash screen.
local handler = love.errorhandler or love.errhand
local function on_crash(msg)
    T.log('CRASH', tostring(msg), debug.traceback())
    T.log(('DONE passed=%d failed=%d'):format(passed, failed + 1))
    os.exit(1)
end
love.errorhandler, love.errhand = on_crash, on_crash
