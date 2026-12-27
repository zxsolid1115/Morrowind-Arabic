-- LangSwap helper: the dialogue lines of the Arabic plugin store their number in the game variable ls_info.
-- The player script asks for it (also while the game is paused in a dialogue) and gets the answer back.
local world = require('openmw.world')

local lastSeq = nil

return {
    eventHandlers = {
        -- flip the dialogue language: ls_lang = 0 arabic, 1 english (the dialogue lines are filtered on it)
        LS_Lang = function()
            local player = world.players[1]
            if not player then return end
            local ok, val = pcall(function()
                local g = world.mwscript.getGlobalVariables(player)
                local v = (g.ls_lang == 1) and 0 or 1
                g.ls_lang = v
                return v
            end)
            if ok then player:sendEvent('LS_LangState', { lang = val })
            else print('LangSwap: cannot switch language: ' .. tostring(val)) end
        end,
        LS_Poll = function()
            local player = world.players[1]
            if not player then return end
            local ok, info, seq = pcall(function()
                local g = world.mwscript.getGlobalVariables(player)
                return g.ls_info, g.ls_seq
            end)
            if not ok or type(seq) ~= 'number' then return end
            if seq ~= lastSeq then
                local first = lastSeq == nil
                lastSeq = seq
                if info and info > 0 then player:sendEvent('LS_Info', { n = info, seq = seq, first = first }) end
            end
        end,
    },
}
