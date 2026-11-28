-- Handheld (свой пиксельный райс, omarchy-rices/handheld): как экран карманной консоли — без плавности. Окна появляются
-- рывком (popin 85 % на резкой ступеньке), закрываются так же, столы листаются целиком без затухания, как экраны игры.
hl.config({ animations = { enabled = true } })
hl.curve("hhstep", { type = "bezier", points = { { 0.9, 0 }, { 0.1, 1 } } })
hl.curve("hhsnap", { type = "bezier", points = { { 0.1, 1 }, { 0.1, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 2, bezier = "hhstep" })
hl.animation({ leaf = "windows", enabled = true, speed = 1.8, bezier = "hhstep", style = "popin 85%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.2, bezier = "hhsnap", style = "popin 85%" })
hl.animation({ leaf = "fade", enabled = false })
hl.animation({ leaf = "border", enabled = true, speed = 1, bezier = "hhsnap" })
hl.animation({ leaf = "layers", enabled = true, speed = 1.6, bezier = "hhstep", style = "popin 90%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2.2, bezier = "hhstep", style = "slide" })
