-- The GoPro mod's car mounts (scripts/lib/gopro_car.luau), by DatSavageCactus. (VISE, GTA VI 1.0.2.1, offline story mode)
-- Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
--
-- Three ways to put the camera on a car: a suction cup on its side, a pole on the rear window, and a long pole on two
-- feet over the back. They are put together from pieces of our own (gopro model folder, make_mounts.py), joined at balls.
--
-- Cars differ, so nothing is measured beforehand: while the car stands still the script feels for its bodywork with the
-- game's own probe lines (the ones that stop at a vehicle), at the middle and the rim of each foot, and turns the foot the
-- way the panel there faces. Everything is worked out in the car's own frame (right, ahead, up, metres) and pinned to the car.
-- GoPro.luau uses setup, tick, rows, press and remove.

local ViseHelpers = require("vise_helpers")
local Wear = require("gopro_wear")

local Car = {}

type V = { number }
type M = { { number } } -- columns are the axes
type Spot = { [string]: number }
type Place = { piece: string, at: V, axes: M }

-- THE PIECES, the same numbers as in make_mounts.py. rim: how far out a foot is looked at.
local JOINT, ARM, POLE, BOOM, LEG = 0.062, 0.100, 0.950, 1.500, 0.240
local CLAMP_DOWN, CLAMP_AT = 0.032, 0.340
local BALL = 0.010
local RIM = { cup = 0.038, foot = 0.075 }
local PIECES = { "cup", "foot", "arm", "leg", "pole", "boom" }

-- THE MOUNTS. moves: what the menu can change: which number, its name, step, unit, how far it goes, what it does.
local AIM = {
    { "turn", "Turn the camera", 5, "\u{B0}", 180, "Turns the camera to the left or right." },
    { "tilt", "Tilt the camera", 5, "\u{B0}", 60, "Tips the camera up or down." },
}
type Mount = { id: string, name: string, usual: Spot, moves: { { any } }, help: string }
local MOUNTS: { Mount } = {
    { id = "side", name = "Side", usual = { ahead = 0, up = 0, turn = 0, tilt = 0 }, help = "A suction cup low on the side, behind the front wheel.",
        moves = {
            { "ahead", "Back or forward", 0.02, " cm", 1.6, "Moves the cup along the car." },
            { "up", "Down or up", 0.02, " cm", 0.5, "Moves the cup down or up." },
            AIM[1], AIM[2],
        } },
    { id = "pole", name = "Rear window", usual = { side = 0, up = 0, lean = 0, turn = 0, tilt = 0 }, help = "An upright pole on the rear window.",
        moves = {
            { "side", "Left or right", 0.02, " cm", 0.6, "Moves the foot across the window." },
            { "up", "Down or up", 0.02, " cm", 0.5, "Moves the foot along the window." },
            { "lean", "Lean the pole", 5, "\u{B0}", 45, "Leans the pole back or forward." },
            AIM[1], AIM[2],
        } },
    { id = "rig", name = "Long pole", usual = { side = 0, ahead = 0, raise = 0, turn = 0, tilt = 0 }, help = "A long pole on suction cups that looks at the car from behind.",
        moves = {
            { "side", "Left or right", 0.02, " cm", 0.6, "Moves the whole mount across the car." },
            { "ahead", "Back or forward", 0.02, " cm", 1.5, "Moves the whole mount along the car." },
            { "raise", "Raise the pole", 2, "\u{B0}", 14, "Lowers or raises the end of the pole. The leg follows." },
            AIM[1], AIM[2],
        } },
}
local RAISE, LOOK_DOWN = 38, -18 -- the long pole's usual angle, and the camera's on it
local BEHIND_WHEEL = 0.55 -- the side cup, behind the middle of the front wheel, metres
local SIDE_UP = 0.62 -- and over the ground
local STILL = 0.5 -- metres a second: the car stands
local FAR = 120 -- a car left this far behind loses its mount, metres
local FIT = "2|rad|3|bone"
local ROOT = 0 -- the car's own frame, as a bone

local log: (string) -> () = vise.log
local camera_models: () -> { string }? = function() return nil end
local model_turn: { [string]: number } = {}
local other_side = false -- the side cup on the left
local mount: Mount? = nil
local spot: Spot = {}

local car: string? = nil
local model = "" -- the car's
local inside = 0.0 -- how long somebody has sat in it
local size: { lo: V, hi: V }? = nil
local layout: { Place }? = nil -- where everything goes, in the car's frame
local stale, repin = true, false
local state = "" -- for the menu
local since, checked = 1.0, 0.0
local keep_wait: number? = nil
local wears: { [string]: any } = {}
local on: { [string]: string } = {} -- the model each piece came as
local bent: { [string]: { o: V, m: M } } = {} -- how the car's bone 0 stands in the car, if it isn't straight
local no_piece: { [string]: boolean } = {}
local told_place: { [string]: string } = {} -- what body_prop was told last

local warned: { [string]: boolean } = {}
local function once(key: string, text: string)
    if not warned[key] then
        warned[key] = true
        log(text)
    end
end
local function call(name: string, sig: string, ...: any): (boolean, any, any, any)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok then
        once(name, name .. " failed: " .. tostring(a))
    end
    return ok, a, b, c
end

------------------------------------------------------------------------------
-- NUMBERS
------------------------------------------------------------------------------
local function add(a: V, b: V, k: number?): V
    local s = k or 1
    return { a[1] + b[1] * s, a[2] + b[2] * s, a[3] + b[3] * s }
end
local function sub(a: V, b: V): V
    return add(a, b, -1)
end
local function dot(a: V, b: V): number
    return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function len(a: V): number
    return math.sqrt(dot(a, a))
