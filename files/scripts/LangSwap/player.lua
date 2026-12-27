-- English companion (L or left stick click turns it on / off).
--   in a dialogue : the original English of what the character just said, updated with every line
--   in the journal: the English of the journal entries (newest first)
--   in inventory / container / barter: the English names of the items, with type, stats and magic effects
--   reading a book or a scroll: its English text (side panel, up / down turn the pages)
--   while walking : the English name of what you are looking at
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local ui = require('openmw.ui')
local util = require('openmw.util')
local input = require('openmw.input')
local vfs = require('openmw.vfs')
local camera = require('openmw.camera')
local nearby = require('openmw.nearby')
local I = require('openmw.interfaces')

local v2 = util.vector2
local rgb = util.color.rgb
local WHITE = ui.texture { path = 'white' }
local GOLD = rgb(0.87, 0.74, 0.47)
local BRIGHT = rgb(1, 0.95, 0.8)
local DIM = rgb(0.6, 0.55, 0.45)
local PANEL = rgb(0.03, 0.025, 0.02)

local L = { title = 'щ‰І¦А ЩкЃ‰¤Љ·А н‡ЂА', empty = 'Фш° ы‰Ќ а‡ђ п‰ЁЃЊШ эЃ©Є«ЂА х‰њ .чљЂ Хяњ чЃЏ а‚', nofound = 'йЁљЂА АиќЂ ЩкЃ‰¤Љ·А н‡ЂА вЃ•Ђ а‚', hint = 'щЂа€ЂАШ тЊаљЂА : . ЙКШ , ЙК     ЮаЎҐў :L',
    jtitle = 'ЩкЃ‰¤Љ·аЊ Эйњи†ЂА', jempty = 'эЃёаЏ Эйњи†ЂА', ititle = 'ЩкЃ‰¤Љ·аЊ ОАйЇ¦А', iempty = 'ОАйЇ„ чЃЏ а‚',
    btitle = 'ЩкЃ‰¤Љ·аЊ Ба€™ЂА', bnone = 'ЩкЃ‰¤Љ·аЊ Ба€™ЂА Аиђ нЉ вЃ•Ђ а‚', bhint = 'ЮаЎҐў :L     Ва›Ў©ЂА :R1 Ш L1 Ш„ . ЙКШ , ЙК',
    jhint = 'ЮаЎҐў :L     Ва›Ў©ЂА :R1 Ш L1 Ш„ . ЙКШ , ЙК', shint = 'ЮаЎҐў :L     Ва›Ў©ЂА : . ЙКШ , ЙК' }

local ITEM_MODES = { Interface = true, Container = true, Barter = true, Companion = true, Alchemy = true,
    Enchanting = true, Repair = true, MerchantRepair = true, Recharge = true }

local W = 1000
local DLG, JRN, ITM = nil, nil, nil   -- data tables (loaded on first use)
local XD = nil                          -- item details: recordId -> English type / stats / effects
local BOOKS = nil                       -- recordId -> English book text (loaded the first time a book is read)
local AR2EN, EN2AR = nil, nil
local MSG_AR, MSG_EN = 'щЊйЌ :ЙАш›ЂА', 'Dialogue: English'
local history = {}     -- dialogue line numbers, newest first
local shown = false
local root = nil
local pos = 1
local mode, modeArg = nil, nil
local pollT, lookT = 0, 0
local lookName = nil
local lookDetail = nil
local lastKey = nil

