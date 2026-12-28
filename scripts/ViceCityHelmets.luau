-- ViceCityHelmets 1.0.1 by DatSavageCactus: pick the helmet Jason and Lucia wear, each their own, on every bike
-- (VISE, GTA VI 1.0.2.1, offline story mode)
-- Copyright (c) 2026 DatSavageCactus. MIT License.
--
-- Only the game's own helmets. Wardrobe > Accessories gets a Helmets section: the one put on there is that character's
-- helmet until another is picked. It stays on, on foot and on bikes. Only the item wheel takes it off and puts it on:
-- Items, Headgear, where it stays while it is off. Picking the one with the check mark in the wardrobe takes it off too.
-- Inside Helmets there is a list per type, and a page for the GoPros when that mod is there: a list per camera, with the places
-- it can sit. GoPro.luau says which cameras there are and does what is picked.
-- With the Two Wheel Fury shop installed, Helmets only lists what that character got there, and the matte black sport helmet, which
-- both have from the start. Without the shop all of them are there.
-- ViceCityHelmets.asi does the parts a script can't: the wheel, the tiles, the lists inside Helmets and the check marks.
-- Auto Equip Helmet in the game's settings: this never touches it.
--
-- How the wheel shows it: Headgear lists the helmet that is on, or the one noted on the bike the character uses. So the note
-- is written on every bike, and on the character too: with the .asi the wheel reads it there when no bike has one. Nothing
-- is put in the inventory for it, so nothing of it is in a save. The wardrobe part gives each helmet a copy of its item,
-- since the game never unlocks most of the real ones.
-- Helmet hashes and names: Kerosene's wardrobe list (MIT, ACDevkit and contributors).

local MENU = false -- true: all helmets in a list on the Delete key, for testing

local FINAL = false -- the Final Chapter helmet: true brings it back, here and in TwoWheelFuryShop.luau

local ListMenu = require("list_menu_helpers")

local LIST_KEY = "DELETE"
local NEAR = 1.5 -- metres: a helmet put on and gone again within this was only tried on
local PACK = 0x44E21C90 -- the usual colour set
local NOTE = { J = 0x041D76C2, L = 0x0D0E13AA } -- joaat("vehiclehelmetmale"), joaat("vehiclehelmetfemale")
local NAME = { J = "Jason", L = "Lucia" }
local ACCESSORIES = 0x022D877B
local LIKE_SECTIONS = { 0x48C6D7C5, 0x2A8C895A, 0xDBE270F9, 0xD3AAD586 } -- hats, caps, watches, jewelry: the first one there is copied
local SECTION = vise.joaat("ViceCityHelmets")
local HEADWEAR = 0x54C8D2BE -- joaat("slotid_wardrobe_headwear_04"), where the wardrobe keeps helmets
local LINK = 0x77DB8413 -- an item that doesn't exist: asking about it is how this talks to ViceCityHelmets.asi
-- The lists inside Helmets, the names here and in the .asi are the same. In a list a helmet is called by its colour only.
local TYPES = { sport = "Sport", offroad = "Off-Road", open = "Open Face", half = "Half", final = "Final Chapter", skate = "Skate", bicycle = "Bicycle", gopros = "GoPros" }
local NOT_WARDROBE = 0x1B69504D -- helmets fit here too, but the wardrobe doesn't list this place (test 1 used it)

type Helmet = { item: number, kind: string, colour: string, copy: number, kit: number, pack: number, slots: { number }, bad: boolean, old: boolean }

local function helmets(list: { { any } }): { Helmet }
    local out: { Helmet } = {}
    for _, h in list do
        table.insert(out, { item = h[1], kind = h[2], colour = h[3], copy = vise.joaat(string.format("vicecityhelmets2_%08x", h[1])),
            kit = h[1], pack = PACK, slots = {}, bad = false, old = false })
    end
    return out
end

local LIST: { [string]: { Helmet } } = {
    J = helmets({
        { 0x79485834, "Sport", "Matte Black" }, { 0x5C471E32, "Sport", "Space Gray" }, { 0x0FBC8536, "Sport", "White" },
        { 0xDC20DCA0, "Off-Road", "Black 1" }, { 0xF6537F60, "Off-Road", "Black 2" },
        { 0xEA67792D, "Off-Road", "Iridescent Green & Gold" }, { 0x85D33006, "Off-Road", "Pearlescent White" },
        { 0x0A8E76B0, "Open Face", "Brown & Gold Striped" }, { 0xF76CD06D, "Open Face", "Iridescent Orange" },
        { 0xEF2BBFEB, "Open Face", "White & Red" },
        { 0x5E89C115, "Half", "Black & White Striped" }, { 0x28C5D58E, "Half", "Matte Black" }, { 0x0F59A2B6, "Half", "Matte Green" },
        { 0x247B4D11, "Final Chapter", "Black Fiberglass" },
        { 0xBDBCCAD3, "Skate", "Black" }, { 0x5F6C8E40, "Skate", "Gray Digital Camo" }, { 0x4DAEEAC5, "Skate", "Matte Brown" },
        { 0x17AF82E7, "Bicycle", "Gray & Lime Green" }, { 0x62BD9906, "Bicycle", "Iridescent Blue" }, { 0x950B7DA1, "Bicycle", "White & Black" },
    }),
    L = helmets({
        { 0x431EBB22, "Sport", "Matte Black" }, { 0x9E66F1B5, "Sport", "Space Gray" }, { 0x70B706D9, "Sport", "Dark Gray" },
        { 0x91305748, "Sport", "White" },
        { 0x588C7D01, "Off-Road", "Fluoro Green & Black" }, { 0x46F4D9D2, "Off-Road", "Iridescent Green & Gold" },
        { 0xE24D9085, "Off-Road", "White & Black" },
        { 0xEEB60A7A, "Open Face", "Brown & Gold Striped" }, { 0x1D08671E, "Open Face", "Iridescent Orange" },
        { 0x80BC2E88, "Open Face", "White & Red" },
        { 0xCA016058, "Half", "Black & White Striped" }, { 0xA1730F3C, "Half", "Matte Black" }, { 0xBCD8C607, "Half", "Matte Green" },
        { 0xC3A45326, "Final Chapter", "Black Fiberglass" },
        { 0xA2CEE74C, "Skate", "Black" }, { 0xCC2F3A0C, "Skate", "Leopard Print" }, { 0x855DAC36, "Skate", "Gloss White" },
        { 0x14CFC80D, "Bicycle", "Gray & Lime Green" }, { 0x385F0F2B, "Bicycle", "Iridescent Blue" }, { 0x0B8EB58B, "Bicycle", "White & Black" },
    }),
}

