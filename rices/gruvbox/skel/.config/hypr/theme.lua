-- Retro: square, solid and quick. No blur or shadows, so it suits old laptops too.
hl.config({
    general = {
        gaps_in = 3, gaps_out = 6, border_size = 3, layout = "master",
        resize_on_border = true,
        col = { active_border = "rgba(@@ACCENT@@ff)", inactive_border = "rgba(@@SURFACE@@ff)" },
    },
    master = { mfact = 0.58 },
    decoration = {
        rounding = @@ROUNDING@@,
        shadow = { enabled = false },
        blur   = { enabled = false },
    },
})

hl.curve("quick", { type = "bezier", points = { { 0.2, 0.9 }, { 0.3, 1 } } })
hl.animation({ leaf = "windows",    enabled = true, speed = 2,   bezier = "quick", style = "popin 95%" })
hl.animation({ leaf = "border",     enabled = true, speed = 2,   bezier = "quick" })
hl.animation({ leaf = "fade",       enabled = true, speed = 1.5, bezier = "quick" })
hl.animation({ leaf = "layers",     enabled = true, speed = 2,   bezier = "quick", style = "slide" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2,   bezier = "quick", style = "slidevert" })

hl.bind("SUPER + M",         hl.dsp.layout("swapwithmaster master"), { description = "Make this the main window" })
hl.bind("SUPER + SHIFT + M", hl.dsp.layout("orientationcycle left top"), { description = "Change the main window's side" })
