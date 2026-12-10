-- Bruteon (Darkkal44, GPL-3.0) — его анимации из hypr/hyprland.lua как есть: окна выскакивают с 80 % с пружинным
-- перелётом (brutal_bounce) и уходят ускорением (md3_accel), прозрачность — md3_standard, столы — сдвигом с
-- замедлением (md3_decel, скорость 4); анимация слоёв выключена — его панели анимируются сами.
hl.config({ animations = { enabled = true } })
hl.curve("md3_standard", { type = "bezier", points = { { 0.2, 0 }, { 0, 1 } } })
hl.curve("md3_decel", { type = "bezier", points = { { 0.05, 0.7 }, { 0.1, 1 } } })
hl.curve("md3_accel", { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })
hl.curve("brutal_bounce", { type = "bezier", points = { { 0.175, 0.885 }, { 0.32, 1.275 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 3, bezier = "brutal_bounce", style = "popin 80%" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3, bezier = "brutal_bounce", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "md3_accel", style = "popin 80%" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "md3_standard" })
hl.animation({ leaf = "layers", enabled = false })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "md3_decel", style = "slide" })
