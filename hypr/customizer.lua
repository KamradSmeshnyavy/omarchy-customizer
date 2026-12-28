-- Optional Hyprland hook for the Customizer. Re-applies the saved choices while the config
-- loads, so a `hyprctl reload` never flashes back to the defaults. Without it the Customizer
-- still restores them right after every reload (it listens for `configreloaded`).
--
-- Load it last, e.g. at the end of ~/.config/hypr/looknfeel.lua:
--   dofile(os.getenv("HOME") .. "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/hypr/customizer.lua")

local home = os.getenv("HOME")
local state = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local plugin = home .. "/.config/omarchy/plugins/kamradsmeshnyavy.customizer"

local function read_line(path)
	local f = io.open(path, "r")
	local line = f and f:read("*l")
	if f then
		f:close()
	end
	return line
end

local function exists(path)
	local f = path and io.open(path, "r")
	if f then
		f:close()
	end
	return f ~= nil
end

-- "<name> <numbers…>" saved by scripts/opacity.sh and scripts/blur.sh.
local function values(name)
	local out = {}
	for n in (read_line(state .. "/hypr/" .. name) or ""):gmatch("%s([%d.]+)") do
		out[#out + 1] = tonumber(n)
	end
	return out
end

-- Screen shader + the damage_tracking it needs: "<path> <damage_tracking>" (scripts/crt-toggle.sh).
do
	local path, dt = (read_line(state .. "/hypr/screen-shader") or ""):match("^(%S+)%s+(%d)$")
	if path and not exists(path) then
		-- Saved by an older layout: find the shader by name.
		local name = path:match("([^/]+)%.frag$") or ""
		for _, dir in ipairs({ home .. "/.config/omarchy/customizer/shaders", plugin .. "/shaders" }) do
			if exists(dir .. "/" .. name .. ".frag") then
				path = dir .. "/" .. name .. ".frag"
				break
			end
		end
	end
	if path and exists(path) then
		hl.config({ decoration = { screen_shader = path }, debug = { damage_tracking = tonumber(dt) } })
	end
end

do
	local o = values("opacity")
	if #o == 2 then
		hl.config({ decoration = { active_opacity = o[1], inactive_opacity = o[2] } })
	end

	local b = values("blur")
	if #b == 4 then
		hl.config({
			decoration = {
				blur = {
					enabled = b[1] > 0,
					size = math.max(1, b[1]),
					passes = b[2],
					vibrancy = b[3],
					noise = b[4],
				},
			},
		})
	end

	-- Optional window geometry override saved by presets ("<name> <gaps_in> <gaps_out> <border_size> <rounding> <shadow_0_or_1>").
	-- Omarchy's "no gaps" toggle (Super+Shift+Backspace) wins while it is on.
	local g = values("geometry")
	local no_gaps = exists(state .. "/omarchy/toggles/hypr/window-no-gaps.lua")
	if #g == 5 and not no_gaps then
		hl.config({
			general = {
				gaps_in = g[1],
				gaps_out = g[2],
				border_size = g[3],
			},
			decoration = {
				rounding = g[4],
				shadow = { enabled = g[5] > 0 },
			},
		})
	end
end

-- Windows tab (Customizer → Windows, ~/.config/omarchy/customizer/windows.json): gaps, border, rounding,
-- shadow, dim, layout. Only the keys present there are applied, on top of the style geometry above;
-- Omarchy's "no gaps" toggle still wins for gaps / border / rounding.
do
	local f = io.open(home .. "/.config/omarchy/customizer/windows.json", "r")
	local json = f and f:read("*a") or ""
	if f then
		f:close()
	end
	local function num(key)
		return tonumber(json:match('"' .. key .. '"%s*:%s*(%-?[%d.]+)'))
	end
	local function bool(key)
		local v = json:match('"' .. key .. '"%s*:%s*(%a+)')
		if v == nil then
			return nil
		end
		return v == "true"
	end
	local no_gaps = exists(state .. "/omarchy/toggles/hypr/window-no-gaps.lua")
	local general, decoration = {}, {}
	if not no_gaps then
		general.gaps_in = num("windowGapsIn")
		general.gaps_out = num("windowGapsOut")
		general.border_size = num("windowBorder")
		decoration.rounding = num("windowDecoRounding")
	end
	local layout = json:match('"windowLayout"%s*:%s*"(%a+)"')
	if layout == "dwindle" or layout == "master" then
		general.layout = layout
	end
	local shadow, range = bool("windowShadow"), num("windowShadowRange")
	if shadow ~= nil or range ~= nil then
		decoration.shadow = { enabled = shadow, range = range }
	end
	decoration.dim_inactive = bool("windowDim")
	decoration.dim_strength = num("windowDimStrength")

	-- Цвета рамки и тени: #rrggbb или роль темы (background, foreground, accent, muted, urgent, любой ключ colors.toml);
	-- ключа нет («default») — как задала тема. Читаем палитру текущей темы.
	local palette = {}
	local pf = io.open(state .. "/omarchy/current/theme/colors.toml", "r")
	if pf then
		for k, v in pf:read("*a"):gmatch('([%w_]+)%s*=%s*["\'](#%x%x%x%x%x%x)["\']') do
			palette[k] = v
		end
		pf:close()
	end
	local function color(key)
		local v = json:match('"' .. key .. '"%s*:%s*"([^"]+)"')
		if v == nil then
			return nil
		end
		local alias = { bar = "background", urgent = "red" }
		local hex = v:match("^#%x%x%x%x%x%x$") and v or palette[v] or palette[alias[v] or ""]
		return hex and hex:sub(2) or nil
	end
	local active, inactive = color("windowBorderActive"), color("windowBorderInactive")
	if active or inactive then
		general.col = {}
		if active then
			general.col.active_border = "rgb(" .. active .. ")"
		end
		if inactive then
			general.col.inactive_border = "rgb(" .. inactive .. ")"
		end
	end
	-- Вид тени: hard — смещённая плашка без размытия (как у Bruteon), soft — обычная размытая; theme — не трогаем.
	local kind = json:match('"windowShadowHard"%s*:%s*"(%a+)"')
	local scol = color("windowShadowColor")
	if kind == "hard" or kind == "soft" or scol then
		decoration.shadow = decoration.shadow or {}
		if kind == "hard" then
			local off = num("windowShadowOffset") or 6
			decoration.shadow.enabled = shadow ~= false
			decoration.shadow.sharp = true
			decoration.shadow.range = 1
			decoration.shadow.render_power = 4
			decoration.shadow.offset = off .. " " .. off
			scol = scol or (palette.foreground or "#000000"):sub(2)
		elseif kind == "soft" then
			decoration.shadow.sharp = false
			decoration.shadow.offset = "0 2"
		end
		if scol then
			local a = kind == "hard" and "ff" or "99"
			decoration.shadow.color = "rgba(" .. scol .. a .. ")"
			decoration.shadow.color_inactive = "rgba(" .. scol .. a .. ")"
		end
	end
	hl.config({ general = general, decoration = decoration })
end

-- Window corners (Customizer → Windows → Window corners, ~/.config/omarchy/customizer/windows.json).
-- A window rule, not decoration.rounding: rules beat the global value and Omarchy's "no gaps"
-- toggle, and tiled windows can stay square so the grid stays seamless (the bar's screen frame
-- already rounds their outer corners). "float" = floating and popped windows, "all", "off".
do
	local f = io.open(home .. "/.config/omarchy/customizer/windows.json", "r")
	local json = f and f:read("*a") or ""
	if f then
		f:close()
	end
	local mode = json:match('"windowRounding"%s*:%s*"(%a+)"') or "float"
	local radius = tonumber(json:match('"windowRadius"%s*:%s*([%d.]+)')) or 16
	local power = tonumber(json:match('"windowRoundingPower"%s*:%s*([%d.]+)')) or 2.5
	-- Окна вплотную (Caelestia → Вариант): углы скругляет рамка, плиточным окнам круглые углы открыли бы обои.
	if mode == "all" and json:match('"windowFlush"%s*:%s*true') then
		mode = "float"
	end
	if mode ~= "off" then
		hl.config({ decoration = { rounding_power = power } })
		if mode == "all" then
			hl.window_rule({ match = { class = ".*" }, rounding = radius })
		else
			hl.window_rule({ match = { float = true }, rounding = radius })
		end
	end
end

-- Раскладка «главное окно и лента» (hypr/tape.lua): включается на столе по Tape.toggle()
if exists(plugin .. "/hypr/tape.lua") then
	dofile(plugin .. "/hypr/tape.lua")
end

-- Клавиши райса: файл keys.lua темы. Он загружается после своих привязок пользователя и потому важнее их; другая тема —
-- файла нет, и привязки прежние.
local keys = state .. "/omarchy/current/theme/keys.lua"
if exists(keys) then
	dofile(keys)
end

-- The animation preset picked in the Customizer.
local anims = state .. "/omarchy-customizer/animations.lua"
if exists(anims) then
	dofile(anims)
end

-- Режим niri (hypr/niri.lua) — после клавиш райса и анимаций: пока он включён, его клавиши и движение столов важнее
if exists(plugin .. "/hypr/niri.lua") then
	dofile(plugin .. "/hypr/niri.lua")
end

-- Blur behind the Customizer overlay itself.
hl.layer_rule({ match = { namespace = "omarchy-customizer" }, blur = true, ignore_alpha = 0.6 })

-- Reading mode (scripts/reading-mode.sh): while ~/.local/state/hypr/reading-mode exists, keep the flat
-- "printed page" look and its shader over everything above, so a config reload doesn't end it.
-- Settings: ~/.config/omarchy/customizer/reading-mode.json (readingFlat, readingAnimations, readingShader).
-- The reading shader comes from ~/.local/state/hypr/reading-page.frag — the script bakes TONE / INVERT / TEXTURE there.
if exists(state .. "/hypr/reading-mode") then
	local f = io.open(home .. "/.config/omarchy/customizer/reading-mode.json", "r")
	local json = f and f:read("*a") or ""
	if f then
		f:close()
	end
	-- a dark page (readingTone dark, or auto with a dark theme) gets a graphite border instead of black
	local tone = json:match('"readingTone"%s*:%s*"([^"]*)"') or "light"
	if tone == "auto" then
		-- light.mode (old themes) or mode = "light" in colors.toml (Omarchy 4.5)
		local light = false
		for _, d in ipairs({ state .. "/omarchy/current/theme", home .. "/.config/omarchy/current/theme" }) do
			local c = io.open(d .. "/colors.toml", "r")
			local toml = c and c:read("*a") or ""
			if c then
				c:close()
			end
			if exists(d .. "/light.mode") or toml:match('\nmode%s*=%s*"light"') or toml:match('^mode%s*=%s*"light"') then
				light = true
			end
		end
		tone = light and "light" or "dark"
	end
	local border = tone == "dark" and "rgba(3a3a3cff)" or "rgba(000000ff)"
	if json:match('"readingFlat"%s*:%s*false') == nil then
		hl.config({
			general = {
				gaps_in = 0,
				gaps_out = 0,
				border_size = 1,
				col = { active_border = border, inactive_border = border },
			},
			decoration = {
				rounding = 0,
				dim_inactive = false,
				blur = { enabled = false },
				shadow = { enabled = false },
			},
		})
		hl.window_rule({ match = { class = ".*" }, rounding = 0 })
	end
	if json:match('"readingAnimations"%s*:%s*true') == nil then
		hl.config({ animations = { enabled = false } })
	end
	local name = json:match('"readingShader"%s*:%s*"([^"]*)"') or "reading"
	local path = nil
	if name == "reading" and exists(state .. "/hypr/reading-page.frag") then
		path = state .. "/hypr/reading-page.frag"
	elseif name ~= "none" and name ~= "" then
		for _, dir in ipairs({ home .. "/.config/omarchy/customizer/shaders", plugin .. "/shaders" }) do
			if exists(dir .. "/" .. name .. ".frag") then
				path = dir .. "/" .. name .. ".frag"
				break
			end
		end
	end
	hl.config({ decoration = { screen_shader = path or "" }, debug = { damage_tracking = 2 } })
end
