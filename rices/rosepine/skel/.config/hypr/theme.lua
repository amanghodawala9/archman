-- Rosewood: wide gaps and frosted glass over a dock at the bottom.
hl.config({
    general = {
        gaps_in = 8, gaps_out = 22, border_size = 1, layout = "dwindle",
        resize_on_border = true,
        col = {
            active_border   = { colors = { "rgba(@@ACCENT@@cc)", "rgba(@@ACCENT2@@cc)" }, angle = 120 },
            inactive_border = "rgba(@@OVERLAY@@66)",
        },
    },
    decoration = {
        rounding = @@ROUNDING@@, rounding_power = 3, active_opacity = 0.98, inactive_opacity = 0.88,
        shadow = { enabled = true, range = 34, render_power = 3, offset = { 0, 10 }, color = "rgba(00000077)" },
        blur   = { enabled = true, size = 9, passes = 4, vibrancy = 0.15, noise = 0.03, popups = true },
    },
})

hl.curve("glide", { type = "bezier", points = { { 0.25, 0.8 }, { 0.25, 1 } } })
hl.curve("drift", { type = "spring", mass = 1.2, stiffness = 150, damping = 24 })
hl.animation({ leaf = "windows",    enabled = true, speed = 6, spring = "drift", style = "popin 70%" })
hl.animation({ leaf = "border",     enabled = true, speed = 8, bezier = "glide" })
hl.animation({ leaf = "fade",       enabled = true, speed = 6, bezier = "glide" })
hl.animation({ leaf = "layers",     enabled = true, speed = 5, bezier = "glide", style = "slide bottom" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 7, bezier = "glide", style = "slidefade 30%" })

hl.layer_rule({ name = "blur-ui", match = { namespace = "^(waybar|rofi|swaync-control-center|swaync-notification-window)$" }, blur = true, ignore_alpha = 0.2 })