end
local function unit(a: V): V
    local l = math.max(len(a), 1e-9)
    return { a[1] / l, a[2] / l, a[3] / l }
end
local function cross(a: V, b: V): V
    return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function cols(x: V, y: V, z: V): M
    return { { x[1], y[1], z[1] }, { x[2], y[2], z[2] }, { x[3], y[3], z[3] } }
end
local function apply(m: M, v: V): V
    return { dot(m[1], v), dot(m[2], v), dot(m[3], v) }
end
local function flip(m: M): M
    return { { m[1][1], m[2][1], m[3][1] }, { m[1][2], m[2][2], m[3][2] }, { m[1][3], m[2][3], m[3][3] } }
end
local function mul(a: M, b: M): M
    local t = flip(b)
    return { { dot(a[1], t[1]), dot(a[1], t[2]), dot(a[1], t[3]) }, { dot(a[2], t[1]), dot(a[2], t[2]), dot(a[2], t[3]) }, { dot(a[3], t[1]), dot(a[3], t[2]), dot(a[3], t[3]) } }
end
-- Axes with z along `up`, and y as near to `front` as it goes. For what is pinned: y must not stand straight up or down,
-- the game's three turns can't be told apart then.
local function facing(up: V, front: V): M
    local z = unit(up)
    local y = add(front, z, -dot(front, z))
    if len(y) < 0.05 then
        y = add({ 0, 0, 1 }, z, -z[3])
    end
    y = unit(y)
    return cols(cross(y, z), y, z)
end
-- The camera upright, turned to the left and tipped up, in degrees.
local function aimed(turn: number, tilt: number): M
    local a, b = math.rad(turn), math.rad(tilt)
    return mul({ { math.cos(a), -math.sin(a), 0 }, { math.sin(a), math.cos(a), 0 }, { 0, 0, 1 } },
        { { 1, 0, 0 }, { 0, math.cos(b), -math.sin(b) }, { 0, math.sin(b), math.cos(b) } })
end

local function frame(e: string): { o: V, m: M }?
    local p = {}
    for i, a in { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } } do
        local ok, x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", e, a[1], a[2], a[3])
        if not ok or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
            return nil
        end
        p[i] = { x, y, z }
    end
    return { o = p[1], m = cols(sub(p[2], p[1]), sub(p[3], p[1]), sub(p[4], p[1])) }
end

------------------------------------------------------------------------------
-- FEELING FOR THE BODYWORK
------------------------------------------------------------------------------
type Hit = { p: V, n: V }
type Feel = (from: V, dir: V, no_glass: boolean?) -> Hit?
-- What the lines stop at, and whom they pass by. Whoever sits in a car can't be named: the game then passes by the car
-- too, and until GoPro 0.4 that is why nothing was ever found. The rest is only tried when the first finds nothing.
local VEHICLES, ANYTHING = 2, -1
type Way = { stop: number, by_ped: boolean, name: string }
local WAYS: { Way } = {
    { stop = VEHICLES, by_ped = false, name = "vehicles" },
    { stop = ANYTHING, by_ped = false, name = "anything" },
    { stop = VEHICLES, by_ped = true, name = "vehicles, not the driver" },
    { stop = ANYTHING, by_ped = true, name = "anything, not the driver" },
}
local NOBODY = string.rep("\0", 16)
local SOFT, GLASS = 4, 1 -- what they skip: things without collision, glass
local REACH = 4
local b_hit, b_at, b_n, b_who = buffer.create(16), buffer.create(16), buffer.create(16), buffer.create(16)
local last_line = "" -- what became of the last one, for the log

-- The game's lines, given and answered in the car's frame.
local function lines(veh: string, ped: string, way: Way): Feel?
    local f = frame(veh)
    if f == nil then
        return nil
    end
    local o, m, back = f.o, f.m, flip(f.m)
    return function(from: V, dir: V, no_glass: boolean?): Hit?
        local a = add(o, apply(m, from))
        local b = add(a, apply(m, dir), REACH)
        local ok, id = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32",
            a[1], a[2], a[3], b[1], b[2], b[3], way.stop, if way.by_ped then ped else NOBODY, if no_glass then SOFT + GLASS else SOFT)
        if not ok or type(id) ~= "number" or id == 0 then
            last_line = "refused"
            return nil
        end
        buffer.fill(b_hit, 0, 0)
        buffer.fill(b_who, 0, 0)
        local ok_r, done = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, b_hit, b_at, b_n, b_who, false)
        if not ok_r or done ~= 2 then
            last_line = "no answer, " .. tostring(done)
            return nil
        elseif buffer.readu8(b_hit, 0) == 0 then
            last_line = "hit nothing"
            return nil
        elseif buffer.readstring(b_who, 0, 16) ~= veh then
            last_line = "hit something else"
            return nil
        end
        local p = { buffer.readf32(b_at, 0), buffer.readf32(b_at, 4), buffer.readf32(b_at, 8) }
        local n = { buffer.readf32(b_n, 0), buffer.readf32(b_n, 4), buffer.readf32(b_n, 8) }
        p, n = apply(back, sub(p, o)), apply(back, n)
        if p[1] ~= p[1] or n[1] ~= n[1] or len(n) < 0.5 then
            last_line = "no direction"
            return nil
        end
        n = unit(n)
        return { p = p, n = if dot(n, dir) > 0 then { -n[1], -n[2], -n[3] } else n }
    end
end

