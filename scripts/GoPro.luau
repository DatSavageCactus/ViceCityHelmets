-- GoPro 0.6 by DatSavageCactus: an action camera on the rider's helmet
-- (VISE, GTA VI 1.0.2.1, offline story mode)
-- Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
--
-- A mod of its own. Its tab is in the Bike Life Vice menu (F1): buy it there, show it or put it away. Without
-- Bike Life Vice a camera you own keeps working, but there is nowhere to buy one.
-- It is part of the helmet: it comes on with one, whichever way you got it, and goes when the helmet goes. No keys, all in the tab.
-- It sits on top or on either side: picked in the wardrobe, Accessories > Helmets > GoPros > the camera, which ViceCityHelmets
-- makes. Picking the one with the check mark takes it off. When the wardrobe can't, the tab has that too. Where exactly it sits
-- is kept for each kind of helmet, mount and character.
-- While the helmet is off the camera stays on the head out of sight, so it is back in its place at once.
-- The car mounts (scripts/lib/gopro_car.luau) are switched off, see CARS below.
-- What you own is kept in the story save, with the money: load an older save and both are as they were.
-- Needs VISE 1.0.1's scripts/lib/body_prop.luau and vise_helpers.luau, our own lib/gopro_wear.luau and lib/gopro_car.luau, and vise-vfs for our own models. When ours
-- isn't there, the game's own small camera takes its place.

local BodyProp = require("body_prop")
local ViseHelpers = require("vise_helpers")
local Wear = require("gopro_wear")
local Car = require("gopro_car")

type Spot = { side: number, ahead: number, up: number, turn: number, tilt: number }

