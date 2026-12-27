-- "Arabic translation by Sahn" in the corner of the main menu. Shown only while no game is running, so it never appears in the pause menu.
local menu = require('openmw.menu')
local ui = require('openmw.ui')
local util = require('openmw.util')

local TEXT = 'ц›І бѓйЋ‹'
local element = nil

local function update()
    local want = menu.getState() == menu.STATE.NoGame
    if want and not element then
        element = ui.create({
            layer = 'MainMenu',
            type = ui.TYPE.Text,
            props = { text = TEXT, textSize = 26, textColor = util.color.rgb(0.79, 0.65, 0.38),
                textShadow = true, textShadowColor = util.color.rgb(0, 0, 0),
                relativePosition = util.vector2(0, 1), position = util.vector2(16, -12), anchor = util.vector2(0, 1) },
        })
    elseif not want and element then
        element:destroy()
        element = nil
    end
end

return {
    engineHandlers = {
        onInit = function() pcall(update) end,
        onStateChanged = function() pcall(update) end,
    },
}
