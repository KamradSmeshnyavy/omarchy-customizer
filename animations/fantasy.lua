-- Fantasy (свой пиксельный райс, omarchy-rices/fantasy): как окна редактора фэнтези-консоли — короткие ступенчатые
-- движения без затухания: окна выпрыгивают из центра (popin 80 %), столы листаются вкладками вбок, слои — быстро.
hl.config({ animations = { enabled = true } })
hl.curve("fxstep", { type = "bezier", points = { { 0.7, 0 }, { 0.2, 1.2 } } })
hl.curve("fxsnap", { type = "bezier", points = { { 0.1, 1 }, { 0.1, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 2, bezier = "fxstep" })
hl.animation({ leaf = "windows", enabled = true, speed = 2, bezier = "fxstep", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.2, bezier = "fxsnap", style = "popin 80%" })
hl.animation({ leaf = "fade", enabled = false })
hl.animation({ leaf = "border", enabled = true, speed = 1, bezier = "fxsnap" })
hl.animation({ leaf = "layers", enabled = true, speed = 1.8, bezier = "fxstep", style = "popin 90%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2.4, bezier = "fxstep", style = "slide" })
