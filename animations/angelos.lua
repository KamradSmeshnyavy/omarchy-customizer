-- AngelOS (порт angelOS by MixaDoDs, MIT; omarchy-rices/angelos) — по его niri/cfg/animation.kdl. У него окна
-- появляются и исчезают пиксельным дизером Байера (свои шейдеры niri, 120 / 160 мс, линейно) — в Hyprland
-- шейдеров анимации нет, ближе всего короткий линейный popin без затухания; смена стола — его 224 мс с кривой
-- cubic-bezier(0.3, 0, 0.15, 1).
hl.config({ animations = { enabled = true } })
hl.curve("angws", { type = "bezier", points = { { 0.3, 0 }, { 0.15, 1 } } })
hl.curve("anglin", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 2, bezier = "angws" })
hl.animation({ leaf = "windows", enabled = true, speed = 1.2, bezier = "anglin", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.6, bezier = "anglin", style = "popin 92%" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.2, bezier = "anglin" })
hl.animation({ leaf = "border", enabled = true, speed = 1, bezier = "anglin" })
hl.animation({ leaf = "layers", enabled = true, speed = 1.6, bezier = "angws", style = "popin 95%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2.24, bezier = "angws", style = "slide" })
