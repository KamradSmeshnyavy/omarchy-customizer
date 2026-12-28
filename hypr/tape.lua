-- Раскладка «tape»: главное окно стоит слева, остальные — лентой справа, одно под другим, и лента едет к тому окну, на
-- которое перешли; край соседнего всегда виден. Своя раскладка на Lua (hl.layout.register), без плагинов Hyprland;
-- идея — SUPER+P из райса u/Sturdy_Individual. Работает с любым райсом. Загружает её customizer.lua.
--
--   o.bind("SUPER + P", "Tape layout", function() Tape.toggle() end)     — включить на столе и вернуть прежнюю
--
-- Фокус и обмен окон — обычными клавишами (стрелки ходят и к окнам за краем экрана). Доли — в Customizer → Windows →
-- Layout: windowTapeMain (ширина главного, 0.6) и windowTapeSide (высота окна ленты, 0.85) в customizer/windows.json.
-- Выбор стола хранится там же, где у Omarchy: ~/.local/state/omarchy/workspace-layouts/<стол>.lua.
if not (hl.layout and hl.layout.register) then
	return
end

local home = os.getenv("HOME")
local state = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local NAME = "lua:tape"
local T = { off = {} }
Tape = T

local function read(path)
	local f = io.open(path, "r")
	local s = f and f:read("*a") or ""
	if f then
		f:close()
	end
	return s
end

local function shares()
	local json = read(home .. "/.config/omarchy/customizer/windows.json")
	local function num(key, default, lo, hi)
		return math.max(lo, math.min(hi, tonumber(json:match('"' .. key .. '"%s*:%s*([%d.]+)')) or default))
	end
	return num("windowTapeMain", 0.6, 0.3, 0.85), num("windowTapeSide", 0.85, 0.3, 1)
end

hl.layout.register("tape", {
	recalculate = function(ctx)
		local a, list = ctx.area, ctx.targets
		local n = #list
		if n == 0 then
			return
		end
		if n == 1 then
			list[1]:place(a)
			return
		end
		local main, side = shares()
		local ws = list[1].window and list[1].window.workspace
		local id = ws and ws.name or "?"
		local w = math.floor(a.w * main + 0.5)
		-- одно окно в ленте занимает её целиком: показывать под ним нечего
		local h = n == 2 and a.h or math.floor(a.h * side + 0.5)
		-- лента сдвигается ровно настолько, чтобы окно с фокусом стало видно целиком
		local off, act = T.off[id] or 0, ws and ws.last_window
		for i = 2, n do
			local x = list[i].window
			if act and x and x.address == act.address then
				local top = (i - 2) * h
				off = math.max(top + h - a.h, math.min(top, off))
			end
		end
		off = math.max(0, math.min((n - 1) * h - a.h, off))
		T.off[id] = off
		list[1]:place({ x = a.x, y = a.y, w = w, h = a.h })
		for i = 2, n do
			list[i]:place({ x = a.x + w, y = a.y + (i - 2) * h - off, w = a.w - w, h = h })
		end
	end,
	layout_msg = function()
		return true -- любое сообщение — просто пересчитать
	end,
})

-- Смена фокуса раскладку не пересчитывает — просим сами
hl.on("window.active", function(w)
	w = w or hl.get_active_window()
	local ws = w and w.workspace
	if ws and ws.tiled_layout == NAME and not w.floating and ws.active then
		hl.dispatch(hl.dsp.layout("show"))
	end
end)

-- Включить на текущем столе; ещё раз — вернуть ту раскладку, что была
function T.toggle()
	local ws = hl.get_active_workspace()
	if not ws or not ws.id or ws.id < 1 then
		return
	end
	local dir = state .. "/omarchy/workspace-layouts"
	local file = dir .. "/" .. ws.id .. ".lua"
	local saved = read(file)
	local default = read(dir .. "/default.lua"):match('default = "([%a]+)"') or "dwindle"
	local mode
	if ws.tiled_layout == NAME then
		mode = saved:match("%-%- before: (%a+)") or default
	else
		mode = NAME
	end
	local before = saved:match('mode = "(%a+)"') or default
	local line = string.format('o.workspace_mode({ workspace = "%d", mode = "%s" })', ws.id, mode)
	if mode ~= NAME and mode == default then
		os.remove(file)
	else
		local f = io.open(file, "w")
		if not f then
			os.execute("mkdir -p '" .. dir .. "'")
			f = io.open(file, "w")
		end
		if f then
			f:write(line, mode == NAME and " -- before: " .. before or "", "\n")
			f:close()
		end
	end
	if o and o.workspace_mode then
		o.workspace_mode({ workspace = tostring(ws.id), mode = mode })
	else
		hl.workspace_rule({ workspace = tostring(ws.id), layout = mode })
	end
	hl.exec_cmd("omarchy-shell -q omarchy.workspaces refresh")
end
