-- Cozy Room (свой пиксельный райс, omarchy-rices/room): всё мягко и неспешно — окна выплывают снизу с лёгким
-- затуханием, как записка, которую кладут на стол; закрываются тихим затуханием; столы листаются, как страницы книги.
hl.config({ animations = { enabled = true } })
hl.curve("roomsoft", { type = "bezier", points = { { 0.22, 1 }, { 0.36, 1 } } })
hl.curve("roomease", { type = "bezier", points = { { 0.45, 0 }, { 0.55, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 4, bezier = "roomease" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.5, bezier = "roomsoft", style = "slide bottom" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "roomease", style = "popin 92%" })
hl.animation({ leaf = "fade", enabled = true, speed = 4, bezier = "roomease" })
hl.animation({ leaf = "border", enabled = true, speed = 5, bezier = "roomease" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.5, bezier = "roomsoft", style = "slide bottom" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "roomease", style = "slidefade 20%" })
