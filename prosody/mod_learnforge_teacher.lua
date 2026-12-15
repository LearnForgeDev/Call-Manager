local jid = require "util.jid"
local st = require "util.stanza"
local is_healthcheck_room = module:require("util").is_healthcheck_room
local admins = module:get_option_set("admins", {})
local services = module:get_option_set("muc_password_whitelist", {})

local function is_service(bare_jid)
    return admins:contains(bare_jid) or services:contains(bare_jid)
end

local function is_teacher(session)
    if not session or session.hibernating or not session.auth_token then
        return false
    end
    local user = session.jitsi_meet_context_user
    return user and (user.moderator == true or user.moderator == "true")
end

local function has_teacher(room)
    for _, occupant in room:each_occupant() do
        if not is_service(occupant.bare_jid) then
            for full_jid in occupant:each_session() do
                if is_teacher(prosody.full_sessions[full_jid]) then
                    return true
                end
            end
        end
    end
    return false
end

module:hook("muc-occupant-pre-join", function(event)
    local room, session, stanza = event.room, event.origin, event.stanza
    if is_service(jid.bare(stanza.attr.from)) or is_healthcheck_room(room.jid) then
        return
    end
    if session.auth_token and (is_teacher(session) or has_teacher(room)) then
        return
    end
    session.send(st.error_reply(stanza, "cancel", "not-allowed", "Дождитесь преподавателя"))
    return true
end, 90)