-- The cars with an open bed, only for when the lines find nothing: how far along the car, from the back, the cabin ends.
local BEDS: { [string]: number } = {}
for name, at in { ganado = 0.345, slamvan = 0.42, riata = 0.42, riataclassic = 0.42, reclaimer = 0.42, reclaimerclassic = 0.42, bison = 0.42,
    bison4 = 0.42, bison900 = 0.42, bison1800 = 0.42, bison3800 = 0.42, caracara4x4 = 0.38, guardiantx2 = 0.42, montagnepu = 0.38,
    sandking_4dr = 0.38, sandkingxt = 0.42, marshall = 0.42, hustler = 0.42 } do
    BEDS[string.upper(tostring(vise.mm3_64(name)))] = at
end

-- A plain car of the same size, for when the lines find nothing: a body and a cabin with a slanted rear window, or an
-- upright one with a bed behind it. bed: where the cabin ends, nil without a bed.
local function plain(lo: V, hi: V, bed: number?): Feel
    local h, l = hi[3] - lo[3], hi[2] - lo[2]
    local belt = lo[3] + h * 0.64
    local wide = (hi[1] - lo[1]) / 2 - 0.12 -- the size counts the mirrors
    local mid = (hi[1] + lo[1]) / 2
    local slope = unit({ 0, -(hi[3] - belt), l * 0.13 })
    local solids = {
        { { { 0, 0, 1 }, { 0, 0, belt } }, { { 0, -1, 0 }, { 0, lo[2], 0 } }, { { 0, 1, 0 }, { 0, hi[2], 0 } }, { { 1, 0, 0 }, { mid + wide, 0, 0 } },
            { { -1, 0, 0 }, { mid - wide, 0, 0 } }, { { 0, 0, -1 }, { 0, 0, lo[3] + 0.2 } } },
        { { { 0, 0, 1 }, { 0, 0, hi[3] } }, { slope, { 0, lo[2] + l * 0.2, belt } }, { unit({ 0, 1, 1 }), { 0, lo[2] + l * 0.68, belt } },
            { { 1, 0, 0 }, { mid + wide * 0.8, 0, 0 } }, { { -1, 0, 0 }, { mid - wide * 0.8, 0, 0 } }, { { 0, 0, -1 }, { 0, 0, belt - 0.05 } } },
    }
    if bed ~= nil then
        local cab, floor = lo[2] + l * bed, lo[3] + h * 0.4
        local function box(x0: number, x1: number, y0: number, y1: number, top: number): any
            return { { { 0, 0, 1 }, { 0, 0, top } }, { { 0, -1, 0 }, { 0, y0, 0 } }, { { 0, 1, 0 }, { 0, y1, 0 } }, { { 1, 0, 0 }, { x1, 0, 0 } },
                { { -1, 0, 0 }, { x0, 0, 0 } }, { { 0, 0, -1 }, { 0, 0, lo[3] + 0.2 } } }
        end
        local a, b = mid - wide, mid + wide
        solids = { box(a, b, cab, hi[2], belt), box(a, b, lo[2], cab, floor), box(a, a + 0.08, lo[2], cab, belt), box(b - 0.08, b, lo[2], cab, belt),
            box(a, b, lo[2], lo[2] + 0.1, belt),
            { { { 0, 0, 1 }, { 0, 0, hi[3] } }, { unit({ 0, -1, 0.15 }), { 0, cab, belt } }, { unit({ 0, 1, 1 }), { 0, lo[2] + l * 0.68, belt } },
                { { 1, 0, 0 }, { mid + wide * 0.8, 0, 0 } }, { { -1, 0, 0 }, { mid - wide * 0.8, 0, 0 } }, { { 0, 0, -1 }, { 0, 0, belt - 0.05 } } } }
    end
    return function(from: V, dir: V): Hit?
        local best, best_n = math.huge, nil
        for _, planes in solids do
            local t0, t1, n0 = 0, REACH, nil
            for _, s in planes do
                local n, gap = s[1], dot(sub(s[2], from), s[1])
                local along = dot(n, dir)
                if math.abs(along) < 1e-9 then
                    if gap < 0 then
                        t1 = -1
                    end
                elseif along < 0 then
                    if gap / along > t0 then
                        t0, n0 = gap / along, n
                    end
                else
                    t1 = math.min(t1, gap / along)
                end
            end
            if n0 ~= nil and t0 <= t1 and t0 < best then
                best, best_n = t0, n0
            end
        end
        return if best_n ~= nil then { p = add(from, dir, best), n = best_n } else nil
    end
end

-- A foot on the bodywork: where its middle goes and which way it faces, from the middle and four points of its rim.
-- rough: how far the panel is from flat there, metres.
local function seat(feel: Feel, from: V, dir: V, rim: number): (Hit?, number)
    local mid = feel(from, dir)
    if mid == nil then
        return nil, math.huge
    end
    local m = facing(dir, if math.abs(dir[3]) > 0.7 then { 0, 1, 0 } else { 0, 0, 1 })
    local x, y = { m[1][1], m[2][1], m[3][1] }, { m[1][2], m[2][2], m[3][2] }
    local a, b, c, d = feel(add(from, x, rim), dir), feel(add(from, x, -rim), dir), feel(add(from, y, rim), dir), feel(add(from, y, -rim), dir)
    if a == nil or b == nil or c == nil or d == nil then
        return mid, 0.05
    end
    local n = unit(cross(sub(a.p, b.p), sub(c.p, d.p)))
    if dot(n, dir) > 0 then
        n = { -n[1], -n[2], -n[3] }
    end
    local out, rough = -math.huge, 0
    for _, h in { mid, a, b, c, d } do
        local k = dot(sub(h.p, mid.p), n)
        out, rough = math.max(out, k), math.max(rough, math.abs(k))
    end
    if rough > 0.03 then -- an edge or a gap: its rim says nothing about the panel
        return mid, rough
    end
    return { p = add(mid.p, n, out * 0.5), n = n }, rough
