-- Neon: glowing gradient borders and columns that scroll sideways.
hl.config({
    general = {
        gaps_in = 4, gaps_out = 10, border_size = 2, layout = "scrolling",
        resize_on_border = true,
        col = {
            active_border   = { colors = { "rgba(@@CYAN@@ff)", "rgba(@@BLUE@@ff)", "rgba(@@MAGENTA@@ff)", "rgba(@@RED@@ff)" }, angle = 45 },
            inactive_border = "rgba(@@SURFACE@@ff)",
        },
    },
    scrolling = { fullscreen_on_one_column = true, column_width = 0.6 },
    decoration = {
        rounding = @@ROUNDING@@, inactive_opacity = 0.92,
        shadow = { enabled = true, range = 24, render_power = 2, color = "rgba(@@BLUE@@66)", color_inactive = "rgba(00000066)" },
        blur   = { enabled = true, size = 5, passes = 3, vibrancy = 0.35, contrast = 1.1, popups = true },
    },
})

hl.curve("snap",   { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.animation({ leaf = "windows",     enabled = true, speed = 3.5, bezier = "snap", style = "slide" })
hl.animation({ leaf = "border",      enabled = true, speed = 4,   bezier = "snap" })
hl.animation({ leaf = "fade",        enabled = true, speed = 3,   bezier = "snap" })
hl.animation({ leaf = "layers",      enabled = true, speed = 3,   bezier = "snap", style = "slide" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 4,   bezier = "snap", style = "slidefadevert 20%" })

hl.layer_rule({ name = "blur-ui", match = { namespace = "^(waybar|rofi|swaync-control-center|swaync-notification-window)$" }, blur = true, ignore_alpha = 0.3 })

-- Move along and resize the columns
hl.bind("SUPER + bracketleft",  hl.dsp.layout("move -col"),       { description = "Scroll one column left" })
hl.bind("SUPER + bracketright", hl.dsp.layout("move +col"),       { description = "Scroll one column right" })
hl.bind("SUPER + R",            hl.dsp.layout("colresize +conf"), { description = "Cycle column width" })
