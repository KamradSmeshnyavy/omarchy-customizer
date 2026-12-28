-- Режим niri: столы — вертикальная стопка, на каждом — бесконечная лента колонок. Без плагинов: лента — раскладка scrolling
-- самого Hyprland, здесь — остальное: столы по вертикали без дыр в номерах, клавиши, жесты и движение. Обзор с отдалением —
-- OverviewNiri.qml в kamradsmeshnyavy.widgets. Работает с любым райсом. Загружает customizer.lua, последним.
--
--   o.bind("…", "Niri mode", function() Niri.toggle() end)      — включить и вернуть всё как было
--
-- Включён ли режим, помнит ~/.local/state/omarchy/niri (on / off). Выключенный не меняет ничего: клавиши и жесты ставятся
-- только при загрузке с «on», а переключение перечитывает конфиг. Настройки — Customizer → Windows → Layout: windowNiriWidth
-- (ширина новой колонки, 0.5), windowNiriFill (одинокая колонка — во весь экран), windowNiriCenter (колонка с фокусом — посередине).
local home = os.getenv("HOME")
local state = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local flag = state .. "/omarchy/niri"
local N = {}
Niri = N -- конфиг перечитывается целиком, поэтому таблица каждый раз новая

local function read(path)
	local f = io.open(path, "r")
	local s = f and f:read("*a") or ""
	if f then
		f:close()
	end
	return s
end
N.on = read(flag):match("^%s*on") ~= nil
-- файл есть всегда: за ним следит оболочка (Widgets.qml)
if read(flag) == "" then
	local f = io.open(flag, "w")
	if f then
		f:write("off\n")
		f:close()
	end
end

function N.toggle(to)
	if to == nil then
		to = not N.on
	end
	local f = io.open(flag, "w")
	if not f then
		return
	end
	f:write(to and "on\n" or "off\n")
	f:close()
	local ru = (os.getenv("LC_ALL") or os.getenv("LC_MESSAGES") or os.getenv("LANG") or ""):find("^ru")
	local text = ru and (to and "Режим niri включён" or "Режим niri выключен") or (to and "Niri mode is on" or "Niri mode is off")
	hl.exec_cmd("omarchy-notification-send -g 󱂬 '" .. text .. "' >/dev/null; hyprctl reload")
end
if not N.on then
	return
end

-- ── лента ──
local json = read(home .. "/.config/omarchy/customizer/windows.json")
local width = math.max(0.2, math.min(1, tonumber(json:match('"windowNiriWidth"%s*:%s*([%d.]+)') or "") or 0.5))
hl.config({
	general = { layout = "scrolling" },
	scrolling = {
		direction = "right",
		column_width = width,
		fullscreen_on_one_column = json:match('"windowNiriFill"%s*:%s*(%a+)') ~= "false",
		focus_fit_method = json:match('"windowNiriCenter"%s*:%s*(%a+)') == "true" and 0 or 1,
		follow_focus = 1,
		wrap_focus = false,
		wrap_swapcol = false,
	},
})
-- Раскладку «по умолчанию» Omarchy ставит из своего файла уже после нас, поэтому лента — ещё и правилом для всех столов.
-- Выбранная для отдельного стола (Super+; или Super+P) по-прежнему важнее
hl.workspace_rule({ workspace = "r[1-9999]", layout = "scrolling" })
-- столы сменяются сверху вниз
hl.curve("niriSlide", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "niriSlide", style = "slidevert" })

-- ── столы ──
local function here()
	local w = hl.get_active_workspace()
	return w and (w.id or 0) > 0 and w or nil
end
-- сосед сверху (-1) или снизу (1): пустые номера пропускаем, ниже последнего занятого — один пустой
local function beside(dir)
	local w = here()
	if not w then
		return nil
	end
	local mon, best = w.monitor and w.monitor.name, nil
	for _, x in ipairs(hl.get_workspaces()) do
		local id = x.id or 0
		if id > 0 and x.windows > 0 and (not mon or not x.monitor or x.monitor.name == mon) and (id - w.id) * dir > 0 then
			if not best or (id - best) * dir < 0 then
				best = id
			end
		end
	end
	if best or dir < 0 or w.windows == 0 then
		return best
	end
	-- новый стол: первый свободный номер ниже (на другом мониторе он может быть занят)
	local taken, id = {}, w.id + 1
	for _, x in ipairs(hl.get_workspaces()) do
		taken[x.id or 0] = true
	end
	while taken[id] do
		id = id + 1
	end
	return id