-- THE CAMERAS. A new one is a new line here, at the end: the wardrobe gets its page from this too, up to 8. Never change an id,
-- it is in saves. models: ours first, then what stands in for it.
-- pay: what its clips will be worth against the others. Nothing pays yet.
type Camera = { id: string, name: string, price: number, pay: number, models: { string }, help: string }
local STOCK = "prop_am_camera_action_01a"
local CAMERAS: { Camera } = {
    { id = "hero", name = "HERO", price = 400, pay = 1.0, models = { "bikelife_gopro_hero", STOCK },
        help = "A HERO camera for your helmet." },
}
-- The game's own small camera is modeled looking to the right. This is how far each model has to be turned to look ahead.
local MODEL_TURN: { [string]: number } = { [STOCK] = 90 }
-- WHAT IT SITS ON, the head. axes: which way right, ahead and up are for that bone (measured in game on Jason; the game's
-- people share one skeleton).
local MOUNT = {
    bone = "SKEL_Head", bone_id = 31086,
    axes = { { 0, 0.13996, 0.99016 }, { 0, 0.99016, -0.13996 }, { -1, 0, 0 } },
}
-- WHERE. spot: from the bone as the rider looks: right, ahead, up (metres), turn and tilt (degrees).
-- roll: which way its foot points: 0 down, 90 to the rider's left, -90 to the right.
-- Top is set by hand on the sport helmet. The sides are worked out from pictures of the same helmet.
type Place = { id: string, name: string, roll: number, spot: Spot, help: string }
local PLACES: { Place } = {
    { id = "top", name = "Top", roll = 0, spot = { side = 0, ahead = 0.06, up = 0.185, turn = 0, tilt = -20 }, help = "On top of the helmet." },
    { id = "left", name = "Left side", roll = -90, spot = { side = -0.112, ahead = 0.01, up = 0.1, turn = 0, tilt = 0 }, help = "On the left side of the helmet." },
    { id = "right", name = "Right side", roll = 90, spot = { side = 0.112, ahead = 0.01, up = 0.1, turn = 0, tilt = 0 }, help = "On the right side of the helmet." },
}
-- THE HELMETS. It only shows while one of these is worn: the clothes hashes of the game's own helmets, Jason's then Lucia's.
-- One kind has one shape in all its colours, so it has one spot.
type Kind = { id: string, name: string, wears: { number } }
local KINDS: { Kind } = {
    { id = "sport", name = "sport helmet", wears = { 0x79485834, 0x5C471E32, 0x0FBC8536, 0x431EBB22, 0x9E66F1B5, 0x70B706D9, 0x91305748 } },
    { id = "offroad", name = "off-road helmet", wears = { 0xDC20DCA0, 0xF6537F60, 0xEA67792D, 0x85D33006, 0x588C7D01, 0x46F4D9D2, 0xE24D9085 } },
    { id = "open", name = "open face helmet", wears = { 0x0A8E76B0, 0xF76CD06D, 0xEF2BBFEB, 0xEEB60A7A, 0x1D08671E, 0x80BC2E88 } },
    { id = "half", name = "half helmet", wears = { 0x5E89C115, 0x28C5D58E, 0x0F59A2B6, 0xCA016058, 0xA1730F3C, 0xBCD8C607 } },
    { id = "final", name = "Final Chapter helmet", wears = { 0x247B4D11, 0xC3A45326 } },
    { id = "flight", name = "flight helmet", wears = { 0xC117F097, 0xF0904F87, 0xD2FD9462, 0x76406B42, 0x6503C8C9, 0x8B1194E4 } },
    { id = "skate", name = "skate helmet", wears = { 0xBDBCCAD3, 0x5F6C8E40, 0x4DAEEAC5, 0xA2CEE74C, 0xCC2F3A0C, 0x855DAC36 } },
    { id = "bicycle", name = "bicycle helmet", wears = { 0x17AF82E7, 0x62BD9906, 0x950B7DA1, 0x14CFC80D, 0x385F0F2B, 0x0B8EB58B } },
}
-- FREE: everyone has every camera and BuckMe is never asked. false = it is bought, as before.
-- A free one is never written into the story save, so it can't be mistaken for one that was paid for.
local FREE = true
-- CARS: the car mounts need models of their own, which are not in the download.
local CARS = false
local LINK = 0x77DB8413 -- an item that doesn't exist: asking about it is how this talks to ViceCityHelmets.asi
local REACH = 0.3 -- never further from its usual spot than this, metres
local FIT = "2|rad|3|bone" -- how the game reads a pin, measured by body_prop on build 1.0.2.1
local SAVE_NAME = "BikeLife GoPro" -- in the story save. Never change it: what players bought is under it

local cam: any = nil -- the BodyProp of whoever is played now
local who: string? = nil -- their model
local place = PLACES[1] -- where on the helmet
local kind = KINDS[1] -- the helmet that is on, or was on last
local spot: Spot = table.clone(place.spot)
local ready = false -- it is on and may be put at its spot
local told_stuck = false
local ped: string? = nil
local helmet: Kind? = nil -- the kind that is worn, nil without one
local placed = 0 -- ticks since it was put at its spot
local helmet_since = 1.0
local since = 1.0
local worn: string? = nil -- the model it has on
local changes = 0 -- how often it went from the stand-in back to ours
local spot_wait: number? = nil -- when the spot is saved
local loose, looks, worst, repin = 0, 0, 0.0, 0.0

local function log(text: string)
    vise.log("GoPro: " .. text)
end

local helmet_kinds: { [number]: Kind } = {}
for _, k in KINDS do
    for _, item in k.wears do
        helmet_kinds[item] = k
    end
end

local warned: { [string]: boolean } = {}
local function call(name: string, sig: string, ...: any): (boolean, any, any, any)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok and not warned[name] then
        warned[name] = true
        log(name .. " failed: " .. tostring(a))
    end
    return ok, a, b, c
end

