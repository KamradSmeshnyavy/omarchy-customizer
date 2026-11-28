-- Quest (свой пиксельный райс, omarchy-rices/quest): окна раскрываются, как диалог ролевой игры, — быстро
-- вырастают из середины (popin 40 %) с маленьким перелётом и щелчком; закрываются схлопыванием без перелёта.
-- Столы меняются, как экраны карты, — сдвигом целиком; слои (меню, панели) — коротким появлением.
hl.config({ animations = { enabled = true } })
hl.curve("questpop", { type = "bezier", points = { { 0.2, 1.4 }, { 0.4, 1 } } })
hl.curve("questsnap", { type = "bezier", points = { { 0.6, 0 }, { 1, 1 } } })
hl.curve("questmap", { type = "bezier", points = { { 0.7, 0 }, { 0.3, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 3, bezier = "questmap" })
hl.animation({ leaf = "windows", enabled = true, speed = 2.6, bezier = "questpop", style = "popin 40%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.6, bezier = "questsnap", style = "popin 40%" })
hl.animation({ leaf = "fade", enabled = true, speed = 2, bezier = "questsnap" })
hl.animation({ leaf = "border", enabled = true, speed = 2, bezier = "questsnap" })
hl.animation({ leaf = "layers", enabled = true, speed = 2.4, bezier = "questpop", style = "popin 60%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.4, bezier = "questmap", style = "slide" })