end
function N.workspace(dir)
	local id = beside(dir)
	if id then
		hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
	end
end

-- ── колонки ──
local function rolls(w)
	return w and w.workspace and w.workspace.tiled_layout == "scrolling" and not w.floating
end
-- колонка окна w: её окна сверху вниз, место w среди них (с единицы) и номер самой колонки (с нуля). Координаты не годятся:
-- пока окна едут, они ещё прежние
local function column(w)
	local l = w.layout
	local c = l and l.column
	if not c then
		return { w }, 1, 0
	end
	return c.windows, l.index_in_column + 1, c.index
end
local function last_column(ws)
	local n = 0
	for _, x in ipairs(ws:get_windows() or {}) do
		if rolls(x) and x.layout and x.layout.column then
			n = math.max(n, x.layout.column.index)
		end
	end
	return n
end
local ARROW = { l = "l", r = "r", u = "u", d = "d" }
function N.focus(d)
	local w = hl.get_active_window()
	if d == "u" or d == "d" then
		local dir = d == "u" and -1 or 1
		if not w then
			return N.workspace(dir)
		end
		if rolls(w) then
			local list, at = column(w)
			local x = list[at + dir]
			if x then
				return hl.dispatch(hl.dsp.focus({ window = "address:" .. x.address }))
			end
			return N.workspace(dir)
		end
	elseif rolls(w) then
		return hl.dispatch(hl.dsp.layout("focus " .. d))
	end
	hl.dispatch(hl.dsp.focus({ direction = ARROW[d] }))
end
-- окно в колонке — вверх и вниз, с края — на соседний стол вместе с фокусом; вбок едет вся колонка
function N.move(d)
	local w = hl.get_active_window()
	if not w then
		return
	end
	if not rolls(w) then
		return hl.dispatch(hl.dsp.window.move({ direction = d }))
	end
	if d == "l" or d == "r" then
		return hl.dispatch(hl.dsp.layout("swapcol " .. d))
	end
	local dir = d == "u" and -1 or 1
	local list, at = column(w)
	if list[at + dir] then
		return hl.dispatch(hl.dsp.window.swap({ direction = d }))
	end
	N.send(dir, { w })
end
-- окна list — на соседний стол одной колонкой, фокус за ними
function N.send(dir, list)
	local id = beside(dir)
	if not id or #list == 0 then
		return
	end
	local ws = here()
	-- последнее окно последнего стола: ниже уже пусто, перемещать некуда
	if dir > 0 and ws and ws.windows == #list and not N.exists(id) then
		return
	end
	local keep = hl.get_active_window()
	for i, x in ipairs(list) do
		hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = true, window = "address:" .. x.address }))
		if i > 1 then
			hl.dispatch(hl.dsp.focus({ window = "address:" .. x.address }))
			hl.dispatch(hl.dsp.layout("consume_or_expel prev"))
		end
	end
	if keep then
		hl.dispatch(hl.dsp.focus({ window = "address:" .. keep.address }))
	end
end
function N.exists(id)
	for _, x in ipairs(hl.get_workspaces()) do
		if x.id == id then
			return true
		end
	end
	return false
end
function N.send_column(dir)
	local w = hl.get_active_window()
	if rolls(w) then
		N.send(dir, (column(w)))
	elseif w then
		N.send(dir, { w })
	end
end
-- ── переносы из обзора (OverviewNiri.qml на это время отдаёт клавиатуру: иначе окно не получит фокус) ──
local function take(address) -- слой ещё не отпустил клавиатуру — ошибка: обзор повторит
	hl.dispatch(hl.dsp.focus({ window = "address:" .. address }))
	local w = hl.get_active_window()
	if not w or w.address ~= address then
		error("busy")
	end
	return w
end
-- окно address — на стол id, колонкой номер at (с нуля, не считая его самого; -1 — как получится)
function N.put(address, id, at)
	local a = "address:" .. address
	if not hl.get_window(a) then
		return
	end
	local x = take(address)
	if not x.workspace or x.workspace.id ~= id then
		hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = true, window = a }))
	end
	local w = take(address)
	if at < 0 or not rolls(w) then
		return
	end
	local list, _, now = column(w)
	if #list > 1 then -- из чужой колонки — в свою, справа от неё
		hl.dispatch(hl.dsp.layout("promote"))
		_, _, now = column(hl.get_window(a))
	end
	for _ = 1, math.abs(at - now) do
		hl.dispatch(hl.dsp.layout("swapcol " .. (at > now and "r" or "l")))
	end
