-- Wired (по мотивам erdajt/hyprdots): быстрый «popin» окон на 3 %, мягкое появление, столы — затуханием,
-- спецстол выезжает сверху. Кривые резкого старта и плавного хвоста (swiftIn / swiftOut).
hl.config({ animations = { enabled = true } })
hl.curve("wiredIn", { type = "bezier", points = { { 0.1, 0.9 }, { 0.2, 1.0 } } })
hl.curve("wiredOut", { type = "bezier", points = { { 0.3, 0 }, { 0.1, 1 } } })
hl.curve("wiredInOut", { type = "bezier", points = { { 0.4, 0 }, { 0.2, 1 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 2.8, bezier = "wiredOut", style = "popin 3%" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 2.5, bezier = "wiredIn" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.2, bezier = "wiredOut" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.6, bezier = "wiredInOut", style = "fade" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.0, bezier = "wiredOut", style = "slidevert" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.8, bezier = "wiredIn" })
hl.animation({ leaf = "layers", enabled = true, speed = 2.5, bezier = "wiredInOut" })
hl.animation({ leaf = "borderangle", enabled = false })
