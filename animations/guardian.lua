-- Guardian (свой райс по мотивам Destiny 2): как меню игры — окно проступает и чуть подъезжает вперёд, без пружин и отскока;
-- закрывается быстрее, чем открывается; столы сдвигаются, как вкладки верхней навигации.
hl.config({ animations = { enabled = true } })
hl.curve("gdIn", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.curve("gdOut", { type = "bezier", points = { { 0.4, 0 }, { 1, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 3, bezier = "gdIn" })
hl.animation({ leaf = "windows", enabled = true, speed = 3.2, bezier = "gdIn", style = "popin 94%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.4, bezier = "gdOut", style = "popin 97%" })
hl.animation({ leaf = "fade", enabled = true, speed = 2.4, bezier = "gdIn" })
hl.animation({ leaf = "border", enabled = true, speed = 2.5, bezier = "gdIn" })
hl.animation({ leaf = "borderangle", enabled = false })
hl.animation({ leaf = "layers", enabled = true, speed = 2.4, bezier = "gdIn", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.2, bezier = "gdIn", style = "slidefade 12%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3, bezier = "gdIn", style = "slidefadevert 10%" })