end
-- окно address — на шаг в сторону d, как обычной клавишей
function N.push(address, d)
	if hl.get_window("address:" .. address) then
		take(address)
		N.move(d)
	end
end
-- первая и последняя колонка
function N.edge(dir)
	local w = hl.get_active_window()
	if not rolls(w) then
		return
	end
	local to = dir < 0 and 0 or last_column(w.workspace)
	for _, x in ipairs(w.workspace:get_windows() or {}) do
		if rolls(x) and x.layout and x.layout.column and x.layout.column.index == to and x.layout.index_in_column == 0 then
			return hl.dispatch(hl.dsp.focus({ window = "address:" .. x.address }))
		end
	end
end

-- ── клавиши: ставятся поверх обычных, с выключенным режимом возвращаются прежние ──
local function bind(keys, text, act, opts)
	opts = opts or {}
	opts.description = text
	hl.unbind(keys)
	hl.bind(keys, act, opts)
end
local function run(name, ...)
	local a = { ... }
	return function()
		N[name](table.unpack(a))
	end
end
local names = { l = "left", r = "right", u = "up", d = "down" }
for d, list in pairs({ l = { "LEFT", "H" }, r = { "RIGHT", "L" }, u = { "UP", "K" }, d = { "DOWN", "J" } }) do
	for _, key in ipairs(list) do
		bind("SUPER + " .. key, (d == "l" or d == "r") and "Niri: column " .. names[d] or "Niri: window or workspace " .. names[d], run("focus", d))
		bind("SUPER + SHIFT + " .. key, "Niri: move " .. ((d == "l" or d == "r") and "column " or "window ") .. names[d], run("move", d))
	end
end
bind("SUPER + CTRL + UP", "Niri: move column to the workspace above", run("send_column", -1))
bind("SUPER + CTRL + DOWN", "Niri: move column to the workspace below", run("send_column", 1))
bind("SUPER + PRIOR", "Niri: workspace above", run("workspace", -1))
bind("SUPER + NEXT", "Niri: workspace below", run("workspace", 1))
bind("SUPER + HOME", "Niri: first column", run("edge", -1))
bind("SUPER + END", "Niri: last column", run("edge", 1))
bind("SUPER + BRACKETLEFT", "Niri: join the left column or leave the own", hl.dsp.layout("consume_or_expel prev"))
bind("SUPER + BRACKETRIGHT", "Niri: join the right column or leave the own", hl.dsp.layout("consume_or_expel next"))
bind("SUPER + R", "Niri: next column width", hl.dsp.layout("colresize +conf"))
bind("SUPER + SHIFT + R", "Resize mode", hl.dsp.submap("resize"))
bind("SUPER + CTRL + HOME", "Niri: centre the column", hl.dsp.layout("center"))
bind("SUPER + CTRL + END", "Niri: widen the column to the free space", hl.dsp.layout("fit expand"))
bind("SUPER + mouse_up", "Niri: workspace above", run("workspace", -1))
bind("SUPER + mouse_down", "Niri: workspace below", run("workspace", 1))
bind("SUPER + CTRL + mouse_up", "Niri: column left", run("focus", "l"))
bind("SUPER + CTRL + mouse_down", "Niri: column right", run("focus", "r"))

-- ── жесты: четыре пальца вбок — лента, вверх и вниз — столы, щипок — обзор ──
-- Второй жест на те же пальцы и сторону Hyprland не ставит, а снять незаданный — ошибка: снимаем только известные. Свои
-- жесты четырьмя пальцами перечислите в hypr/input.lua: gestures_4 = { "horizontal", "up", "down" }.
local mine = gestures_4 or (omarchy_default_gestures == nil and o) and { "left", "right", "down" } or {}
do
	for _, d in ipairs(mine) do
		hl.gesture({ fingers = 4, direction = d, action = "unset" })
	end
	hl.gesture({ fingers = 4, direction = "horizontal", action = "scroll_move" })
	hl.gesture({ fingers = 4, direction = "vertical", action = "workspace" })
	hl.gesture({ fingers = 4, direction = "pinchin", action = function()
		hl.exec_cmd("omarchy-shell widgets toggleOverview")
	end })
end
