-- The GoPro mod's way to wear a piece (scripts/lib/gopro_wear.luau), by DatSavageCactus. (VISE, GTA VI 1.0.2.1, offline story mode)
-- Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
--
-- VISE's body_prop, with two things added:
-- 1. It gets the very object it asked for. body_prop looks for a new object within 10 cm of where it was asked for. Ours
--    can fall further than that before it is found: then another one was asked for, and the first stayed on the ground.
-- 2. A piece is out of sight from the moment it comes until it is in its place, and before it is deleted. w:show(true) shows it.

local BodyProp = require("body_prop")
local Prop = getmetatable(BodyProp.new({ models = { "none" }, storage_key = "body_prop_fit" }) :: any).__index

local Wear = {}
local CREATE = "VISE::_CREATE_OBJECT"
local ASKED_S = 300 -- a request that never ends is forgotten after this, as in body_prop
local PENDING, READY = 1, 2

function Wear.new(o: any): any
    local w = BodyProp.new(o) :: any
    local new_id: number? = nil -- of the request that was just made
    local refused = 0
    w.shown = true

    local function see(self: any, h: string, yes: boolean)
        self:call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, yes)
    end
    -- What became of a request: the object, or whether it is still open.
    local function ask(self: any, e: any): (string?, boolean)
        local ok, state, h = self:call("VISE::_CREATE_RESULT", "u32->i32,h", e.id)
        if ok and state == PENDING and self.clock - e.t < ASKED_S then
            return nil, true
        end
        self:call("VISE::_CREATE_RELEASE", "u32->", e.id)
        return if ok and state == READY and type(h) == "string" and self:exists(h) then h else nil, false
    end
    -- body_prop has just written the newest request down: put its number with it.
    local function number_it(self: any)
        local e = self.asked[#self.asked]
        if new_id ~= nil and e ~= nil then
            e.id = new_id
        end
        new_id = nil
    end

    function w.call(self: any, name: string, sig: string, ...: any): (boolean, any, any, any)
        if name == CREATE and refused < 3 then
            local ok, id = pcall(vise.native.call, "VISE::_CREATE_OBJECT_TRACKED", "u64,v3,b->u32", ...)
            if ok and type(id) == "number" and id ~= 0 then
                new_id, refused = id, 0
                return true, 1, nil, nil
            end
            refused = if ok then refused + 1 else 3 -- a VISE without it, or one that won't: the old way from now on
            if refused < 3 then
                return true, 0, nil, nil
            end
            self.say("objects can't be followed here, looking for them instead")
        end
        return Prop.call(self, name, sig, ...)
    end

    function w.update(self: any, dt: number, want: boolean, ped: string?)
        if not want and self.obj == nil and #self.asked == 0 and self.stage == "spawning" then
            self.stage = "none" -- what it waited for came and went: the next one is asked for without a wait
        end
        for _, e in self.asked do -- out of sight as soon as it is there, body_prop takes it a little later
            if e.id ~= nil and not e.hidden then
                local ok, state, h = self:call("VISE::_CREATE_RESULT", "u32->i32,h", e.id)
                if ok and state == READY and type(h) == "string" and self:exists(h) then
                    see(self, h, false)
                    e.hidden = true
                end
            end
        end
        Prop.update(self, dt, want, ped)
        number_it(self)
    end

    function w.find_asked(self: any): (string?, string?)
        for i = #self.asked, 1, -1 do
            local e = self.asked[i]
            if e.id ~= nil then
                local h, open = ask(self, e)
                if not open then
                    table.remove(self.asked, i)
                end
                if h ~= nil then
                    return h, e.model
                end
            end
        end
        for _, e in self.asked do
            if e.id ~= nil then
                return nil, nil -- one is on its way
            end
        end
        return Prop.find_asked(self)
    end

    -- One that comes when none is wanted, or after another, goes at once.
    function w.sweep(self: any)
        if self.obj ~= nil and not self:exists(self.obj) then
            return
        end
        local plain, followed = {}, {}
        for _, e in self.asked do
            if e.id == nil then
                table.insert(plain, e)
            else
                local h, open = ask(self, e)
                if open then
                    table.insert(followed, e)
                elseif h ~= nil and h ~= self.obj then
                    self:drop(h)
                    self.say("one came late: deleted it")
                end
            end
        end
        self.asked = plain
        Prop.sweep(self)
        for _, e in followed do
            table.insert(self.asked, e)
        end
    end

    function w.take(self: any, h: string, model: string?)
        see(self, h, false)
        self.shown = false
        Prop.take(self, h, model)
    end

    function w.drop(self: any, h: string)
        if self:exists(h) then
            see(self, h, false)
        end
        Prop.drop(self, h)
    end

    function w.remove(self: any, reason: any?)
        if reason ~= "shutdown" then
            self:sweep()
        end
        Prop.remove(self, reason)
    end

    -- Only once it is in place. Call it every tick: leaving a wardrobe, the game shows again what the character has on them,
    -- so one that is to stay out of sight is looked at each time.
    local came_back = 0
    function w.show(self: any, yes: boolean)
        if self.obj == nil or not self:is_worn() then
            return
        end
        if self.shown ~= yes then
            see(self, self.obj, yes)
            self.shown = yes
        elseif not yes then
            local ok, there = self:call("ENTITY::IS_ENTITY_VISIBLE", "h->b", self.obj)
            if not ok or there ~= false then
                see(self, self.obj, false)
                came_back += 1
                if ok and came_back <= 5 then
                    self.say("the game showed it again: hidden")
                end
            end
        end
    end
    return w
end

return Wear
