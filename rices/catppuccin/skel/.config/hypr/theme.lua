-- Mocha: floating, rounded, unhurried.
hl.config({
    general = {
        gaps_in = 5, gaps_out = 12, border_size = 2, layout = "dwindle",
        resize_on_border = true,
        col = {
            active_border   = { colors = { "rgba(@@ACCENT@@ff)", "rgba(@@BLUE@@ff)" }, angle = 45 },
            inactive_border = "rgba(@@SURFACE@@ff)",
        },
    },
    decoration = {
        rounding = @@ROUNDING@@, rounding_power = 2.4, inactive_opacity = 0.96,
        shadow = { enabled = true, range = 18, render_power = 3, color = "rgba(11111b99)" },
        blur   = { enabled = true, size = 6, passes = 3, vibrancy = 0.2, popups = true },
    },
})

hl.curve("soft",  { type = "bezier", points = { { 0.22, 1 }, { 0.36, 1 } } })
hl.curve("bouncy", { type = "spring", mass = 1, stiffness = 210, damping = 21 })
hl.animation({ leaf = "windows",    enabled = true, speed = 5, spring = "bouncy", style = "popin 85%" })
hl.animation({ leaf = "border",     enabled = true, speed = 6, bezier = "soft" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "soft" })
hl.animation({ leaf = "layers",     enabled = true, speed = 4, bezier = "soft", style = "popin 92%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "soft", style = "slide" })

hl.layer_rule({ name = "blur-ui", match = { namespace = "^(rofi|swaync-control-center|swaync-notification-window)$" }, blur = true, ignore_alpha = 0.4 })