local GIVEN = { J = LIST.J[1], L = LIST.L[1] } -- what each has without the shop: matte black, sport

-- No GoPro and the GoPros' places on the helmet, as items for the wardrobe. They are made from a helmet, since that is what the wardrobe's
-- headwear place takes, but the .asi tells the wardrobe that there is nothing to put on. Never change what the items are called:
-- they are in saves.
local GOPROS: { [string]: { Helmet } } = { J = {}, L = {} }
local camera_names: { [string]: string } = {}
local function add_camera(id: string, name: string)
    camera_names["vicecityhelmets_gopro_" .. id] = name
    for who, list in LIST do
        for _, p in { { "off", "No GoPro" }, { "top", "Top" }, { "left", "Left side" }, { "right", "Right side" } } do
            local h = table.clone(list[1])
            h.kind, h.colour, h.slots, h.bad = "GoPro", p[2], {}, false
            h.copy = vise.joaat("vicecityhelmets2_gopro_" .. (if id == "hero" then "" else id .. "_") .. p[1] .. "_" .. string.lower(who))
            table.insert(GOPROS[who], h)
        end
    end
end

-- Not offered any more, but one may still be on somebody.
local FLIGHT = helmets({
    { 0xC117F097, "Flight", "Gloss Gray" }, { 0xF0904F87, "Flight", "Matte Green Star" }, { 0xD2FD9462, "Flight", "Gloss White" },
    { 0x76406B42, "Flight", "Gloss Gray" }, { 0x6503C8C9, "Flight", "Matte Green Star" }, { 0x8B1194E4, "Flight", "Gloss White" },
})
local ALL: { Helmet } = {}
local GONE: { [string]: boolean } = {} -- the ones FINAL leaves out, as they are remembered
if not FINAL then
    for _, list in LIST do
        for i = #list, 1, -1 do
            if list[i].kind == "Final Chapter" then
                local h = table.remove(list, i) :: Helmet
                GONE[string.format("0x%08X", h.item)] = true
                table.insert(FLIGHT, h)
            end
        end
    end
end
for _, h in FLIGHT do
    h.old = true
    table.insert(ALL, h)
end
for _, list in LIST do
    for _, h in list do
        table.insert(ALL, h)
    end
end

local function log(text: string)
    vise.log("ViceCityHelmets: " .. text)
end

local queue: { string } = {} -- long lists go out a few lines a tick: vise.log drops what goes over 16
local function log_later(text: string)
    table.insert(queue, text)
end
local function flush()
    for _ = 1, 4 do
        local text = table.remove(queue, 1)
        if text == nil then
            return
        end
        log(text)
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