local function say(text: string, ms: number)
    log(text)
    local words = buffer.create(#text + 1)
    buffer.writestring(words, 0, text)
    call("VISE::_SHOW_OBJECTIVE", "buf,i32->u32", words, ms)
end

------------------------------------------------------------------------------
-- WHAT YOU OWN, in the story save
------------------------------------------------------------------------------
local story = { gen = -1, known = false, dirty = false }
local own: { [string]: boolean } = {}
local use = CAMERAS[1].id -- the camera that is on the helmet
local on = true

local function camera(id: string): Camera?
    for _, c in CAMERAS do
        if c.id == id then
            return c
        end
    end
    return nil
end

local function written(): string
    local list = {}
    for id in own do
        table.insert(list, id)
    end
    table.sort(list)
    return string.format("1|own=%s|use=%s|on=%d", table.concat(list, ","), use, if on then 1 else 0)
end

local function read_story(text: any)
    table.clear(own)
    use, on = CAMERAS[1].id, true
    if type(text) ~= "string" then
        return
    end
    for what, v in string.gmatch(text, "(%a+)=([^|]*)") do
        if what == "own" then
            for id in string.gmatch(v, "[^,]+") do
                own[id] = true -- one this version doesn't know stays in the save
            end
        elseif what == "use" and camera(v) ~= nil then
            use = v
        elseif what == "on" then
            on = v ~= "0"
        end
    end
end

-- Which story is being played: true when what is in own belongs to it. After a load it is read again.
local function look_at_story(): boolean
    local ok, gen, text, why = pcall((vise :: any).gameui.save_get, SAVE_NAME)
    if not ok or type(gen) ~= "number" then
        story.known = false
        return false
    end
    if gen ~= story.gen or (not story.known and why ~= "not_read") then
        story.gen, story.known, story.dirty = gen, why ~= "not_read", false
        read_story(text)
        log(string.format("story %d: %s", gen, if story.known then written() else "its save could not be read"))
    end
    return story.known
end

local function write_story(): boolean
    local ok, done = pcall((vise :: any).gameui.save_set, SAVE_NAME, story.gen, written())
    return ok and done == true
end

local function owned(): Camera?
    if FREE then
        return camera(use)
    end
    return if story.known and own[use] then camera(use) else nil
end

------------------------------------------------------------------------------
-- THE WARDROBE's GoPros list. The .asi of ViceCityHelmets hears what is picked there and shows the check mark.
------------------------------------------------------------------------------
local in_wardrobe = false -- it can be picked there, so the tab only has the moving
local told_wardrobe = false
local heard: number? = nil -- how many picks this knows of
local change_spot: (Place, Kind) -> ()
local new_camera = false -- another one was picked: it has to be made
-- Another camera and place, nil: off.
local function wear(id: string, to: Place?)
    on = to ~= nil
    if to ~= nil then
        if id ~= use then
            use, new_camera = id, true
        end
        change_spot(to, kind)
        vise.storage.set("helmet_place", place.id)
    end
    story.dirty = true
end
-- Where it is as one number: 1 to 3 the first camera's places, 4 to 6 the next one's. 0: off.
local function spot_number(): number
    for i, c in CAMERAS do
        if on and c.id == use then
            return (i - 1) * #PLACES + (table.find(PLACES, place) or 1)
        end
    end
    return 0
end
local function wardrobe()
    local b = buffer.create(0x40)
    buffer.writeu32(b, 0, heard or 0xFFFFFFFF)
    buffer.writeu32(b, 4, spot_number())
    local ok, there = call("ITEMDATABASE::ITEMDATABASE_FILLOUT_ITEM_INFO", "u32,buf,i32->b", LINK, b, 2)
    if not ok or there ~= true then
        in_wardrobe = false
        return
    end
    local n, to = buffer.readu32(b, 8), buffer.readu32(b, 12)
    if heard ~= nil and n ~= heard then
        local c = CAMERAS[(to - 1) // #PLACES + 1]
        if to == 0 then
            wear(use, nil)
        elseif c ~= nil and (FREE or own[c.id]) then
            wear(c.id, PLACES[(to - 1) % #PLACES + 1])
        elseif c ~= nil then
            say("Buy the " .. c.name .. " first: Bike Life Vice menu, GoPro", 5000)
        end
        log("picked in the wardrobe: " .. (if on then use .. ", " .. place.name else "off"))
    end
    heard = n
    -- There, and seen there at least once. A wardrobe that was left without ever showing it doesn't count: then the tab has it.
    if buffer.readu32(b, 20) == 1 and vise.storage.get("wardrobe_shows") ~= "1" then
        vise.storage.set("wardrobe_shows", "1")
        log("the wardrobe shows it")
    end
    local list = buffer.readu32(b, 16) == 1 and (vise.storage.get("wardrobe_shows") == "1" or buffer.readu32(b, 24) == 0)
    if list ~= in_wardrobe or not told_wardrobe then
        in_wardrobe, told_wardrobe = list, true
        log(if list then "it is picked in the wardrobe" elseif buffer.readu32(b, 16) == 1 then "the wardrobe was used and never showed it: the menu has the mounts" else "the wardrobe has no GoPros page (yet): the menu has the mounts")
    end
end

Car.setup({ log = log, turn = MODEL_TURN, camera = function(): { string }?
    local c = owned()
    return if c ~= nil then c.models else nil
end })

------------------------------------------------------------------------------
-- BUYING, with the money in BuckMe
------------------------------------------------------------------------------
local wanted: string? = nil -- bought on the next tick, not while the menu is being drawn
local owed: { gen: number, money: number }? = nil -- to be given back
local note, note_left = "", 0.0 -- what the menu says instead of the price for a moment

local function tell(text: string)
    note, note_left = text, 3
    log(text)
end

local function buy(id: string)
    local c = camera(id)
    if FREE or c == nil or own[id] or owed ~= nil then
        return
    end
    -- First see that the story takes what is bought. Only then the money.
    if not look_at_story() or own[id] or not write_story() then
        tell("Not now")
        return
    end
    local ok, took = call("VISE::_BANK_DEBIT", "i64->i64", c.price)
    took = if ok then tonumber(took) else nil
    if took == nil then
        tell("Not now")
    elseif took < 0 then
        tell("BuckMe is busy")
    elseif took == 0 then
        tell("Not enough")
    else
        local before = use
        own[id], use, on = true, id, true
        if write_story() then
            tell("Bought")
            log(string.format("%s for $%d", c.name, took))
        else
            own[id], use = nil :: any, before
            owed = { gen = story.gen, money = took }
            tell("Money back")
        end
    end
end

-- Gives the money back when a purchase couldn't be kept. A story loaded meanwhile has its own money.
local function pay_back()
    local o = owed
    if o == nil then
        return
    elseif not story.known or story.gen ~= o.gen then
        if story.known then
            owed = nil
        end
        return
    end
    local ok, gave = call("VISE::_BANK_CREDIT", "i64->i64", o.money)
    if not ok or (tonumber(gave) or -1) >= 0 then
        owed = nil
        log("gave back " .. tostring(gave))
    end
end

------------------------------------------------------------------------------
-- WHERE IT SITS
------------------------------------------------------------------------------
local function dot(a: any, b: any): number
    return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function mul(a: any, b: any): any
    local o = {}
    for r = 1, 3 do
        o[r] = {}
        for c = 1, 3 do
            o[r][c] = a[r][1] * b[1][c] + a[r][2] * b[2][c] + a[r][3] * b[3][c]
        end
    end
    return o
end
local function head_bone(p: string): number?
    local ok, n = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", p, vise.joaat(MOUNT.bone))
    if ok and type(n) == "number" and n > 0 then
        return n
    end
    ok, n = call("PED::GET_PED_BONE_INDEX", "h,i32->i32", p, MOUNT.bone_id)
    return if ok and type(n) == "number" and n > 0 then n else nil
end

-- Pins the camera at its spot on the head.
local function put()
    if cam == nil or not ready then
        return
    end
    local m, l = MOUNT.axes, { spot.side, spot.ahead, spot.up }
    -- on top: turned on its foot, then tipped. On a side: laid over, tipped around its foot, then turned
    local turn = mul(BodyProp._math.compose(if place.roll == 0 then { 3, 2, 1 } else { 1, 3, 2 }, { math.rad(spot.tilt), 0, math.rad(spot.turn) }), BodyProp._math.compose({ 1, 2, 3 }, { 0, math.rad(place.roll), 0 }))
    local own_turn = BodyProp._math.compose({ 3, 2, 1 }, { 0, 0, math.rad(MODEL_TURN[worn or ""] or 0) })
    cam:pin_at({ dot(m[1], l), dot(m[2], l), dot(m[3], l) }, mul(mul(m, turn), own_turn))
    repin, placed = 0, 0
end

local function spot_key(): string
    return string.format("spot_%s_%s_%s", place.id, kind.id, tostring(who))
end
local function moved(): boolean
    for what, v in spot :: any do
        if math.abs(v - (place.spot :: any)[what]) > 0.0001 then
            return true
        end
    end
    return false
end
-- The spot for this place, helmet and character: what was chosen in the menu, else the usual one.
local function read_spot()
    spot = table.clone(place.spot)
    local v = vise.storage.get(spot_key())
    if type(v) == "string" then
        local a, b, c, d, e = string.match(v, "^([%-%d%.]+)|([%-%d%.]+)|([%-%d%.]+)|([%-%d]+)|([%-%d]+)$")
        if a ~= nil then
            spot = { side = tonumber(a) :: number, ahead = tonumber(b) :: number, up = tonumber(c) :: number, turn = tonumber(d) :: number, tilt = tonumber(e) :: number }
        end
    end
end

local function keep_spot()
    spot_wait = nil
    if who == nil then
        return
    end
    -- one that isn't moved isn't kept, so a better usual spot later reaches it
    vise.storage.set(spot_key(), if moved() then string.format("%.3f|%.3f|%.3f|%d|%d", spot.side, spot.ahead, spot.up, spot.turn, spot.tilt) else "")
    log(string.format("spot for %s, %s, %s: right %.3f, ahead %.3f, up %.3f, turn %d, tilt %d", place.name, kind.name, tostring(who), spot.side, spot.ahead, spot.up, spot.turn, spot.tilt))
end

-- Another place or helmet: its own spot.
function change_spot(new_place: Place, new_kind: Kind)
    if new_place == place and new_kind == kind then
        return
    end
    if spot_wait ~= nil then
        keep_spot()
    end
    place, kind = new_place, new_kind
    read_spot()
    put()
end

-- How it held since the helmet came on, for the log.
local function helmet_off()
    if looks > 0 then
        log(string.format("helmet off: looked %d times, came loose %d times, most it was off its spot %.1f cm", looks, loose, worst * 100))
    end
    loose, looks, worst = 0, 0, 0
end

local function new_rider(p: string, model: string)
    if cam ~= nil then
        cam:remove("someone else is played")
    end
    worn = nil
    cam, who, ready, told_stuck = nil, nil, false, false
    local bone = head_bone(p)
    if bone == nil then
        if not warned.bone then
            warned.bone = true
            log("no head bone found, so no camera")
        end
        return
    end
    who = model
    read_spot()
    if vise.storage.get("body_prop_fit") == nil then
        vise.storage.set("body_prop_fit", FIT)
    end
    local key = "head_" .. model
    local new = Wear.new({
        models = (owned() or CAMERAS[1]).models,
        height = 0.56, -- where it is asked for, before it's pinned
        bone = bone,
        place_key = key,
        log = log,
        on_worn = function(name: string)
            ready, worn = false, name
        end,
    })
    -- Its place on the bone is known, so nobody has to stand still for body_prop to look for it.
    local a = MOUNT.axes
    vise.storage.set(key, string.format("%s|%d|%s|0|0|0|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f", model, bone, new.sig,
        a[1][1], a[1][2], a[1][3], a[2][1], a[2][2], a[2][3], a[3][1], a[3][2], a[3][3]))
    cam = new
    log(string.format("rider %s, head bone %d", model, bone))
end

-- The kind of helmet that is on, nil without one. The game's own question for this looks at tags and says no to every helmet, so
-- this copies what is worn and looks for a helmet in it, as ViceCityHelmets does.
local function helmet_on(p: string): Kind?
    local ok_c, c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if not ok_c or type(c) ~= "number" or c == -1 then
        return nil
    end
    local found: Kind? = nil
    local ok, copied = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", p, c)
    for i = 0, if ok and copied == true then 255 else -1 do
        local ok_p, piece = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", c, i)
        local item = if ok_p and type(piece) == "string" then tonumber(string.sub(piece, -8), 16) else nil
        if item == nil or item == 0 then
            break
        end
        found = helmet_kinds[item]
        if found ~= nil then
            break
        end
    end
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
    return found
end

-- Does it stay where it was put? Looked at five times a second.
local function check(p: string)
    if cam == nil or not ready or cam.obj == nil or cam.off_b == nil or repin < 0.3 or not cam:exists(cam.obj) then
        return
    end
    if not cam:attached(cam.obj, p) then
        loose += 1
        log("it came loose: pinning it again")
        put()
        return
    end
    local ok, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", p, cam.bone)
    local ok_c, a, b, c = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", cam.obj, 0, 0, 0)
    if ok and ok_c and type(x) == "number" and type(a) == "number" then
        looks += 1
        local d = { a - x, b - y, c - z }
        worst = math.max(worst, math.abs(math.sqrt(dot(d, d)) - math.sqrt(dot(cam.off_b, cam.off_b))))
    end
end

-- Moves it from the menu: which number, and which way.
local MOVES: { { any } } = {
    { "side", "Left or right", 0.005, " cm" },
    { "ahead", "Back or forward", 0.005, " cm" },
    { "up", "Down or up", 0.005, " cm" },
    { "turn", "Turn", 5, "\u{B0}" },
    { "tilt", "Tilt", 5, "\u{B0}" },
}
local function range(what: string): number
    return if what == "turn" then 180 elseif what == "tilt" then 45 else REACH
end
local function move(what: string, way: number)
    for _, m in MOVES do
        if m[1] == what then
            local usual = (place.spot :: any)[what]
            local v = (spot :: any)[what] + way * m[3]
            ;(spot :: any)[what] = math.clamp(v, usual - range(what), usual + range(what))
            spot_wait = 1
        end
    end
end

------------------------------------------------------------------------------
-- THE TAB in the Bike Life Vice menu. It asks for these rows while it is open, and says which one was pressed.
-- kind: "press" is pressed twice, "turn" goes left and right, "slide" too and can be held (at: 0 to 1), none only says something.
------------------------------------------------------------------------------
local told_open = false
local page = "helmet" -- which of the two is being set up
vise.exports.provide("gopro.tab", function(): any
    local rows: { any } = {}
    if not told_open then
        told_open = true
        log("its row is in the menu")
    end
    for _, k in if FREE then {} else CAMERAS do
        local has = story.known and own[k.id] == true
        table.insert(rows, {
            id = "buy_" .. k.id, label = k.name .. " camera",
            help = if has then "Yours. It's on whenever you wear a helmet, and on your car with a mount." else k.help .. " Paid from BuckMe. Quit without saving and it's undone, money too.",
            value = if note_left > 0 then note elseif wanted == k.id then "Buying" elseif not story.known then "Not now" elseif has then "Yours" else "$" .. k.price,
            kind = if has or not story.known then nil else "press",
        })
    end
    if CARS and owned() ~= nil then
        table.insert(rows, { id = "page", label = "Set up", help = "Left or right: the camera on your helmet, or the one on your car.",
            value = if page == "car" then "Car" else "Helmet", kind = "turn" })
    end
    if owned() ~= nil and page == "car" then
        for _, r in Car.rows() do
            table.insert(rows, r)
        end
    elseif owned() ~= nil then
        if in_wardrobe then
            table.insert(rows, { id = "where", label = "On your helmet", value = if on then place.name else "Nothing",
                help = "Pick it in the wardrobe: Accessories, Helmets, GoPros, then the camera. Here you move the one you picked." })
        end
        if not in_wardrobe then
            if #CAMERAS > 1 then
                table.insert(rows, { id = "camera", label = "Camera", value = (owned() :: Camera).name, kind = "turn", help = "Left or right picks another." })
            end
            table.insert(rows, { id = "on", label = "Wear the GoPro", kind = "turn",
                help = if not on then "It's in your pocket. Left or right puts it on." elseif helmet == nil then "It comes on with your next helmet. Left or right removes it." else "Left or right removes it from your helmet.",
                value = if not on then "Removed" elseif helmet == nil then "No helmet on" else "Worn" })
            table.insert(rows, { id = "place", label = "Mount", value = place.name, kind = "turn", help = place.help .. " Left or right picks another." })
        end
        for _, m in MOVES do
            local what = m[1]
            local v = (spot :: any)[what] - (place.spot :: any)[what]
            table.insert(rows, { id = "move_" .. what, label = m[2], help = "Moves the camera. Hold left or right. Kept for this mount on your " .. kind.name .. " only.",
                value = if m[4] == " cm" then string.format("%.1f cm", v * 100 + 0.0001) else string.format("%d", v) .. m[4],
                at = math.clamp(0.5 + v / range(what) / 2, 0, 1), kind = "slide" })
        end
        table.insert(rows, { id = "usual", label = "Put it back", help = "Undoes the moving, for this mount on your " .. kind.name .. " only.",
            value = if moved() then "Moved" else "Not moved", kind = if moved() then "press" else nil })
    end
    if FREE then
        table.insert(rows, { id = "free", label = CAMERAS[1].name .. " camera", value = "Free",
            help = "Yours for now, nothing to buy. It's on whenever you wear a helmet." })
    end
    return { label = "GoPro", title = "GoPro", help = (if FREE then "Set up the " else "Buy and set up the ") .. CAMERAS[1].name .. " camera for your helmet.", rows = rows }
end)
local put_now = false
local pressed = "" -- the last one, for the log
vise.exports.provide("gopro.press", function(id: string, way: number?)
    if pressed ~= id then
        pressed = id
        log("pressed " .. id)
    end
    if string.sub(id, 1, 4) == "buy_" then
        if wanted == nil and note_left <= 0 then
            wanted = string.sub(id, 5)
        end
    elseif owned() == nil then
        return
    elseif id == "page" and CARS then
        page = if page == "car" then "helmet" else "car"
    elseif Car.press(id, if way == -1 then -1 else 1) then
        return
    elseif id == "on" then
        on = not on
        story.dirty = true
    elseif id == "camera" then
        local at = 1
        for i, c in CAMERAS do
            at = if c.id == use then i else at
        end
        for _ = 1, #CAMERAS do
            at = (at - 1 + (if way == -1 then -1 else 1)) % #CAMERAS + 1
            if FREE or own[CAMERAS[at].id] then
                break
            end
        end
        if CAMERAS[at].id ~= use then
            use, new_camera, story.dirty = CAMERAS[at].id, true, true
        end
    elseif id == "usual" then
        spot = table.clone(place.spot)
        spot_wait, put_now = 1, true
    elseif id == "place" then
        local at = table.find(PLACES, place) or 1
        change_spot(PLACES[(at - 1 + (if way == -1 then -1 else 1)) % #PLACES + 1], kind)
        vise.storage.set("helmet_place", place.id)
        log("mount: " .. place.name)
    elseif string.sub(id, 1, 5) == "move_" then
        move(string.sub(id, 6), if way == -1 then -1 else 1)
        put_now = true
    end
end)

-- For other scripts. cameras: what the wardrobe makes its pages from. get and wear: "top", "left", "right" or "off".
vise.exports.provide("gopro.cameras", function(): any
    local list = {}
    for _, c in CAMERAS do
        table.insert(list, { id = c.id, name = c.name })
    end
    return list
end)
vise.exports.provide("gopro.get", function(): string
    return if on and owned() ~= nil then place.id else "off"
end)
vise.exports.provide("gopro.wear", function(id: string): boolean
    if owned() == nil then
        return false
    elseif id == "off" then
        wear(use, nil)
        return true
    end
    for _, p in PLACES do
        if p.id == id then
            wear(use, p)
            return true
        end
    end
    return false
end)

vise.on_tick(function(dt: number)
    if dt <= 0 or not vise.native.available() then
        return
    end
    since += dt
    repin += dt
    note_left = math.max(0, note_left - dt)
    local look = since >= 0.2
    if look then
        since = 0
        look_at_story()
        pay_back()
        if story.dirty and story.known and write_story() then
            story.dirty = false
        end
        ped = ViseHelpers.player_ped()
        if ped ~= nil then
            local ok, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
            if ok and model ~= nil and tostring(model) ~= who then
                if spot_wait ~= nil then
                    keep_spot()
                end
                new_rider(ped, tostring(model))
            end
        end
    end
    -- ten times a second, so it comes and goes with the helmet
    helmet_since += dt
    if helmet_since >= 0.1 then
        helmet_since = 0
        if owned() ~= nil then
            wardrobe()
        end
        local p = if on then ViseHelpers.player_ped() else nil
        local now = if p ~= nil and p == ped then helmet_on(p) else nil
        if now ~= helmet then
            log("helmet: " .. (if now ~= nil then now.name elseif on then "none" else "not looking, the GoPro is put away"))
            if now == nil then
                helmet_off()
            else
                change_spot(place, now)
            end
            helmet = now
        end
    end
    if wanted ~= nil then
        buy(wanted :: string)
        wanted = nil
    end
    if spot_wait ~= nil then
        spot_wait -= dt
        if (spot_wait :: number) <= 0 then
            keep_spot()
        end
    end
    Car.tick(dt, ped)
    -- Ours can be ready later than the stand-in was asked for: change over while it is out of sight.
    local mine = owned()
    if new_camera and ped ~= nil and who ~= nil then
        new_camera, changes = false, 0
        new_rider(ped, who)
    end
    if look and worn == STOCK and changes < 2 and mine ~= nil and mine.models[1] ~= STOCK and helmet == nil and cam ~= nil then
        local ok, there = call("STREAMING::IS_MODEL_VALID", "u64->b", vise.mm3_64(mine.models[1]))
        if ok and there == true and ped ~= nil and who ~= nil then
            changes += 1
            new_rider(ped, who)
        end
    end
    if cam == nil then
        return
    end
    cam:update(dt, mine ~= nil and on and ped ~= nil, ped)
    if not cam:is_worn() then
        ready = false
        if cam.stage == "given_up" and not told_stuck then
            told_stuck = true
            say("GoPro: the camera didn't come, see vise.log", 6000)
        end
        return
    end
    if not ready or put_now then
        ready, put_now = true, false
        put()
    end
    -- the pin takes a moment: seen once it holds
    placed += 1
    cam:show(helmet ~= nil and (cam.shown or placed > 2))
    if look and ped ~= nil and helmet ~= nil then
        check(ped)
    end
end)

vise.on_unload(function(reason: string)
    if vise.native.available() then
        if cam ~= nil then
            cam:remove(reason)
        end
        Car.remove(reason)
    end
end)

for _, p in PLACES do
    if p.id == vise.storage.get("helmet_place") then
        place = p
    end
end

log("GoPro 0.6 ready" .. if FREE then ", the camera is free" else "")