local function loadData()
    if DLG then return end
    DLG, JRN, ITM = {}, {}, {}
    AR2EN, EN2AR = {}, {}
    for line in vfs.lines('scripts/LangSwap/ls.txt') do
        local k = line:sub(1, 1)
        local a = line:find('\t', 3, true)
        if a then
            local id = line:sub(3, a - 1)
            if k == 'I' then
                ITM[id] = line:sub(a + 1)
            elseif k == 'T' then
                local en = line:sub(a + 1)
                AR2EN[id] = en
                EN2AR[en:lower()] = id
            else
                local b = line:find('\t', a + 1, true)
                if b then
                    local rec = { line:sub(a + 1, b - 1), line:sub(b + 1) }
                    if k == 'D' then DLG[tonumber(id)] = rec else JRN[id] = rec end
                end
            end
        end
    end
    XD = {}
    pcall(function()
        for line in vfs.lines('scripts/LangSwap/ix.txt') do
            local k = line:sub(1, 1)
            local a = line:find('\t', 3, true)
            if a then
                local id, v = line:sub(3, a - 1), line:sub(a + 1)
                if k == 'X' then XD[id] = v:gsub('\\n', '\n')
                elseif k == 'N' then ITM[id] = ITM[id] or v end
            end
        end
    end)
end

local function loadBooks()
    if BOOKS then return end
    BOOKS = {}
    pcall(function()
        for line in vfs.lines('scripts/LangSwap/books.txt') do
            local a = line:find('\t', 3, true)
            if a then BOOKS[line:sub(3, a - 1)] = line:sub(a + 1) end
        end
    end)
end

