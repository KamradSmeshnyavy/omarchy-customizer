-- Nodes (по видео u/Sturdy_Individual): коротко и без пружин — окно проступает за ~130 мс, чуть вырастая; столы сменяются
-- проявлением со сдвигом на пятую часть экрана.
hl.config({ animations = { enabled = true } })
hl.curve("ndOut", { type = "bezier", points = { { 0.2, 0.8 }, { 0.2, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 1.8, bezier = "ndOut" })
hl.animation({ leaf = "windows", enabled = true, speed = 1.8, bezier = "ndOut", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.2, bezier = "ndOut", style = "popin 94%" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.4, bezier = "ndOut" })
hl.animation({ leaf = "border", enabled = false })
hl.animation({ leaf = "borderangle", enabled = false })
hl.animation({ leaf = "layers", enabled = true, speed = 1.4, bezier = "ndOut", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.8, bezier = "ndOut", style = "slidefade 20%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 1.8, bezier = "ndOut", style = "slidefadevert 10%" })
