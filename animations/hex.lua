-- HEX (свой райс): терминальная резкость — окна встают сразу, почти без роста и без пружин, закрываются мгновенно, столы
-- сдвигаются коротко, как смена окна в tmux.
hl.config({ animations = { enabled = true } })
hl.curve("hexIn", { type = "bezier", points = { { 0.05, 0.95 }, { 0.1, 1 } } })
hl.curve("hexOut", { type = "bezier", points = { { 0.6, 0 }, { 0.9, 0.4 } } })
hl.animation({ leaf = "global", enabled = true, speed = 2, bezier = "hexIn" })
hl.animation({ leaf = "windows", enabled = true, speed = 1.8, bezier = "hexIn", style = "popin 97%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 0.9, bezier = "hexOut", style = "popin 98%" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.2, bezier = "hexIn" })
hl.animation({ leaf = "border", enabled = true, speed = 1.5, bezier = "hexIn" })
hl.animation({ leaf = "borderangle", enabled = false })
hl.animation({ leaf = "layers", enabled = true, speed = 1.5, bezier = "hexIn", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.7, bezier = "hexIn", style = "slidefade 6%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 1.7, bezier = "hexIn", style = "slidefadevert 6%" })