local function words(text: string): buffer
    local b = buffer.create(#text + 1)
    buffer.writestring(b, 0, text)
    return b
end

local function say(text: string, ms: number)
    log(text)
    call("VISE::_SHOW_OBJECTIVE", "buf,i32->u32", words(text), ms)
end

local function hex(n: number): string
    return string.format("0x%08X", n)
end
local function signed(n: number): number
    return if n >= 0x80000000 then n - 0x100000000 else n
end
local function unsigned(n: any): number
    return if type(n) ~= "number" then 0 elseif n < 0 then n + 0x100000000 else n
end
local function title(h: Helmet): string
    return if h.kind == "GoPro" then h.colour else h.kind .. " Helmet, " .. h.colour
end

-- What the .asi knows and wants to know. 1: which helmet is on; hears of picks in the wardrobe. 3: sort the lists.
local gopro_mod = false -- the GoPro mod is there and talks to the .asi
local function link(what: number, copy: number): buffer?
    local b = buffer.create(0x40)
    buffer.writeu32(b, 0, copy)
    local ok, there = call("ITEMDATABASE::ITEMDATABASE_FILLOUT_ITEM_INFO", "u32,buf,i32->b", LINK, b, what)
    return if ok and there == true then b else nil
end

-- Asks the GoPro mod for its cameras, once, and tells the .asi of them.
local function find_cameras()
    if #GOPROS.J > 0 then
        return
    end
    local ok, list = pcall(function(): any
        return vise.exports.call("gopro.cameras")
    end)
    if not ok or type(list) ~= "table" or #list == 0 then
        list = { { id = "hero", name = "HERO" } }
    end
    for i, c in list do
        if i > 8 then
            break
        end
        add_camera(c.id, c.name)
        local b = buffer.create(0x40)
        buffer.writeu32(b, 0, i - 1)
        buffer.writeu32(b, 4, vise.joaat("vicecityhelmets_gopro_" .. c.id))
        for k = 1, 4 do
            buffer.writeu32(b, 4 + k * 4, GOPROS.J[(i - 1) * 4 + k].copy)
            buffer.writeu32(b, 20 + k * 4, GOPROS.L[(i - 1) * 4 + k].copy)
        end
        call("ITEMDATABASE::ITEMDATABASE_FILLOUT_ITEM_INFO", "u32,buf,i32->b", LINK, b, 4)
    end
    log("GoPro cameras: " .. tostring(math.min(#list, 8)))
end

-- What the wardrobe calls it: its colour, in the list of its type. With all of them in one list, the type too.
local has_types: boolean? = nil
local function label(h: Helmet): string
    if has_types == nil then
        local b = link(3, 0)
        has_types = b ~= nil and buffer.readu32(b, 24) == 1
    end
    return if has_types then h.colour else title(h)
end

-- The choice ------------------------------------------------------------------------------------------------------------

local function chosen(who: string): Helmet?
    local v = vise.storage.get("helmet_" .. who)
    if type(v) == "string" then
        for _, h in LIST[who] do
            if hex(h.item) == v then
                return h
            end
        end
    end
    return nil
end

-- What is being put on or taken off just now (h nil: only off). way: "" not begun, "outfit" the whole outfit with it is
-- loading, "look" that is on and should be seen soon, "task" the way through the game's helmet tasks.
type Job = { h: Helmet?, t: number, tries: number, off: number, put: boolean, way: string, goes: number }
local job: Job? = nil
local job_t = math.huge -- seconds since the last one ended
local off_t = math.huge -- seconds since this last asked the game to take one off, which can take a while
local function dress(h: Helmet?)
    job = { h = h, t = 0, tries = 0, off = 0, put = false, way = if h == nil then "task" else "", goes = 0 }
end

local function remember(who: string, h: Helmet?)
    vise.storage.set("helmet_" .. who, if h == nil then "" else hex(h.item))
end

-- What each character got at the shop. The shop itself says that it is there.
local shop_here = false
local function owns(who: string, h: Helmet): boolean
    local v = vise.storage.get("owned_" .. who)
    return h == GIVEN[who] or (type(v) == "string" and string.find(v, hex(h.item), 1, true) ~= nil)
end
local function get(who: string, h: Helmet)
    if not owns(who, h) then
        local v = vise.storage.get("owned_" .. who)
        vise.storage.set("owned_" .. who, (if type(v) == "string" and v ~= "" then v .. "," else "") .. hex(h.item))
        log(NAME[who] .. " got " .. title(h))
    end
end
-- Tells the .asi which of them the wardrobe leaves out. A type without any isn't listed either: that is the game's own rule.
local shown_text = ""
local function show_owned()
    local ok, there = pcall(vise.exports.has, "twfshop.here")
    shop_here = ok and there == true
    local text = ""
    for who, list in LIST do
        local n = 0
        for _, h in list do
            local hide = shop_here and not owns(who, h)
            local b = buffer.create(0x40)
            buffer.writeu32(b, 0, h.copy)
            buffer.writeu32(b, 4, if hide then 1 else 0)
            local ok_l, yes = call("ITEMDATABASE::ITEMDATABASE_FILLOUT_ITEM_INFO", "u32,buf,i32->b", LINK, b, 5)
            if not ok_l or yes ~= true then
                return
            end
            n += if hide then 0 else 1
        end
        text ..= string.format(", %s %d of %d", NAME[who], n, #list)
    end
    if text ~= shown_text then
        shown_text = text
        log("the wardrobe lists " .. (if shop_here then "what the shop sold" else "all, the shop isn't installed") .. text)
    end
end

-- What the game knows of a helmet: its clothes, colour set and the places it fits.
local clock = 0 -- seconds since the script started
local told: { [string]: number } = {} -- when to look again
local function look_up(who: string)
    if clock < (told[who] or 0) then
        return
    end
    told[who] = math.huge
    local missing, asleep, by_kit = 0, 0, {} :: { [number]: Helmet }
    for _, h in LIST[who] do
        local b = buffer.create(0x40)
        local ok, found = call("ITEMDATABASE::ITEMDATABASE_FILLOUT_ITEM_INFO", "u32,buf,i32->b", h.item, b, 0)
        if ok and found == true then
            local kind, kit, pack = buffer.readu32(b, 0x04), buffer.readu32(b, 0x18), buffer.readu32(b, 0x1C)
            if kit ~= 0 then
                h.kit = kit
            end
            if pack ~= 0 then
                h.pack = pack
            end
            if by_kit[h.kit] ~= nil then
                log_later(string.format("%s and %s share the clothes %08X: a bike can only give the first colour", title(by_kit[h.kit]), title(h), h.kit))
            else
                by_kit[h.kit] = h
            end
            local ok_n, n = call("ITEMDATABASE::_ITEMDATABASE_GET_FITS_SLOT_COUNT", "u32,u32->u32", kind, 0)
            for i = 0, math.min(if ok_n and type(n) == "number" then n else 0, 8) - 1 do
                local s = buffer.create(16)
                local ok_s, yes = call("ITEMDATABASE::_ITEMDATABASE_GET_FITS_SLOT_INFO", "u32,i32,buf,i32->b", kind, i, s, 0)
                if ok_s and yes == true and buffer.readu32(s, 0) ~= 0 then
                    table.insert(h.slots, buffer.readu32(s, 0))
                end
            end
            local slots = {}
            for _, s in h.slots do
                table.insert(slots, string.format("%08X", s))
            end
            local _, loaded = pcall(vise.native.call, "VISE::_STORE_KIT_LOADED", "u64->i32", hex(h.kit))
            if loaded == 0 then
                asleep += 1
            end
            log_later(string.format("%s %08X: type %08X, clothes %08X, colours %08X, fits %s, clothes there %s", title(h), h.item, kind, h.kit, h.pack,
                if #slots > 0 then table.concat(slots, " ") else "nowhere known", tostring(loaded)))
        else
            missing += 1
            log_later(string.format("%s %08X: the game doesn't know it", title(h), h.item))
        end
    end
    if missing == #LIST[who] then
        told[who] = clock + 20
    end
    log_later(string.format("%s: %d helmets, %d unknown to the game, %d with clothes not loaded now", NAME[who], #LIST[who], missing, asleep))
end

-- The wardrobe ----------------------------------------------------------------------------------------------------------

local STEPS = { "add", "name", "section", "like", "grant" }
type Setup = { step: number, at: number, wait: number, tries: number, done: boolean, reported: boolean, granted: number, first_bad: string?, gopros: boolean, from: number }
local setups: { [string]: Setup } = {}
local shut: string? = nil -- why the wardrobe part is off
local anchor: number? = nil -- a helmet already in the section

local function shut_down(why: string)
    shut = why
    log("the wardrobe part is off: " .. why)
    say("Helmets can't go in the wardrobe" .. (if MENU then ". Press " .. LIST_KEY .. " for the list instead" else ""), 8000)
end

-- One step for one helmet: "next", "later" or "stop".
local function add_step(step: string, who: string, s: Setup, h: Helmet): string
    if step == "add" then
        local ok, r = call("VISE::_ITEM_INFO_ADD", "u64,u64->i32", hex(h.copy), hex(h.item))
        if not ok then
            return "stop"
        end
        if r ~= 1 then
            if s.at == 1 and s.tries < 3 then
                return "later" -- the game may still be loading
            end
            h.bad = true
            s.first_bad = s.first_bad or string.format("%s: no copy (%s)", title(h), tostring(r))
        end
    elseif step == "name" then
        local ok, r = call("VISE::_ITEM_SET_NAME", "u64,buf->i32", hex(h.copy), words(label(h)))
        if ok and r ~= 1 then
            s.first_bad = s.first_bad or string.format("%s: no name (%s)", title(h), tostring(r))
        end
    elseif step == "like" then
        if h.copy == anchor or anchor == nil then
            return "next"
        end
        local ok, r = call("VISE::_ITEM_SET_ADD_LIKE", "u64,u64->i32", hex(h.copy), hex(anchor :: number))
        if not ok or r == -2 then
            return "stop"
        elseif r == -1 then
            return "later"
        end
    elseif step == "grant" then
        local tries: { number } = { HEADWEAR }
        for _, slot in h.slots do
            if slot ~= HEADWEAR and slot ~= NOT_WARDROBE then
                table.insert(tries, slot)
            end
        end
        local last: any = nil
        for _, slot in tries do
            local ok, r = call("VISE::_WARDROBE_GRANT_V", "u64,u64,u64,u64->i32", hex(h.copy), hex(slot), 1, hex(h.pack))
            last = r
            if not ok or r == -6 then
                return "stop"
            elseif r == -1 or r == -2 then
                return "later"
            elseif r == 0 or r == 1 then
                s.granted += 1
                if s.granted == 1 then
                    log(string.format("%s went in place %08X (%s)", title(h), slot, if r == 0 then "new" else "there already"))
                end
                return "next"
            end
        end
        h.bad = true
        s.first_bad = s.first_bad or string.format("%s: the wardrobe said %s", title(h), tostring(last))
    end
    return "next"
end

local function make_section(who: string): string
    local first: number? = nil
    for _, h in LIST[who] do
        if not h.bad then
            first = h.copy
            break
        end
    end
    if first == nil then
        return "stop"
    end
    call("VISE::_TEXT_SET", "u64,buf->i32", hex(SECTION), words("Helmets"))
    local made = 0
    for _, like in LIKE_SECTIONS do
        local ok, r = call("VISE::_ITEM_SET_ADD_SECTION", "u64,u64,u64,u64->i32", hex(ACCESSORIES), hex(SECTION), hex(like), hex(first :: number))
        if not ok or r == -2 then
            return "stop"
        elseif r == -1 then
            return "later"
        end
        if type(r) == "number" and r > 0 then
            made += r
            log(string.format("Helmets section made in %d list(s), like %08X", r, like))
        end
    end
    if made > 0 then
        anchor = first
        vise.storage.set("anchor", hex(first :: number))
    elseif anchor == nil then
        -- there already, from before this script was loaded again
        local v = vise.storage.get("anchor")
        anchor = (if type(v) == "string" then tonumber(string.sub(v, 3), 16) else nil) or first
        log("no new Helmets section: either it is there already or no list has Accessories")
    end
    return "next"
end

-- A list per type inside Helmets. Without the .asi all of them stay in one list.
local function sort_lists()
    for name, text in TYPES do
        call("VISE::_TEXT_SET", "u64,buf->i32", hex(vise.joaat("vicecityhelmets_" .. name)), words(text))
    end
    for key, text in camera_names do
        call("VISE::_TEXT_SET", "u64,buf->i32", hex(vise.joaat(key)), words(text))
    end
    local b = link(3, 0)
    if b == nil then
        log("one list for all helmets: ViceCityHelmets.asi doesn't answer")
    else
        log(string.format("lists per type: %d sorted, %d left alone, %d items, %d of them GoPros%s", buffer.readu32(b, 8), buffer.readu32(b, 12),
            buffer.readu32(b, 16), buffer.readu32(b, 20), if buffer.readu32(b, 24) == 0 then " (not on this game version)" else ""))
    end
end

-- A copy's own number in the inventory, the way scripts write it: VISE always gives it this one.
local function guid(h: Helmet): buffer
    local b = buffer.create(32)
    buffer.writeu32(b, 0, 0x80000000)
    buffer.writeu32(b, 8, 0x56495345)
    buffer.writeu32(b, 12, h.copy)
    return b
end

-- What the inventory has of the copies, for vise.log: the wardrobe only lists what sits in the right place.
local function report(ped: string, who: string)
    local ok_i, inv = call("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED", "h->i32", ped)
    if not ok_i or type(inv) ~= "number" or inv == -1 or inv == 0 then
        log("no inventory to check the wardrobe in")
        return
    end
    local right, there = 0, 0
    for i, h in LIST[who] do
        local out = buffer.create(0x80)
        local ok, found = call("INVENTORY::INVENTORY_GET_INVENTORY_ITEM", "i32,buf,buf,b->b", inv, guid(h), out, false)
        if ok and found == true then
            there += 1
            local slot = buffer.readu32(out, 0x24)
            if slot == HEADWEAR then
                right += 1
            end
            if i == 1 then
                log(string.format("%s in the inventory: place %08X, count %d, on %d, inside %08X %08X", title(h), slot, buffer.readu32(out, 0x30),
                    buffer.readu8(out, 0x28), buffer.readu32(out, 0x14), buffer.readu32(out, 0x20)))
            end
        end
    end
    log(string.format("%s: %d of %d helmets found in the inventory, %d in the headwear place", NAME[who], there, #LIST[who], right))
end

local function wardrobe(ped: string, who: string, dt: number)
    if shut ~= nil then
        return
    end
    local s = setups[who]
    if s == nil then
        s = { step = 1, at = 1, wait = 5, tries = 0, done = false, reported = false, granted = 0, first_bad = nil, gopros = false, from = 1 }
        setups[who] = s
    end
    s.wait -= dt
    if s.wait > 0 then
        return
    end
    local list = LIST[who]
    if s.gopros then
        list = table.clone(list)
        table.move(GOPROS[who], 1, #GOPROS[who], #list + 1, list)
    end
    if s.done then
        -- loading a save or switching character can take them out again
        s.wait = 3
        if not s.reported then
            s.reported = true
            report(ped, who)
        end
        for _, h in list do
            if not h.bad then
                local ok, has = pcall(vise.wardrobe.has, h.copy)
                if ok and has == false then
                    log("the helmets left " .. NAME[who] .. "'s wardrobe (a load?): putting them back")
                    s.step, s.at, s.from, s.done, s.reported, s.granted, s.tries = #STEPS, 1, 1, false, false, 0, 0
                end
                break
            end
        end
        if s.done and gopro_mod and not s.gopros then
            -- the GoPros go in after the helmets, once
            find_cameras()
            s.gopros, s.done, s.step, s.from, s.granted, s.tries, s.wait = true, false, 1, #LIST[who] + 1, 0, 0, 0
            s.at = s.from
        end
        return
    end
    look_up(who)
    for _ = 1, 4 do
        local step = STEPS[s.step]
        local r: string
        if step == "section" then
            r = if s.from == 1 then make_section(who) else "next"
            if r == "next" then
                s.step += 1
                s.at = s.from
            end
        else
            local h = list[s.at]
            if h == nil then
                s.step += 1
                s.at = s.from
                if s.step > #STEPS then
                    s.done = true
                    s.wait = 3
                    log(string.format("%s's wardrobe: %d of %d %s in%s", NAME[who], s.granted, #list - s.from + 1, if s.from == 1 then "helmets" else "GoPros",
                        if s.first_bad then "; first trouble: " .. s.first_bad else ""))
                    if s.granted == 0 and s.from == 1 then
                        shut_down("it took none of them")
                    end
                    sort_lists()
                    return
                end
                r = "next"
            else
                r = if h.bad then "next" else add_step(step, who, s, h)
                if r == "next" then
                    s.at += 1
                end
            end
        end
        if r == "stop" then
            shut_down("stopped at " .. step)
            return
        elseif r == "later" then
            s.tries += 1
            s.wait = if s.tries < 12 then 5 else 60
            if s.tries == 12 then
                log("the wardrobe is still not ready at " .. step .. "; trying once a minute")
            end
            return
        end
    end
end

-- Which helmet is on. The game's own question for this (is something of a category worn) looks at tags instead and says no
-- to every helmet, so this asks for the clothes themselves, two ways.
type Outfit = { c: number, req: string?, t: number }
local outfit: Outfit? = nil
local function drop_outfit()
    if outfit ~= nil then
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", outfit.c)
        outfit = nil
    end
end
-- A copy of everything on the character. The pieces are the ones in ALL. The copy has to be released.
local function copy_outfit(ped: string): (number?, { [number]: boolean })
    local on: { [number]: boolean } = {}
    local ok_c, c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if not ok_c or type(c) ~= "number" or c == -1 then
        return nil, on
    end
    local ok, copied = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, c)
    if not ok or copied ~= true then
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
        return nil, on
    end
    for i = 0, 255 do
        local ok_p, piece = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", c, i)
        local item = if ok_p and type(piece) == "string" then tonumber(string.sub(piece, -8), 16) else nil
        if item == nil or item == 0 then
            break
        end
        on[item] = true
    end
    return c, on
end
-- The same outfit with this helmet in the place of the one that is on. The game loads it, then it goes on in one go.
local function begin_outfit(ped: string, h: Helmet): boolean
    drop_outfit()
    local c, on = copy_outfit(ped)
    if c == nil then
        return false
    end
    outfit = { c = c, req = nil, t = 0 }
    for _, o in ALL do
        if on[o.kit] and o.kit ~= h.kit then
            on[o.kit] = false
            call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "i32,u32->b", c, o.kit)
        end
    end
    local ok, put = call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, string.format("0x%08X%08X", h.pack, h.kit))
    local ok_l, loading = false, nil
    if ok and put == true then
        ok_l, loading = call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", c)
    end
    if ok_l and loading == true then
        return true
    end
    log(string.format("%s can't go in the outfit (%s, %s)", title(h), tostring(put), tostring(loading)))
    drop_outfit()
    return false
end
-- "wait", "done" or "failed"
local function poll_outfit(ped: string, dt: number): string
    local o = outfit
    if o == nil then
        return "failed"
    end
    o.t += dt
    if o.req == nil then
        local ok, req = call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", o.c)
        o.req = if ok and type(req) == "string" then req else nil
    end
    local r = "wait"
    if o.req ~= nil then
        local ok, there = call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", o.req)
        if ok and there == true then
            r = if (call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", ped, o.req, false)) then "done" else "failed"
        end
    end
    if r == "wait" and o.t > 5 then
        log("the outfit with the helmet didn't load")
        r = "failed"
    end
    if r ~= "wait" then
        drop_outfit()
    end
    return r
end

local seen_by: string? = nil -- the way that has found one, nil until then
local function wearing(ped: string): Helmet?
    local c, on = copy_outfit(ped)
    if c ~= nil then
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
    end
    for _, h in ALL do
        local way = if on[h.kit] then "the outfit" else nil
        if way == nil and seen_by ~= "the outfit" then
            local ok, pack = call("PED::_GET_ITEMSLOT_KIT_FOR_PED", "h,u32->u32", ped, h.kit)
            way = if ok and unsigned(pack) ~= 0 then "the piece" else nil
        end
        if way ~= nil then
            if seen_by ~= way then
                seen_by = way
                log(string.format("%s is on (seen by %s)", title(h), way))
            end
            return h
        end
    end
    return nil
end
local function take_off(ped: string)
    call("TASK::TASK_POLICE", "h,b->b", ped, true) -- VISE's name for it is wrong: it takes the helmet off
end
-- Takes the pieces themselves off the head, for when the way above leaves one on. One that isn't on is no trouble.
local function strip(ped: string)
    for _, h in ALL do
        call("PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", ped, h.kit)
    end
end

-- The bikes -------------------------------------------------------------------------------------------------------------

local function valid(h: any): boolean
    return type(h) == "string" and vise.native.handle_valid(h)
end

local wheels: { [string]: boolean } = {}
local function two_wheels(veh: string): boolean
    local ok, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
    if not ok or model == nil then
        return false
    end
    local key = tostring(model)
    if wheels[key] == nil then
        local yes = false
        for _, name in { "VEHICLE::IS_THIS_MODEL_A_BIKE", "VEHICLE::IS_THIS_MODEL_A_BICYCLE", "VEHICLE::IS_THIS_MODEL_A_QUADBIKE" } do
            local ok_b, b = call(name, "u64->b", model)
            yes = yes or (ok_b and b == true)
        end
        wheels[key] = yes
    end
    return wheels[key]
end

local ours: { [string]: number } = {} -- vehicle and who -> what this wrote there

local function note(veh: string, who: string, riding: boolean)
    local h = chosen(who)
    local key, id = signed(NOTE[who]), veh .. who
    local ok_e, there = call("DECORATOR::DECOR_EXIST_ON", "h,i32->b", veh, key)
    if not ok_e then
        return
    end
    local now = 0
    if there == true then
        local _, v = call("DECORATOR::DECOR_GET_INT", "h,i32->i32", veh, key)
        now = unsigned(v)
    end
    if h == nil then
        if ours[id] ~= nil and now == ours[id] then
            call("DECORATOR::DECOR_REMOVE", "h,i32->b", veh, key)
            log("this bike gives its own helmet again")
        end
        ours[id] = nil
        return
    end
    if now == h.kit then
        ours[id] = h.kit
        return
    end
    if ours[id] == h.kit and warned["note" .. id] then
        return -- it didn't take: said once
    end
    call("DECORATOR::DECOR_SET_INT", "h,i32,i32->b", veh, key, signed(h.kit))
    local _, v = call("DECORATOR::DECOR_GET_INT", "h,i32->i32", veh, key)
    ours[id] = h.kit
    if unsigned(v) ~= h.kit then
        warned["note" .. id] = true
        log(string.format("the bike did not take the helmet %08X (it has %08X)", h.kit, unsigned(v)))
        return
    end
    log(string.format("%s: this bike gives %s now (had %08X)%s", NAME[who], title(h), now, if riding then ", already on it" else ""))
end

local function put_on(ped: string, h: Helmet): boolean
    local ok, r = call("TASK::_TASK_PED_REMOVE_HELMET", "h,b,b,i32,b->b", ped, true, true, signed(h.kit), true) -- it puts one on
    log(string.format("putting on %s: %s", title(h), if ok then tostring(r) else "the call failed"))
    return ok and r == true
end

-- Marks a helmet as worn in the inventory, the way the wardrobe does, so the game doesn't bring another one back later.
local function mark_worn(ped: string, who: string, h: Helmet?)
    local s = setups[who]
    local ok_i, inv = call("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED", "h->i32", ped)
    if s == nil or not s.done or shut ~= nil or not ok_i or type(inv) ~= "number" or inv == -1 or inv == 0 then
        return
    end
    for pass = 1, 2 do -- the others off first
        for _, o in LIST[who] do
            if not o.bad and (o == h) == (pass == 2) then
                local out = buffer.create(0x80)
                local ok, found = call("INVENTORY::INVENTORY_GET_INVENTORY_ITEM", "i32,buf,buf,b->b", inv, guid(o), out, false)
                if ok and found == true and (buffer.readu8(out, 0x28) ~= 0) ~= (pass == 2) then
                    call("INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID", "i32,buf,b,u32->i32", inv, guid(o), pass == 2, 0)
                end
            end
        end
    end
end

-- Works on the job until the helmet is on, or off.
local function work(ped: string, on: Helmet?, dt: number)
    local j = job
    off_t += dt
    if j == nil then
        job_t += dt
        return
    end
    job_t = 0
    j.t += dt
    if j.t < 0 then
        return
    end
    local h = j.h
    if on == h then
        job = nil
        drop_outfit()
        log(if h == nil then "the helmet is off" else title(h) .. " is on")
        return
    end
    if j.way == "outfit" then
        local r = poll_outfit(ped, dt)
        j.way = if r == "done" then "look" elseif r == "failed" then "" else j.way
        j.t = 0
        return
    elseif j.way == "look" then
        if j.t < 1.5 then
            return
        end
        log(title(h :: Helmet) .. " doesn't show")
        j.way = ""
    end
    if j.way == "" then
        j.goes += 1
        j.way = if j.goes < 3 and begin_outfit(ped, h :: Helmet) then "outfit" elseif j.goes < 3 then "" else "task"
        if j.way ~= "task" then
            return
        end
        log("trying the game's own way to put it on")
    end
    if on ~= nil and j.off < 4 then
        -- another one is on: that comes off first, then the new one goes on
        j.off += 1
        j.t = -0.3
        j.put = false
        if j.off == 1 then
            log(title(on) .. " comes off" .. (if h == nil then "" else " for " .. title(h)))
            off_t = 0
            take_off(ped)
        elseif j.off > 2 then
            log(title(on) .. " is still on: taking the piece off")
            strip(ped)
        end
    elseif on ~= nil then
        job = nil
        log(title(on) .. " doesn't come off")
    elseif h ~= nil and j.tries < 5 then
        j.tries += 1
        if put_on(ped, h) then
            j.put = true
            j.t = -2.5 -- it takes a moment to load
        elseif j.put then
            job = nil -- the game only refuses with one on already, so the last one took
            log(title(h) .. " should be on (the game takes no second one)")
        else
            -- refused, but no helmet seen: one the check can't see is on
            j.t = -0.4
            if j.tries == 1 then
                off_t = 0
                take_off(ped)
            else
                strip(ped)
            end
        end
    else
        job = nil
        log("no helmet came after five tries")
    end
end

local biking = false -- on or getting on something the game gives helmets for
local bike_t = math.huge -- seconds since that last changed
local wheel_t = math.huge -- seconds since the wheel's button was down

local function bikes(ped: string, who: string, dt: number)
    local ok, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    local ok_in, inside = call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false)
    local sitting = ok and valid(veh) and ok_in and inside == true
    if not sitting then
        ok, veh = call("PED::GET_VEHICLE_PED_IS_ENTERING", "h,b->h", ped, false)
    end
    local bike = ok and valid(veh) and two_wheels(veh)
    if bike then
        note(veh, who, sitting)
    end
    local now = bike and sitting
    bike_t += dt
    if now ~= biking then
        biking = now
        bike_t = 0
    end
end

-- What is on, followed: the wardrobe's picks, and what takes a helmet off ----------------------------------------------

type Try = { helmet: Helmet, before: Helmet?, x: number, y: number, z: number }
local try: Try? = nil -- put on just now, still at the same spot
local last: Helmet? = nil -- on at the last look
local maybe: Helmet? = nil -- seen once, counts when seen twice
local known = false -- last is known
local kept_t, kept_n = math.huge, 0 -- seconds since the shop put one on for good, and how often it was put back since
local off_pick = math.huge -- seconds since the wardrobe was asked to take the helmet off

local function follow(ped: string, who: string, on: Helmet?)
    if on ~= maybe then
        maybe = on
        return
    end
    local ok_p, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if not ok_p or type(x) ~= "number" then
        return
    end
    local t = try
    if t ~= nil and (x - t.x) ^ 2 + (y - t.y) ^ 2 + (z - t.z) ^ 2 > NEAR * NEAR then
        try, t = nil, nil
    end
    local was = last
    last = on
    if job ~= nil or job_t < 1 then
        known = true
        try = nil
        return -- our own doing
    end
    if not known then
        -- the first look at this character
        known = true
        if on ~= nil and GONE[hex(on.item)] then
            log(title(on) .. " isn't there any more: " .. title(GIVEN[who]) .. " instead")
            remember(who, GIVEN[who])
            dress(GIVEN[who])
        elseif on ~= nil and not on.old and chosen(who) == nil then
            remember(who, on)
            log(string.format("%s has %s on already: that is the choice", NAME[who], title(on)))
        end
        return
    end
    if on == was then
        return
    end
    local ok_s, scene = call("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
    local where = if ok_s and scene == true then "in a cutscene" elseif biking then "on a bike" else "on foot"
    if on ~= nil then
        local now = chosen(who)
        local how = if wheel_t < 3 then "with the wheel" else "not with the wheel"
        if on == now or on.old or where == "in a cutscene" then
            log(string.format("%s went on, %s, %s%s", title(on), where, how, if on == now then "" else ", not taken as the choice"))
            return
        end
        remember(who, on)
        try = { helmet = on, before = if t ~= nil then t.before else now, x = x, y = y, z = z }
        log(string.format("%s's helmet is now %s (put on %s, %s)", NAME[who], title(on), where, how))
    elseif was ~= nil then
        if wheel_t < 3 then
            try = nil
            log(string.format("%s taken off with the wheel, %s", title(was), where))
        elseif off_pick < 5 then
            try = nil
            log(string.format("%s taken off in the wardrobe", title(was)))
        elseif t ~= nil and not biking then
            try = nil
            remember(who, t.before)
            log(string.format("%s was only tried on: %s stays the choice", title(was), if t.before ~= nil then title(t.before) else "none"))
        elseif off_t < 5 and chosen(who) == was then
            log(title(was) .. " went off with the last one: putting it back")
            dress(was)
        elseif bike_t < 10 and where ~= "in a cutscene" then
            log(string.format("the game took %s off %.1f s after getting %s a bike: putting it back", title(was), bike_t, if biking then "on" else "off"))
            dress(was)
        elseif kept_t < 30 and kept_n < 2 and where == "on foot" and chosen(who) == was then
            kept_n += 1
            log(title(was) .. " from the shop came off by itself: putting it back")
            dress(was)
        else
            log(string.format("%s came off %s, not with the wheel (at %.0f %.0f %.0f): left off", title(was), where, x, y, z))
        end
    end
end

local function player(): (string?, string?)
    local ok, p = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok or not valid(p) then
        return nil, nil
    end
    local ok_c, c = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->i32", 0)
    local u = if ok_c then unsigned(c) else 0
    return p, if u == 0x072B3FF4 then "J" elseif u == 0xD058819F then "L" else nil
end

-- The wheel's Headgear slot -----------------------------------------------------------------------------------------------

-- The note on the character. The .asi writes the other character's note there when a helmet is picked in the wheel: that is
-- how this hears of it. The game should put the helmet on by itself then, and this does it when it hasn't after a moment.
local PICK_WAIT = 2.0 -- seconds
local pick_t = math.huge -- seconds since the wheel's last pick, math.huge when it is dealt with
local wheel_noted: { [string]: number } = {} -- character -> what this wrote

local function read_note(ped: string, who: string): number?
    local key = signed(NOTE[who])
    local ok, there = call("DECORATOR::DECOR_EXIST_ON", "h,i32->b", ped, key)
    if not ok or there ~= true then
        return nil
    end
    local _, v = call("DECORATOR::DECOR_GET_INT", "h,i32->i32", ped, key)
    return unsigned(v)
end

local function wheel_slot(ped: string, who: string)
    local other = if who == "J" then "L" else "J"
    if read_note(ped, other) ~= nil then
        call("DECORATOR::DECOR_REMOVE", "h,i32->b", ped, signed(NOTE[other]))
        pick_t = 0
        log("the wheel's Headgear was picked")
    end
    local h = chosen(who)
    local now, want = read_note(ped, who), if h ~= nil then h.kit else nil
    if now == want then
        return
    end
    if want == nil then
        call("DECORATOR::DECOR_REMOVE", "h,i32->b", ped, signed(NOTE[who]))
        log(NAME[who] .. "'s Headgear in the wheel is empty again")
        wheel_noted[who] = nil
        return
    end
    if now == nil and wheel_noted[who] == want and warned["wheel" .. who] then
        return -- it doesn't take: said once
    end
    call("DECORATOR::DECOR_SET_INT", "h,i32,i32->b", ped, signed(NOTE[who]), signed(want))
    if read_note(ped, who) ~= want then
        warned["wheel" .. who] = true
        log(NAME[who] .. " did not take the note for the wheel")
    elseif wheel_noted[who] ~= want then
        log(string.format("%s's Headgear in the wheel: %s", NAME[who], title(h :: Helmet)))
    end
    wheel_noted[who] = want
end

local function wheel_pick(who: string, on: Helmet?, dt: number)
    if pick_t == math.huge then
        return
    end
    pick_t += dt
    if on ~= nil then
        log(string.format("%s went on with the wheel, by the game itself, after %.1f s", title(on), pick_t))
        pick_t = math.huge
    elseif pick_t >= PICK_WAIT then
        pick_t = math.huge
        local h = chosen(who)
        if h ~= nil and job == nil then
            log("the game didn't put the wheel's helmet on: doing it")
            dress(h)
        end
    end
end

-- Picks in the wardrobe, as the .asi hears them. Putting one on is the game's work, and follow sees it. Picking the one with
-- the check takes it off: it stays the choice, so the wheel has it. The game should do that by itself too, this makes sure.
local OFF_WAIT = 1.5 -- seconds
local picks: number? = nil -- how many this has heard of
local off_wait: number? = nil
local function wardrobe_picks(on: Helmet?, dt: number)
    off_pick += dt
    local b = link(1, if on ~= nil and not on.old then on.copy else 0)
    if b == nil then
        gopro_mod = false
        return
    end
    gopro_mod = buffer.readu32(b, 24) == 1
    local n = buffer.readu32(b, 8)
    if picks ~= nil and n ~= picks then
        if buffer.readu32(b, 16) ~= 0 then
            off_wait, off_pick, try = OFF_WAIT, 0, nil
            log("the one with the check was picked in the wardrobe: it comes off")
        else
            off_wait, off_pick = nil, math.huge
        end
    end
    picks = n
    if off_wait ~= nil then
        off_wait -= dt
        if on == nil then
            off_wait = nil
        elseif (off_wait :: number) <= 0 then
            off_wait = nil
            if job == nil then
                log("the game left it on: taking it off")
                dress(nil)
            end
        end
    end
end

-- The list --------------------------------------------------------------------------------------------------------------

local open_kind: string? = nil
local rows: { any } = {}
local list_who = "J"

local function open_list(who: string, kind: string?)
    local texts: { string } = {}
    rows, open_kind, list_who = {}, kind, who
    local now = chosen(who)
    if kind == nil then
        for _, h in LIST[who] do
            if table.find(rows, h.kind) == nil then
                table.insert(rows, h.kind)
                table.insert(texts, h.kind .. " Helmets" .. (if now ~= nil and now.kind == h.kind then " (now)" else ""))
            end
        end
        table.insert(rows, false)
        table.insert(texts, "No helmet" .. (if now == nil then " (now)" else ""))
    else
        for _, h in LIST[who] do
            if h.kind == kind then
                table.insert(rows, h)
                table.insert(texts, h.colour .. (if now == h then " (now)" else ""))
            end
        end
    end
    local ok, why = ListMenu.open(texts)
    if not ok then
        say("The helmet list didn't open: " .. tostring(why), 5000)
    end
end

local function choose(who: string, h: Helmet?)
    remember(who, h)
    dress(h)
    say(if h == nil then NAME[who] .. " has no helmet now" else NAME[who] .. "'s helmet: " .. title(h), 4000)
end

local function list(who: string)
    local ok, hit = pcall(vise.input.just_pressed, LIST_KEY)
    if ok and hit == true then
        if ListMenu.is_open() then
            ListMenu.close()
        else
            open_list(who, nil)
        end
    end
    if ListMenu.is_open() and list_who ~= who then
        ListMenu.close()
    end
    local event, row = ListMenu.update()
    if event == "back" and open_kind ~= nil then
        open_list(who, nil)
    elseif event == "picked" and row ~= nil then
        local r = rows[row]
        if type(r) == "string" then
            open_list(who, r)
        elseif r == false then
            choose(who, nil)
        elseif r ~= nil then
            choose(who, r)
        end
    end
end

-- Every tick ------------------------------------------------------------------------------------------------------------

local who: string? = nil
local ped: string? = nil
local on: Helmet? = nil
local fast, slow, shows = 0.0, 0.0, 0.0

-- For the shop. Items are the game's own hashes, 0 is no helmet. These only note what is wanted: the tick does it.
local mark = false -- what is worn has to be marked in the inventory
local function find(item: any): Helmet?
    for _, h in if who ~= nil then LIST[who] else {} do
        if h.item == item then
            return h
        end
    end
    return nil
end
-- on: what is on the head now, 0 for nothing. going: what is being put on, nil when nothing is
vise.exports.provide("helmets.state", function(): any
    local j = job
    return { on = if on ~= nil then on.item else 0, going = if j == nil then nil elseif j.h ~= nil then j.h.item else 0 }
end)
vise.exports.provide("helmets.owns", function(item: number): boolean
    local h = find(item)
    return h ~= nil and who ~= nil and owns(who, h)
end)
-- Only to look at: it doesn't become the choice.
vise.exports.provide("helmets.try", function(item: number): boolean
    local h = find(item)
    if who == nil or (h == nil and item ~= 0) then
        return false
    end
    try = nil
    if job ~= nil or on ~= h then
        dress(h)
    end
    return true
end)
-- Got, chosen and put on.
vise.exports.provide("helmets.take", function(item: number): boolean
    local h = find(item)
    if who == nil or h == nil then
        return false
    end
    get(who, h)
    remember(who, h)
    try, kept_t, kept_n, mark, shows = nil, 0, 0, true, 0
    if (job ~= nil and (job :: Job).h ~= h) or (job == nil and on ~= h) then
        dress(h)
    end
    return true
end)

local function wheel_held(): boolean
    local ok, pad = pcall(vise.input.pad_is_down, "LB")
    local ok_k, key = pcall(vise.input.is_down, "TAB")
    return (ok and pad == true) or (ok_k and key == true)
end

vise.on_tick(function(dt: number)
    if dt <= 0 or not vise.native.available() then
        return
    end
    clock += dt
    flush()
    fast += dt
    slow += dt
    shows -= dt
    kept_t += dt
    if shows <= 0 then
        shows = 5
        show_owned()
    end
    wheel_t = if wheel_held() then 0 else wheel_t + dt
    if fast >= 0.1 then
        local p, w = player()
        if w ~= who then
            job, try, last, maybe, known, on, biking, bike_t = nil, nil, nil, nil, false, nil, false, math.huge
            slow, pick_t, off_wait, mark, kept_t = 0, math.huge, nil, false, math.huge
            drop_outfit()
            if w ~= nil then
                if GONE[tostring(vise.storage.get("helmet_" .. w))] then
                    remember(w, GIVEN[w])
                end
                local h = chosen(w)
                log(NAME[w] .. " is played, helmet: " .. (if h == nil then "none picked" else title(h)))
            end
        end
        ped, who = p, w
        if p ~= nil and w ~= nil then
            look_up(w)
            bikes(p, w, fast)
            wheel_slot(p, w)
            wardrobe_picks(on, fast)
        end
        fast = 0
    end
    if ped == nil or who == nil then
        if MENU and ListMenu.is_open() then
            ListMenu.close()
        end
        return
    end
    if MENU then
        list(who)
    end
    wardrobe(ped, who, dt)
    if slow >= 0.25 then
        on = wearing(ped)
        follow(ped, who, on)
        wheel_pick(who, on, slow)
        work(ped, on, slow)
        if mark and job == nil then
            mark = false
            if on ~= nil and on == chosen(who) then
                mark_worn(ped, who, on)
            end
        end
        slow = 0
    end
end)

vise.on_unload(function(reason: string)
    if reason ~= "shutdown" and vise.native.available() then
        pcall(drop_outfit)
    end
end)

log("1.0.1 ready")
