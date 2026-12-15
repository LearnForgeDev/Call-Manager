local focus, recorder = "focus@auth.meet", "recorder@hidden.meet"
local options = { admins = focus, muc_password_whitelist = recorder }
local pre_join

package.loaded["util.jid"] = { bare = function(jid) return jid:match("^[^/]+") end }
package.loaded["util.stanza"] = {
    error_reply = function(stanza, kind, condition)
        assert(kind == "cancel" and condition == "not-allowed")
        return stanza
    end
}

prosody = { full_sessions = {} }
module = {}
function module:require(name)
    assert(name == "util")
    return { is_healthcheck_room = function(jid) return jid == "__jicofo-health-check@muc" end }
end
function module:get_option_set(name)
    local service = assert(options[name])
    return { contains = function(_, jid) return jid == service end }
end
function module:hook(name, callback, priority)
    assert(name == "muc-occupant-pre-join" and priority == 90)
    pre_join = callback
end

dofile("prosody/mod_learnforge_teacher.lua")

local function signed(moderator)
    return { auth_token = "jwt", jitsi_meet_context_user = { moderator = moderator } }
end

local occupants = {}
local room = { jid = "lesson@muc", each_occupant = function() return pairs(occupants) end }
local function occupy(jid, devices)
    local sessions = {}
    for device, session in pairs(devices) do
        local full = jid .. "/" .. device
        prosody.full_sessions[full] = session
        sessions[full] = {}
    end
    occupants[jid] = { bare_jid = jid, each_session = function() return pairs(sessions) end }
end

local function check(label, jid, origin, allowed, target)
    local stanza = { attr = { from = jid .. "/web" } }
    local reply
    origin.send = function(value) reply = value end
    local result = pre_join({ origin = origin, stanza = stanza, room = target or room })
    if allowed then
        assert(result == nil and reply == nil, label)
    else
        assert(result == true and reply == stanza, label)
    end
end

check("empty room", "student@meet", signed("false"), false)
check("focus", focus, {}, true)
check("recorder", recorder, {}, true)
check("health check", "probe@meet", {}, true, { jid = "__jicofo-health-check@muc" })
occupy(focus, { web = signed(true) })
occupy(recorder, { web = signed("true") })
check("services only", "student@meet", signed(false), false)
check("teacher", "teacher@meet", signed("true"), true)
check("owner", "owner@meet", signed(true), true)
local laptop = signed(true)
laptop.hibernating = true
occupy("teacher@meet", { laptop = laptop })
check("disconnected teacher", "student@meet", signed(false), false)
occupy("teacher@meet", { laptop = laptop, phone = signed("true") })
check("unsigned student", "student@meet", {}, false)
check("teacher on phone", "student@meet", signed("false"), true)
local other = { jid = "other@muc", each_occupant = function() return pairs({}) end }
check("teacher in another room", "student@meet", signed(false), false, other)
occupy("other@meet", { web = signed(false) })
occupy("owner@meet", { web = signed(true) })
occupants["teacher@meet"] = nil
check("one teacher remains", "student@meet", signed(false), true)
occupants["owner@meet"] = nil
check("last teacher left", "student@meet", signed("false"), false)