end

-- What stands along the car's length: the highest point at every 5 cm, from the back to the front.
local function along(feel: Feel, lo: V, hi: V, x: number): { Hit }
    local list = {}
    for i = 0, math.floor((hi[2] - lo[2]) * 0.8 / 0.05) do
        local h = feel({ x, lo[2] + 0.02 + i * 0.05, hi[3] + 0.6 }, { 0, 0, -1 })
        if h ~= nil then
            table.insert(list, h)
        end
    end
    return list
end
local function roof_of(list: { Hit }): (number, number) -- how high, and where it ends at the back. Without a roof that is the windscreen
    local top = -math.huge
    for _, h in list do
        top = math.max(top, h.p[3])
    end
    for _, h in list do
        if h.p[3] > top - 0.06 then
            return top, h.p[2]
        end
    end
    return top, 0
end

-- The first long flat stretch from the back, lower than the roof: the trunk. Where it begins and ends, nil without one.
local function trunk_of(list: { Hit }, top: number, front: number): (number?, number?)
    local first, last: V? = nil, nil
    for _, h in list do
        local flat = h.p[2] < front and h.n[3] > 0.9 and h.p[3] < top - 0.12 and h.p[3] > top - 0.75
        if flat and last ~= nil and h.p[2] - last[2] < 0.12 and math.abs(h.p[3] - last[3]) < 0.05 then
            last = h.p
        elseif last ~= nil and last[2] - first >= 0.35 then
            break
        elseif flat then
            first, last = h.p[2], h.p
        end
    end
    if last ~= nil and last[2] - first >= 0.35 then
        return first, last[2]
    end
    return nil, nil
end
-- An open bed: behind the cabin a floor with higher walls on both sides. A trunk slopes down to its sides instead.
local function has_bed(feel: Feel, lo: V, hi: V): boolean
    local deep = 0
    for i = 0, 4 do
        local y = lo[2] + 0.3 + i * 0.12
        local function high(x: number): number
            local h = feel({ x, y, hi[3] + 0.6 }, { 0, 0, -1 })
            return if h ~= nil then h.p[3] else -math.huge
        end
        local floor, left, right = high(0), -math.huge, -math.huge
        for k = 0, 12 do
            local x = hi[1] - 0.04 - k * 0.035
            left, right = math.max(left, high(-x)), math.max(right, high(x))
        end
        if floor > -math.huge and math.min(left, right) > floor + 0.15 then
            deep += 1
        end
    end
    return deep >= 3
end
local function no_roof(rear: number, lo: V, hi: V): boolean
    return rear > lo[2] + (hi[2] - lo[2]) * 0.55
end

------------------------------------------------------------------------------
-- THE MOUNTS, put together. Each gives its pieces' places, or why it couldn't.
------------------------------------------------------------------------------
local function with_camera(list: { Place }, ball: V, turn: number, tilt: number): { Place }
    local m = aimed(turn, tilt)
    table.insert(list, { piece = "camera", at = add(ball, { m[1][3], m[2][3], m[3][3] }, BALL), axes = m })
    return list
end

local function side_mount(feel: Feel, veh: string, lo: V, hi: V): ({ Place }?, string)
    local s = if other_side then -1 else 1
    -- the middle of the front wheel, from the car's own bones if they go by the usual name
    local wheel = lo[2] + (hi[2] - lo[2]) * 0.8
    local ok, bone = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", veh, vise.joaat(if other_side then "wheel_lf" else "wheel_rf"))
    if ok and type(bone) == "number" and bone > 0 then
        local ok_p, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", veh, bone)
        local f = frame(veh)
        if ok_p and type(x) == "number" and f ~= nil then
            local p = apply(flip(f.m), sub({ x, y, z }, f.o))
            if p[2] > 0 and p[2] < hi[2] and p[1] * s > 0 then
                wheel = p[2]
            end
        end
    end
    local best, best_cost = nil, math.huge
    for _, dz in { 0, 0.05, -0.05, 0.1, -0.1 } do
        for _, dy in { 0, -0.05, 0.05, -0.1, -0.15, -0.2 } do
            local y, z = wheel - BEHIND_WHEEL + spot.ahead + dy, lo[3] + SIDE_UP + spot.up + dz
            local h, rough = seat(feel, { s * (math.max(math.abs(lo[1]), hi[1]) + 0.6), y, z }, { -s, 0, 0 }, RIM.cup)
            -- flat, facing sideways, and near what was asked for
            if h ~= nil and math.abs(h.n[1]) > 0.75 then
                local cost = rough * 10 + (1 - math.abs(h.n[1])) + math.abs(dy) + math.abs(dz)
                if cost < best_cost then
                    best, best_cost = h, cost
                end
            end
        end
        if best_cost < 0.12 then
            break
        end
    end
    if best == nil then
        return nil, "no flat spot"
    end
    local n = best.n
    local ball = add(best.p, n, JOINT)
    local out = unit({ n[1], 0, math.max(n[3], 0) * 0.5 }) -- the arm goes straight out
    return with_camera({
        { piece = "cup", at = best.p, axes = facing(n, { 0, 1, 0 }) },
        { piece = "arm", at = ball, axes = facing(out, { 0, 1, 0 }) },
    }, add(ball, out, ARM), spot.turn, spot.tilt), "on"
end

