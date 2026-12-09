-- Mono (по мотивам agridyne/dotfiles-dt, KDE Plasma): как KWin по умолчанию — окна появляются и исчезают эффектом
-- Scale (лёгкое увеличение из 90 % с затуханием), столы переключаются горизонтальным сдвигом Slide, всё коротко.
hl.config({ animations = { enabled = true } })
hl.curve("kwin", { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1 } } })
hl.curve("kwinOut", { type = "bezier", points = { { 0.4, 0 }, { 1, 1 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 3, bezier = "kwin", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.5, bezier = "kwinOut", style = "popin 90%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, bezier = "kwin" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "kwin" })
hl.animation({ leaf = "layers", enabled = true, speed = 2.5, bezier = "kwin", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "kwin", style = "slide" })