-- a topic the player has talked about in one language becomes known in the other one too
local function syncTopics()
    loadData()
    pcall(function()
        local add = {}
        for _, t in pairs(types.Player.journal(self).topics) do
            local name = t.name
            local other = AR2EN[name] or EN2AR[tostring(name):lower()]
            if other then add[#add + 1] = other end
        end
        for _, id in ipairs(add) do pcall(types.Player.addTopic, self, id) end
    end)
end

local function clean(s)
    local me = ''
    pcall(function() me = types.NPC.record(self).name end)
    local race, who = '%PCRace', '%Name'
    pcall(function()
        race = types.NPC.record(self).race:gsub('(%a)(%a*)', function(a, b) return a:upper() .. b end)
    end)
    pcall(function() who = (modeArg and ITM[modeArg.recordId]) or who end)
    local function lit(v) return function() return v end end
    s = s:gsub('\\n', '\n'):gsub('%%[Pp][Cc][Nn]ame', lit(me)):gsub('%%[Pp][Cc][Rr]ace', lit(race)):gsub('%%[Nn]ame', lit(who)):gsub('[@#]', '')
    return s
end

local function text(s, position, size, color, w, h, wrap, align)
    return {
        type = ui.TYPE.Text,
        props = { text = s or '', position = position, size = v2(w, h), autoSize = false, textSize = size, textColor = color,
            wordWrap = wrap or false, multiline = wrap or false, textShadow = true, textShadowColor = rgb(0, 0, 0),
            textAlignH = align or ui.ALIGNMENT.Start },
    }
end

local function frame(h, title, counter)
    local c = {
        { type = ui.TYPE.Image, props = { resource = WHITE, position = v2(0, 0), size = v2(W, h), color = GOLD } },
        { type = ui.TYPE.Image, props = { resource = WHITE, position = v2(2, 2), size = v2(W - 4, h - 4), color = PANEL, alpha = 0.96 } },
        text(title, v2(14, 6), 17, GOLD, W - 28, 24, false, ui.ALIGNMENT.End),
    }
    if counter then c[#c + 1] = text(counter, v2(14, 6), 17, BRIGHT, W - 300, 24) end
    return c
end

local function place(c, h)
    local layout = {
        layer = 'Notification',
        type = ui.TYPE.Widget,
        props = { relativePosition = v2(0.5, 0.008), anchor = v2(0.5, 0), size = v2(W, h) },
        content = ui.content(c),
    }
    if root then root:destroy(); root = nil end
    local ok = pcall(function() root = ui.create(layout) end)
    if not ok then
        layout.layer = 'Windows'
        root = ui.create(layout)
    end
end

local function bodySize(s)
    return (#s > 900) and 15 or ((#s > 500) and 17 or 19)
end

local function drawDialogue()
    local H = 250
    if pos > #history then pos = math.max(1, #history) end
    local n = history[pos]
    local rec = n and DLG[n]
    local c
    if not n then
        c = frame(H, L.title)
        c[#c + 1] = text(L.empty, v2(14, 100), 18, DIM, W - 28, 30, false, ui.ALIGNMENT.Center)
    else
        local counter = tostring(pos) .. ' / ' .. tostring(#history)
        if rec and rec[1] ~= '' then counter = counter .. '     [' .. rec[1] .. ']' end
        c = frame(H, L.title, counter)
        local body = rec and clean(rec[2]) or L.nofound
        c[#c + 1] = text(body, v2(14, 36), bodySize(body), BRIGHT, W - 28, H - 66, true)
    end
    c[#c + 1] = text(L.hint, v2(14, H - 26), 14, DIM, W - 28, 22, false, ui.ALIGNMENT.End)
    place(c, H)
end

local function itemsOf(obj, out, seen)
    if not obj then return end
    pcall(function()
        local inv
        if types.Actor.objectIsInstance(obj) then inv = types.Actor.inventory(obj)
        elseif types.Container.objectIsInstance(obj) then inv = types.Container.inventory(obj) end
        if not inv then return end
        for _, it in ipairs(inv:getAll()) do
            local id = it.recordId
            if not seen[id] then
                seen[id] = true
                local name = ''
                pcall(function() name = it.type.record(it).name end)
                local count = 1
                pcall(function() count = inv:countOf(id) end)
                local en = ITM[id] or '?'
                if count > 1 then en = en .. '  x' .. tostring(count) end
                out[#out + 1] = { ar = name, en = en, d = XD[id] }
            end
        end
    end)
end

-- rough number of text lines a string takes at a given width (characters per line)
local function nlines(s, per)
    local n = 0
    for part in (s .. '\n'):gmatch('(.-)\n') do
        n = n + math.max(1, math.ceil(#part / per))
    end
    return n
end

local ITEM_H = 330      -- room for the rows on one page
local DPER = 118        -- characters per detail line
local function itemPages(list)
    local pages, cur, used = {}, {}, 0
    for _, e in ipairs(list) do
        local h = 24 + (e.d and nlines(e.d, DPER) * 18 or 0) + 6
        if used + h > ITEM_H and #cur > 0 then pages[#pages + 1] = cur; cur, used = {}, 0 end
        cur[#cur + 1] = e; e.h = h; used = used + h
    end
    if #cur > 0 then pages[#pages + 1] = cur end
    return pages
end

local function drawItems()
    local H = ITEM_H + 64
    local list, seen = {}, {}
    if modeArg and modeArg ~= self then itemsOf(modeArg, list, seen) end
    itemsOf(self, list, seen)
    local pages = itemPages(list)
    if pos > #pages then pos = math.max(1, #pages) end
    local c = frame(H, L.ititle, tostring(pos) .. ' / ' .. tostring(math.max(1, #pages)))
    if #list == 0 then
        c[#c + 1] = text(L.iempty, v2(14, H / 2 - 15), 18, DIM, W - 28, 30, false, ui.ALIGNMENT.Center)
    end
    local y = 36
    for _, e in ipairs(pages[pos] or {}) do
        c[#c + 1] = text(e.en, v2(14, y), 18, BRIGHT, (W - 28) * 0.6, 24)
        c[#c + 1] = text(e.ar, v2(14 + (W - 28) * 0.6, y), 18, GOLD, (W - 28) * 0.4, 24, false, ui.ALIGNMENT.End)
        if e.d then
            c[#c + 1] = text(e.d, v2(28, y + 23), 15, DIM, W - 42, e.h - 29, true)
        end
        y = y + e.h
    end
    c[#c + 1] = text(L.hint, v2(14, H - 26), 14, DIM, W - 28, 22, false, ui.ALIGNMENT.End)
    place(c, H)
end

-- two English columns beside an open book / journal: the left one for the left page, the right one for the right page
local turn, step, pollPads
local COLW, COLH = 0.185, 0.94
local function column(left, title, body, hint)
    local c = {
        { type = ui.TYPE.Image, props = { resource = WHITE, relativeSize = v2(1, 1), color = GOLD } },
        { type = ui.TYPE.Image, props = { resource = WHITE, position = v2(2, 2), size = v2(-4, -4), relativeSize = v2(1, 1), color = PANEL, alpha = 0.96 } },
        { type = ui.TYPE.Text, props = { text = title or '', position = v2(12, 6), size = v2(-24, 24), relativeSize = v2(1, 0), textSize = 16,
            textColor = GOLD, textShadow = true, textShadowColor = rgb(0, 0, 0), textAlignH = ui.ALIGNMENT.End } },
        { type = ui.TYPE.Text, props = { text = body or '', position = v2(12, 36), size = v2(-24, -70), relativeSize = v2(1, 1), textSize = 15,
            textColor = BRIGHT, textShadow = true, textShadowColor = rgb(0, 0, 0), wordWrap = true, multiline = true, autoSize = false } },
    }
    if hint then
        c[#c + 1] = { type = ui.TYPE.Text, props = { text = hint, position = v2(12, -28), size = v2(-24, 22), relativePosition = v2(0, 1),
            relativeSize = v2(1, 0), textSize = 13, textColor = DIM, textShadow = true, textShadowColor = rgb(0, 0, 0), textAlignH = ui.ALIGNMENT.End } }
    end
    return { type = ui.TYPE.Widget, props = { relativePosition = v2(left and 0.004 or 0.996, 0.012), anchor = v2(left and 0 or 1, 0),
        relativeSize = v2(COLW, COLH) }, content = ui.content(c) }
end

local function placeColumns(cols)
    local layout = { layer = 'Notification', type = ui.TYPE.Widget, props = { relativeSize = v2(1, 1) }, content = ui.content(cols) }
    if root then root:destroy(); root = nil end
    local ok = pcall(function() root = ui.create(layout) end)
    if not ok then layout.layer = 'Windows'; root = ui.create(layout) end
end

-- The journal book is laid out by the engine: every entry is one block (a date line + its text lines, 18 units each),
-- blocks are 30 units apart, a page is 320 units high, a block that does not fit starts a new page (a block taller
-- than a page is split by lines). The Arabic entries are pre-wrapped, so their line count is exact.
local LH, GAP, PH = 18, 30, 320
local jPages, jCount, jSpread, jHidden = nil, 0, 0, false
local function lineCount(t)
    t = tostring(t or ''):gsub('%s+$', '')
    local n = 1
    for _ in t:gmatch('\n') do n = n + 1 end
    return n
end
local function layoutJournal()
    local pages, page, pageStart, y = {}, 1, 0, nil
    local list = {}
    pcall(function()
        for _, e in ipairs(types.Player.journal(self).journalTextEntries) do list[#list + 1] = e end
    end)
    local function add(p, i)
        pages[p] = pages[p] or {}
        local t = pages[p]
        if t[#t] ~= i then t[#t + 1] = i end
    end
    for i, e in ipairs(list) do
        local n = 1 + lineCount(e.text)
        local top = y and (y + GAP) or 0
        local h = n * LH
        if h <= PH then
            if top + h - pageStart > PH then page = page + 1; pageStart = top end
            add(page, i)
        else
            for j = 0, n - 1 do
                local lt = top + j * LH
                if lt + LH - pageStart > PH then page = page + 1; pageStart = lt end
                add(page, i)
            end
        end
        y = top + h
    end
    if #list == 0 then page = 0 end
    return pages, list, page
end

local jList = nil
local function openJournal()
    jPages, jList, jCount = layoutJournal()
    -- the journal opens on its last two pages
    jSpread = math.max(0, math.floor((jCount - 1) / 2))
    jHidden = false
end

local function journalPageText(p)
    local out = {}
    for k, i in ipairs(jPages[p] or {}) do
        local e = jList[i]
        local rec = e and JRN[tostring(e.id)]
        local cont = (k == 1 and p > 1 and jPages[p - 1] and jPages[p - 1][#jPages[p - 1]] == i) and '... ' or ''
        if rec then
            out[#out + 1] = (rec[1] ~= '' and ('[' .. rec[1] .. ']\n') or '') .. cont .. clean(rec[2])
        else
            out[#out + 1] = cont .. L.nofound
        end
    end
    return table.concat(out, '\n\n')
end

local function drawJournal()
    if jHidden then
        if root then root:destroy(); root = nil end
        return
    end
    if not jPages then openJournal() end
    if jCount == 0 then
        placeColumns({ column(false, L.jtitle, L.jempty, L.jhint) })
        return
    end
    local maxS = math.max(0, math.floor((jCount - 1) / 2))
    if jSpread > maxS then jSpread = maxS end
    if jSpread < 0 then jSpread = 0 end
    local p1, p2 = jSpread * 2 + 1, jSpread * 2 + 2
    placeColumns({
        column(true, L.jtitle .. '  ' .. tostring(p1), journalPageText(p1), nil),
        column(false, L.jtitle .. '  ' .. tostring(p2), journalPageText(p2), L.jhint),
    })
end

-- the English text of the book being read, following the book's pages (L1 / R1 turn both).
-- The page position is estimated from the Arabic text: its lines are pre-wrapped with <BR>.
local BLH, BPAGE = 18, 18          -- one line, lines per book page
local bookEn, bookId, bookLines, bSpread = nil, nil, 1, 0
local BPER, BLINES = 46, 44
local scrollPages = nil
local function cutBook(t)
    local pages, cur, used = {}, {}, 0
    for para in (t .. '\n'):gmatch('(.-)\n') do
        local words = {}
        for w in para:gmatch('%S+') do words[#words + 1] = w end
        local chunk = {}
        local function flush()
            local s = table.concat(chunk, ' ')
            chunk = {}
            if s == '' and #cur == 0 then return end
            local n = math.max(1, math.ceil(#s / BPER))
            if used + n > BLINES and #cur > 0 then pages[#pages + 1] = table.concat(cur, '\n'); cur, used = {}, 0 end
            cur[#cur + 1] = s; used = used + n
        end
        local len = 0
        for _, w in ipairs(words) do
            chunk[#chunk + 1] = w; len = len + #w + 1
            if len > BPER * 12 then flush(); len = 0 end
        end
        flush()
    end
    if #cur > 0 then pages[#pages + 1] = table.concat(cur, '\n') end
    return pages
end

local function arabicLines(obj)
    local t = ''
    pcall(function() t = types.Book.record(obj).text or '' end)
    local up = t:upper()
    local n = 1
    for _ in up:gmatch('<BR>') do n = n + 1 end
    for _ in up:gmatch('<P') do n = n + 2 end
    return n
end

-- cut the English text at a fraction (0..1), on a word boundary
local function cutAt(s, f)
    if f <= 0 then return 1 end
    if f >= 1 then return #s + 1 end
    local i = math.floor(#s * f)
    local j = s:find('%s', i)
    return j or (#s + 1)
end

local function openBook()
    bookId = modeArg and modeArg.recordId
    loadBooks()
    local t = bookId and BOOKS[bookId]
    bookEn = t and t:gsub('\\n', '\n') or nil
    bookLines = arabicLines(modeArg)
    bSpread = 0
    scrollPages = bookEn and cutBook(bookEn) or nil
end

local function drawBook()
    if (modeArg and modeArg.recordId) ~= bookId then openBook() end
    local title = (bookId and ITM[bookId]) or L.btitle
    if not bookEn then
        placeColumns({ column(false, L.btitle, L.bnone, nil) })
        return
    end
    if mode == 'Scroll' then
        if pos > #scrollPages then pos = #scrollPages end
        placeColumns({ column(false, L.btitle .. '  ' .. tostring(pos) .. ' / ' .. tostring(#scrollPages),
            title .. '\n\n' .. scrollPages[pos], L.shint) })
        return
    end
    local pages = math.max(1, math.ceil(bookLines / BPAGE))
    local maxS = math.max(0, math.floor((pages - 1) / 2))
    if bSpread > maxS then bSpread = maxS end
    if bSpread < 0 then bSpread = 0 end
    local p1, p2 = bSpread * 2 + 1, bSpread * 2 + 2
    local a = cutAt(bookEn, (p1 - 1) / pages)
    local m = cutAt(bookEn, p1 / pages)
    local b = cutAt(bookEn, p2 / pages)
    local left = bookEn:sub(a, m - 1):gsub('^%s+', '')
    local right = bookEn:sub(m, b - 1):gsub('^%s+', '')
    if bSpread == 0 then left = title .. '\n\n' .. left end
    placeColumns({
        column(true, L.btitle .. '  ' .. tostring(p1), left, nil),
        column(false, L.btitle .. '  ' .. tostring(p2), (p2 <= pages) and right or '', L.bhint),
    })
end

local function drawLook()
    if not lookName then
        if root then root:destroy(); root = nil end
        return
    end
    local LW = lookDetail and 640 or 420
    local dl = lookDetail and nlines(lookDetail, 75) or 0
    local H = 40 + dl * 19
    local c = {
        { type = ui.TYPE.Image, props = { resource = WHITE, position = v2(0, 0), size = v2(LW, H), color = PANEL, alpha = 0.8 } },
        text(lookName, v2(0, 8), 19, BRIGHT, LW, 26, false, ui.ALIGNMENT.Center),
    }
    if lookDetail then
        c[#c + 1] = text(lookDetail, v2(12, 34), 15, DIM, LW - 24, dl * 19, true, ui.ALIGNMENT.Center)
    end
    local layout = { layer = 'HUD', type = ui.TYPE.Widget,
        props = { relativePosition = v2(0.5, 0.06), anchor = v2(0.5, 0), size = v2(LW, H) }, content = ui.content(c) }
    if root then root:destroy(); root = nil end
    root = ui.create(layout)
end

local function context()
    if mode == 'Dialogue' then return 'dialogue' end
    if mode == 'Journal' then return 'journal' end
    if mode and ITEM_MODES[mode] then return 'items' end
    if mode == 'Book' or mode == 'Scroll' then return 'book' end
    if not mode then return 'look' end
    return nil
end

local function render()
    if not shown then
        if root then root:destroy(); root = nil end
        return
    end
    loadData()
    local ctx = context()
    if ctx == 'dialogue' then drawDialogue()
    elseif ctx == 'journal' then drawJournal()
    elseif ctx == 'items' then drawItems()
    elseif ctx == 'book' then drawBook()
    elseif ctx == 'look' then drawLook()
    elseif root then root:destroy(); root = nil end
end

local function safeRender()
    local ok, err = pcall(render)
    if not ok then
        print('LangSwap: ' .. tostring(err))
        if root then pcall(function() root:destroy() end); root = nil end
    end
end

local function look()
    local name, det = nil, nil
    pcall(function()
        local from = camera.getPosition()
        local dir = camera.viewportToWorldVector(v2(0.5, 0.5)):normalize()
        local res = nearby.castRenderingRay(from, from + dir * 500, { ignore = self })
        local obj = res and res.hitObject
        if obj and obj.recordId then name = ITM[obj.recordId]; det = name and XD and XD[obj.recordId] end
    end)
    if name ~= lookName or det ~= lookDetail then
        lookName, lookDetail = name, det
        safeRender()
    end
end

-- page turning that follows the book / journal (L1 / R1)
turn = function(d)
    if mode == 'Journal' then
        if jHidden then return end
        if not jPages then pcall(openJournal) end
        local maxS = math.max(0, math.floor((jCount - 1) / 2))
        jSpread = math.max(0, math.min(maxS, jSpread + d))
    elseif mode == 'Book' then
        if (modeArg and modeArg.recordId) ~= bookId then pcall(openBook) end
        local pages = math.max(1, math.ceil(bookLines / BPAGE))
        bSpread = math.max(0, math.min(math.floor((pages - 1) / 2), bSpread + d))
    end
    if shown then safeRender() end
end

-- up / down: previous / next (dialogue line, item page, scroll page, or a manual page fix for the journal and books)
step = function(d)
    print('LangSwap: page ' .. tostring(d) .. ' in ' .. tostring(mode))
    if mode == 'Journal' or mode == 'Book' then turn(d); return end
    pos = math.max(1, pos + d)
    safeRender()
end

-- The journal / book window takes the gamepad buttons for itself, so the button events never reach this script.
-- Instead the buttons are read every frame and a new press (up -> down) is acted on.
local PADS = { 'LeftShoulder', 'RightShoulder', 'X', 'Y', 'B' }
local padDown = {}
local function padState()
    local st = {}
    for _, n in ipairs(PADS) do
        local ok, v = pcall(input.isControllerButtonPressed, input.CONTROLLER_BUTTON[n])
        st[n] = ok and v or false
    end
    return st
end
pollPads = function()
    local st = padState()
    for _, n in ipairs(PADS) do
        if st[n] and not padDown[n] then
            if n == 'LeftShoulder' then turn(-1)
            elseif n == 'RightShoulder' then turn(1)
            elseif mode == 'Journal' and (n == 'X' or n == 'Y') then
                jHidden = true; if shown then safeRender() end
            elseif mode == 'Journal' and n == 'B' and jHidden then
                jHidden = false; if shown then safeRender() end
            end
        end
    end
    padDown = st
end

-- keyboard page keys: ,  [  PageUp  Up = previous     .  ]  PageDown  Down = next
local PREV, NEXT = {}, {}
for _, k in ipairs({ 'Comma', 'LeftBracket', 'PageUp', 'UpArrow' }) do if input.KEY[k] then PREV[input.KEY[k]] = true end end
for _, k in ipairs({ 'Period', 'RightBracket', 'PageDown', 'DownArrow' }) do if input.KEY[k] then NEXT[input.KEY[k]] = true end end

return {
    engineHandlers = {
        onFrame = function(dt)
            -- the engine passes dt = 0 while a window pauses the game, so the real frame time is used
            dt = core.getRealFrameDuration()
            if mode == 'Journal' or mode == 'Book' then pollPads() end
            pollT = pollT - dt
            if pollT <= 0 then
                pollT = (mode == 'Dialogue') and 0.08 or 0.5
                core.sendGlobalEvent('LS_Poll')
            end
            if shown and not mode then
                lookT = lookT - dt
                if lookT <= 0 then lookT = 0.2; if ITM then look() end end
            end
        end,
        onKeyPress = function(key)
            if key.code == input.KEY.U then
                core.sendGlobalEvent('LS_Lang')
            elseif key.code == input.KEY.L then
                shown = not shown
                pos = 1
                safeRender()
            elseif shown and mode and PREV[key.code] then
                step(-1)
            elseif shown and mode and NEXT[key.code] then
                step(1)
            end
        end,
        onControllerButtonPress = function(id)
            if id == input.CONTROLLER_BUTTON.LeftStick then
                shown = not shown
                pos = 1
                safeRender()
            elseif id == input.CONTROLLER_BUTTON.RightStick then
                core.sendGlobalEvent('LS_Lang')
            end
        end,
        onSave = function() return { history = history, shown = shown } end,
        onLoad = function(s)
            history = (s and s.history) or {}
            shown = (s and s.shown) or false
        end,
    },
    eventHandlers = {
        UiModeChanged = function(e)
            mode, modeArg = e.newMode, e.arg
            pos = 1
            lookName, lookDetail = nil, nil
            bookId, bookEn = nil, nil
            jPages = nil
            if mode == 'Journal' then pcall(openJournal) end
            padDown = padState()   -- a button held while the window opens is not a new press
            if shown then safeRender() end
        end,
        LS_LangState = function(d)
            syncTopics()
            ui.showMessage((d and d.lang == 1) and MSG_EN or MSG_AR)
        end,
        LS_Info = function(d)
            if not d or not d.n then return end
            if d.first and history[1] == d.n then return end
            table.insert(history, 1, d.n)
            while #history > 80 do table.remove(history) end
            if shown and mode == 'Dialogue' then pos = 1; safeRender() end
        end,
    },
}