local function pole_mount(feel: Feel, _: string, lo: V, hi: V): ({ Place }?, string)
    local x = spot.side
    local list = along(feel, lo, hi, x)
    if #list < 5 then
        return nil, "no bodywork found"
    end
    local top, rear = roof_of(list)
    local bed = has_bed(feel, lo, hi)
    if no_roof(rear, lo, hi) and not bed then -- an open car: on the trunk, in front
        local back_end, front_end = trunk_of(list, top, lo[2] + (hi[2] - lo[2]) * 0.45)
        rear = (front_end or lo[2] + 0.6) - 0.1
        local foot = seat(feel, { x, math.clamp(rear + spot.up, back_end or lo[2], rear + 0.1), hi[3] + 0.6 }, { 0, 0, -1 }, RIM.foot)
        if foot == nil then
            return nil, "no rear window"
        end
        local ball, b = add(foot.p, foot.n, JOINT), math.rad(spot.lean)
        local up = { 0, math.sin(b), math.cos(b) }
        return with_camera({
            { piece = "foot", at = foot.p, axes = facing(foot.n, { 1, 0, 0 }) },
            { piece = "pole", at = ball, axes = facing(up, { 0, 1, 0 }) },
        }, add(ball, up, POLE), spot.turn, spot.tilt), "on"
    end
    -- lines from all around the back of the cabin to its middle, from straight up to straight back
    local c = { x, rear + 0.1, top - 0.75 }
    local function from(a: number): (Hit?, V, V)
        local d = { 0, math.cos(a), -math.sin(a) } -- inward
        local p = add(c, d, if bed then -0.95 else -REACH + 0.5) -- in a bed from inside it, or they'd meet the tailgate
        return feel(p, d), p, d
    end
    local glass, slanted, lower = {}, {}, nil
    local near = math.huge
    local solid = 0 -- where glass or not made no difference. Without any, the game reads that differently and it says nothing
    for i = 0, 40 do
        local a = math.rad(88 - i * 2)
        local h, p, d = from(a)
        if h ~= nil and h.p[3] < top - 0.03 then
            local behind = feel(p, d, true)
            local clear = behind == nil or len(sub(behind.p, h.p)) > 0.03 -- only glass lets the second line through
            if not clear then
                solid += 1
            end
            if clear and (#glass == 0 or i - glass[#glass][1] <= 2) then
                table.insert(glass, { i, a })
            end
            if h.n[3] > 0.05 and h.n[3] < 0.95 and h.n[2] < -0.2 and (#slanted == 0 or i - slanted[#slanted][1] <= 2) then
                table.insert(slanted, { i, a })
            end
            if bed then -- its window stands upright: a hand's width under the roof's edge
                if h.n[2] < -0.5 and math.abs(h.p[3] - top + 0.24) < near then
                    lower, near = a, math.abs(h.p[3] - top + 0.24)
                end
            elseif lower == nil and h.p[3] < top - 0.15 then
                lower = a
            end
        end
    end
    if solid < 3 then
        glass = {}
    end
    local run = if #glass >= 3 then glass elseif #slanted >= 3 and not bed then slanted else nil
    local a = if run ~= nil then (run[1][2] + run[#run][2]) / 2 else lower
    if a == nil then
        return nil, "no rear window"
    end
    local h = from(a)
    if h ~= nil and spot.up ~= 0 then
        a = math.clamp(a + spot.up / math.max(len(sub(h.p, c)), 0.3), math.rad(4), math.rad(90))
    end
    local _, p, d = from(a)
    local foot = seat(feel, p, d, RIM.foot)
    if foot == nil then
        return nil, "no rear window"
    end
    local ball = add(foot.p, foot.n, JOINT)
    -- upright, or as far back as it has to go to clear the roof's edge
    local up: V = { 0, 0, 1 }
    for i = 0, 7 do
        local b = math.rad(-i * 5 + spot.lean)
        up = { 0, math.sin(b), math.cos(b) }
        local hit = feel(add(ball, up, POLE), { -up[1], -up[2], -up[3] })
        if spot.lean ~= 0 or hit == nil or dot(sub(hit.p, ball), up) < 0.03 then
            break
        end
    end
    log(string.format("rear window%s: %s, foot at %.2f %.2f %.2f, faces %.2f %.2f %.2f, roof %.2f", if bed then " over a bed" else "", if #glass >= 3 then "glass found" elseif run ~= nil then "by its slope" else "guessed",
        foot.p[1], foot.p[2], foot.p[3], foot.n[1], foot.n[2], foot.n[3], top))
    return with_camera({
        { piece = "foot", at = foot.p, axes = facing(foot.n, { 1, 0, 0 }) },
        { piece = "pole", at = ball, axes = facing(up, { 0, 1, 0 }) },
    }, add(ball, up, POLE), spot.turn, spot.tilt), "on"
end

local function rig_mount(feel: Feel, _: string, lo: V, hi: V): ({ Place }?, string)
    local x = spot.side
    local list = along(feel, lo, hi, x)
    if #list < 5 then
        return nil, "no bodywork found"
    end
    local top, rear = roof_of(list)
    -- over a bed it stands on the cabin's roof: a bed has ribs and a tailgate in the way
    local bed = has_bed(feel, lo, hi)
    local open = no_roof(rear, lo, hi) and not bed
    local back_end: number?, front_end: number? = nil, nil
    if not bed then
        back_end, front_end = trunk_of(list, top, if open then lo[2] + (hi[2] - lo[2]) * 0.45 else rear)
    end
    local on_trunk = back_end ~= nil and front_end ~= nil
    if open and not on_trunk then
        return nil, "no room for it"
    end
    local front = if on_trunk then (front_end :: number) - 0.09 else rear + 0.6
    local last = if on_trunk then (back_end :: number) + 0.05 else rear + 0.06
    front += spot.ahead
    last = math.min(last, front - 0.15) + math.min(spot.ahead, 0)
    local function down(y: number, rim: number): Hit?
        return (seat(feel, { x, y, hi[3] + 0.6 }, { 0, 0, -1 }, rim))
    end
    local foot = down(front, RIM.foot)
    if foot == nil then
        return nil, "no bodywork there"
    end
    local ball = add(foot.p, foot.n, JOINT)
    local want = RAISE + spot.raise
    -- The leg has one length: the second cup goes where it reaches the clamp. If it can't at this angle, the next one is tried.
    for _, off in { 0, -3, 3, -6, 6, -9, 9, -12, 12, -16, 16, -20 } do
        local t = math.rad(math.clamp(want + off, 14, 56))
        local dir, under = { 0, -math.cos(t), math.sin(t) }, { 0, -math.sin(t), -math.cos(t) }
        local clamp = add(add(ball, dir, CLAMP_AT), under, CLAMP_DOWN)
        local function gap(y: number): (number?, Hit?)
            local h = feel({ x, y, hi[3] + 0.6 }, { 0, 0, -1 })
            if h == nil or h.n[3] < 0.8 then
                return nil, nil
            end
            return len(sub(add(h.p, h.n, JOINT), clamp)) - LEG, h
        end
        local found: number? = nil
        local before: number? = nil
        local y = foot.p[2] - 0.135
        while y >= last - 0.001 do
            local g = gap(y)
            if g ~= nil and before ~= nil and (g > 0) ~= (before > 0) then
                local near, far = y + 0.03, y -- between these two it fits
                for _ = 1, 5 do
                    local m = (near + far) / 2
                    local gm = gap(m)
                    if gm ~= nil and (gm > 0) == (before > 0) then
                        near = m
                    else
                        far = m
                    end
                end
                found = (near + far) / 2 -- the last one stays: the leg stands wide
            end
            before = g
            y -= 0.03
        end
        if found ~= nil then
            local cup = down(found :: number, RIM.cup) :: Hit
            local leg_from = add(cup.p, cup.n, JOINT)
            log(string.format("long pole: on the %s, feet at %.2f and %.2f, %.2f and %.2f up, pole at %d degrees, leg off by %.1f cm", if on_trunk then "trunk" elseif bed then "roof, over a bed" else "roof",
                foot.p[2], cup.p[2], foot.p[3], cup.p[3], math.floor(math.deg(t) + 0.5), (len(sub(clamp, leg_from)) - LEG) * 100))
            return with_camera({
                { piece = "foot", at = foot.p, axes = facing(foot.n, { 0, 1, 0 }) },
                { piece = "boom", at = ball, axes = facing(dir, { 0, math.sin(t), math.cos(t) }) },
                { piece = "cup", at = cup.p, axes = facing(cup.n, { 0, 1, 0 }) },
                { piece = "leg", at = leg_from, axes = facing(sub(clamp, leg_from), { 1, 0, 0 }) },
            }, add(ball, dir, BOOM), spot.turn, spot.tilt + LOOK_DOWN), "on"
        end
    end
    return nil, "no room for it"
end
local BUILD = { side = side_mount, pole = pole_mount, rig = rig_mount }

------------------------------------------------------------------------------
-- WHAT IS CHOSEN, kept for each kind of car
------------------------------------------------------------------------------
local function spot_key(m: Mount): string
    return "car_" .. m.id .. "_" .. model
end
local function read_spot()
    spot = {}
    local m = mount
    if m == nil then
        return
    end
    spot = table.clone(m.usual)
    local v = if model ~= "" then vise.storage.get(spot_key(m)) else nil
    if type(v) == "string" then
        for what, n in string.gmatch(v, "(%a+)=([%d%.%-]+)") do
            if spot[what] ~= nil then
                spot[what] = tonumber(n) or 0
            end
        end
    end
end
local function moved(): boolean
    for what, v in spot do
        if math.abs(v - (mount :: Mount).usual[what]) > 0.0001 then
            return true
        end
    end
    return false
end
local function keep_spot()
    keep_wait = nil
    local m = mount
    if m == nil or model == "" then
        return
    end
    local parts = {}
    for _, mv in m.moves do
        table.insert(parts, string.format("%s=%.3f", mv[1], spot[mv[1]]))
    end
    local text = table.concat(parts, "|")
    vise.storage.set(spot_key(m), if moved() then text else "")
    log(string.format("spot for %s on %s: %s%s", m.name, model, text, if m.id == "side" then if other_side then ", left" else ", right" else ""))
end
local function choose(id: any)
    if keep_wait ~= nil then
        keep_spot()
    end
    mount = nil
    for _, m in MOUNTS do
        if m.id == id then
            mount = m
        end
    end
    read_spot()
    stale, layout = true, nil
end

------------------------------------------------------------------------------
-- PUTTING IT ON
------------------------------------------------------------------------------
-- Where a piece is pinned, as body_prop wants it: in the frame of the car's bone 0.
local function pin_of(p: Place): (V, M)
    local at, axes = p.at, p.axes
    if p.piece == "camera" then
        axes = mul(axes, aimed(model_turn[on.camera or ""] or 0, 0))
    end
    local b = bent[p.piece]
    if b ~= nil then
        local back = flip(b.m)
        at, axes = apply(back, sub(at, b.o)), mul(back, axes)
    end
    return at, axes
end

local function wear(p: Place, i: number): any
    local key = "car_pin_" .. p.piece
    local w = wears[p.piece]
    if w == nil then
        if vise.storage.get("body_prop_fit") == nil then
            vise.storage.set("body_prop_fit", FIT)
        end
        w = Wear.new({
            models = if p.piece == "camera" then camera_models() or {} else { "bikelife_gopro_" .. p.piece },
            side = (i - 3) * 0.6, height = 3.5, -- where it is asked for, clear of the car, before it's pinned
            bone = ROOT,
            place_key = key,
            log = log,
            on_worn = function(name: string)
                on[p.piece] = name
                repin, checked = true, 0
            end,
        })
        w.standing_still = function() return false end -- that is about people
        wears[p.piece] = w
    end
    -- its place is known, so body_prop has nothing to measure
    if not w:is_worn() then
        local at, m = pin_of(p)
        local text = string.format("%s|%d|%s|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f", model, ROOT, w.sig,
            at[1], at[2], at[3], m[1][1], m[1][2], m[1][3], m[2][1], m[2][2], m[2][3], m[3][1], m[3][2], m[3][3])
        if told_place[p.piece] ~= text then
            told_place[p.piece] = text
            vise.storage.set(key, text)
        end
    end
    return w
end

-- Is every piece where it should be, seen from the car? If the car's bone 0 isn't the car's own frame, that is learned here, once.
local function check(veh: string)
    local f = frame(veh)
    if f == nil or layout == nil then
        return
    end
    local back = flip(f.m)
    for _, p in layout :: { Place } do
        local w = wears[p.piece]
        if w ~= nil and w:is_worn() and w.off_b ~= nil and w:exists(w.obj) then
            if not w:attached(w.obj, veh) then
                log(p.piece .. " came loose: pinning it again")
                w:pin_at(pin_of(p))
            else
                local o = frame(w.obj)
                if o ~= nil then
                    local at, m = apply(back, sub(o.o, f.o)), mul(back, o.m)
                    local want = p.axes
                    if p.piece == "camera" then
                        want = mul(want, aimed(model_turn[on.camera or ""] or 0, 0))
                    end
                    local off = len(sub(at, p.at))
                    local turn = 0
                    for r = 1, 3 do
                        for c = 1, 3 do
                            turn = math.max(turn, math.abs(m[r][c] - want[r][c]))
                        end
                    end
                    if (off > 0.01 or turn > 0.03) and bent[p.piece] == nil then
                        local bm = mul(m, flip(w.loc))
                        bent[p.piece] = { o = sub(at, apply(bm, w.off_b)), m = bm }
                        log(string.format("%s is %.1f cm and %.2f off its place: pinning it to match", p.piece, off * 100, turn))
                        w:pin_at(pin_of(p))
                    else
                        once("seen_" .. p.piece .. model, string.format("%s in place, %.1f cm off", p.piece, off * 100))
                    end
                end
            end
        end
    end
end

-- Not wanted now. One that was still on its way is let go of too, or body_prop would count it as a try that failed.
local function rest(w: any, dt: number)
    w:update(dt, false, car)
    if w.stage == "spawning" then
        w.stage, w.tries = "none", 0
    end
end

local function take_off(why: string)
    for name, w in wears do
        w:remove(why)
        on[name] = nil
    end
end

local function measure(veh: string, ped: string)
    local m = mount :: Mount
    if size == nil then
        local lo, hi = buffer.create(16), buffer.create(16)
        local _, raw = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
        local ok = call("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", raw, lo, hi)
        local a = { buffer.readf32(lo, 0), buffer.readf32(lo, 4), buffer.readf32(lo, 8) }
        local b = { buffer.readf32(hi, 0), buffer.readf32(hi, 4), buffer.readf32(hi, 8) }
        if not ok or not (b[1] - a[1] > 0.8 and b[2] - a[2] > 1.5 and b[3] - a[3] > 0.6 and b[2] - a[2] < 20) then
            once("size" .. model, "no size for car " .. model)
            a, b = { -1, -2.3, -0.6 }, { 1, 2.3, 0.85 }
        end
        size = { lo = a, hi = b }
        log(string.format("car %s: %.2f to %.2f across, %.2f to %.2f long, %.2f to %.2f high", model, a[1], b[1], a[2], b[2], a[3], b[3]))
    end
    local s = size :: any
    local got: { Place }?, why = nil, "no bodywork found"
    local found = false
    for i, way in WAYS do
        local feel = lines(veh, ped, way)
        if feel ~= nil and #along(feel, s.lo, s.hi, 0) >= 5 then
            found = true
            if i > 1 then -- the one that works is asked first from now on
                table.remove(WAYS, i)
                table.insert(WAYS, 1, way)
            end
            once("way", "the lines feel the car's bodywork (" .. way.name .. ")")
            got, why = (BUILD :: any)[m.id](feel, veh, s.lo, s.hi)
            break
        end
        once("no " .. way.name .. model, string.format("lines for %s: %s", way.name, last_line))
    end
    if not found then
        local bed = BEDS[string.upper(model)]
        log("the probe lines find nothing on this car: placing it by the car's size" .. if bed ~= nil then ", with a bed" else "")
        got, why = (BUILD :: any)[m.id](plain(s.lo, s.hi, bed), veh, s.lo, s.hi)
    end
    if got == nil then
        log(m.name .. ": " .. why)
    end
    layout, state, stale = got, why, false
    repin = true
end

function Car.setup(o: { log: (string) -> (), camera: () -> { string }?, turn: { [string]: number } })
    log, camera_models, model_turn = o.log, o.camera, o.turn
    other_side = vise.storage.get("car_left") == true
    choose(vise.storage.get("car_mount"))
end

-- Every tick. ped: who is played, nil when there is nobody.
function Car.tick(dt: number, ped: string?)
    since += dt
    checked += dt
    local look = since >= 0.2
    if keep_wait ~= nil then
        keep_wait -= dt
        if (keep_wait :: number) <= 0 then
            keep_spot()
        end
    end
    if look then
        since = 0
        local veh = if ped ~= nil then ViseHelpers.current_vehicle(ped) else nil
        local seated = false
        if veh ~= nil then
            local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
            local ok_c, yes = call("VEHICLE::IS_THIS_MODEL_A_CAR", "u64->b", m)
            local ok_p, inn = call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false)
            seated = ok_p and inn == true
            if ok and ok_c and yes == true and seated and veh ~= car then
                take_off("another car")
                if keep_wait ~= nil then
                    keep_spot()
                end
                car, model, size, layout, stale, inside = veh, tostring(m), nil, nil, true, 0
                table.clear(bent)
                read_spot()
            end
        end
        inside = if seated and veh == car then inside + 0.2 else 0
        if car ~= nil then
            local ok, there = call("ENTITY::DOES_ENTITY_EXIST", "h->b", car)
            local far = not ok or there ~= true
            if not far and ped ~= nil and veh ~= car then
                local a, b = frame(car :: string), frame(ped)
                far = a ~= nil and b ~= nil and len(sub(a.o, b.o)) > FAR
            end
            if far then
                take_off("the car is gone")
                car, model, layout, size = nil, "", nil, nil
            end
        end
    end
    local wanted = mount ~= nil and car ~= nil and ped ~= nil and camera_models() ~= nil
    if not wanted then
        for _, w in wears do
            rest(w, dt)
        end
        state = if mount == nil then "Off" else "Get in a car"
        return
    end
    local veh = car :: string
    if look then
        local ok, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", veh)
        local still = ok and type(speed) == "number" and speed < STILL
        if stale and still and (layout ~= nil or inside >= 1) then
            measure(veh, ped :: string)
        end
        if still and checked >= 1 and not repin then
            checked = 0
            check(veh)
        end
        for _, name in PIECES do -- a model can be ready later than the game
            local ok_v, there = call("STREAMING::IS_MODEL_VALID", "u64->b", vise.mm3_64("bikelife_gopro_" .. name))
            no_piece[name] = not (ok_v and there == true)
        end
    end
    local used: { [string]: boolean } = {}
    local missing = false
    if layout ~= nil then
        for _, p in layout :: { Place } do
            missing = missing or no_piece[p.piece] == true
        end
        for i, p in if missing then {} else layout :: { Place } do -- a camera without its mount would hang in the air
            used[p.piece] = true
            local w = wear(p, i)
            w:update(dt, true, veh)
            if w:is_worn() then
                if repin then
                    w:pin_at(pin_of(p))
                end
                w:show(true)
            end
        end
        repin = false
    end
    for name, w in wears do
        if not used[name] then
            rest(w, dt)
        end
    end
    if missing then
        once("missing", "the mounts' own models aren't there, see install.log")
        state = "Models missing"
    elseif layout ~= nil then
        state = "on"
    elseif stale then
        state = "Stop the car"
    end
end

function Car.remove(reason: string)
    if keep_wait ~= nil then
        keep_spot()
    end
    take_off(reason)
end

------------------------------------------------------------------------------
-- THE MENU
------------------------------------------------------------------------------
function Car.rows(): { any }
    local m = mount
    local rows: { any } = {
        { id = "car_mount", label = "Mount", value = if m == nil then "Off" else m.name, kind = "turn",
            help = if m == nil then "Left or right picks where the camera goes on your car." else m.help .. " It stays on when you get out." },
    }
    if m == nil then
        return rows
    end
    if m.id == "side" then
        table.insert(rows, { id = "car_left", label = "Which side", value = if other_side then "Left" else "Right", kind = "turn", help = "The side of the car it sits on." })
    end
    for _, mv in m.moves do
        local v = spot[mv[1]] - m.usual[mv[1]]
        table.insert(rows, { id = "car_move_" .. mv[1], label = mv[2], help = mv[6] .. " Hold left or right, with the car standing still.",
            value = if mv[4] == " cm" then string.format("%d cm", math.floor(v * 100 + 0.5)) else string.format("%d", v) .. mv[4],
            at = math.clamp(0.5 + v / mv[5] / 2, 0, 1), kind = "slide" })
    end
    table.insert(rows, { id = "car_usual", label = "Put it back", help = "Undoes all moving, for this mount on this kind of car.",
        value = if moved() then "Moved" else "Not moved", kind = if moved() then "press" else nil })
    -- last, so that nothing moves under the selector when it comes or goes
    if state ~= "on" then
        table.insert(rows, { id = "car_state", label = "Not on yet", value = string.upper(string.sub(state, 1, 1)) .. string.sub(state, 2),
            help = "It goes on in a car that stands still. Moving it can put it back on if it found no place." })
    end
    return rows
end

-- True if the row was one of these.
function Car.press(id: string, way: number): boolean
    if string.sub(id, 1, 4) ~= "car_" then
        return false
    end
    local m = mount
    if id == "car_mount" then
        local at = 0
        for i, k in MOUNTS do
            if k == m then
                at = i
            end
        end
        local new = MOUNTS[(at + way) % (#MOUNTS + 1)]
        choose(if new ~= nil then new.id else "")
        vise.storage.set("car_mount", if new ~= nil then new.id else "")
        log("mount: " .. (if new ~= nil then new.name else "off"))
    elseif m == nil then
        return true
    elseif id == "car_left" then
        other_side = not other_side
        vise.storage.set("car_left", other_side)
        stale = true
    elseif id == "car_usual" then
        spot = table.clone(m.usual)
        keep_wait, stale = 1, true
    else
        for _, mv in m.moves do
            if id == "car_move_" .. mv[1] then
                spot[mv[1]] = math.clamp(spot[mv[1]] + way * mv[3], m.usual[mv[1]] - mv[5], m.usual[mv[1]] + mv[5])
                keep_wait, stale = 1, true
            end
        end
    end
    return true
end

return Car
