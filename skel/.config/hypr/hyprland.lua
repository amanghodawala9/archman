-- @@DISTRO_NAME@@ @@RICE_TITLE@@
--
-- hyprland.lua  what every edition shares: input, shortcuts, window rules
-- theme.lua     the look of this edition: colours, gaps, animations, layout
-- user.lua      yours: loaded last, so anything in it wins
--
-- Reference: https://wiki.hypr.land/configuring/

local terminal    = "kitty"
local browser     = "firefox"
local fileManager = "thunar"
local menu        = "rofi -show drun"

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

---- Environment ----
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("TERMINAL", terminal)
hl.env("BROWSER", browser)
hl.env("EDITOR", "nvim")

hl.on("hyprland.start", function()
    hl.exec_cmd("archman-autostart")
end)

---- Input ----
-- The installer and localectl store the keyboard layout here. To override it,
-- set kb_layout in user.lua.
local function system_keyboard()
    local kb = { XkbLayout = "us", XkbVariant = "", XkbModel = "", XkbOptions = "" }
    local file = io.open("/etc/X11/xorg.conf.d/00-keyboard.conf", "r")
    if file then
        for line in file:lines() do
            local key, value = line:match('^%s*Option%s+"(Xkb%a+)"%s+"([^"]*)"')
            if key then kb[key] = value end
        end
        file:close()
    end
    return kb
end
local kb = system_keyboard()

hl.config({
    input = {
        kb_layout  = kb.XkbLayout,
        kb_variant = kb.XkbVariant,
        kb_model   = kb.XkbModel,
        kb_options = kb.XkbOptions,
        follow_mouse = 1,
        touchpad = { natural_scroll = true },
    },
    misc = {
        disable_hyprland_logo   = true,
        force_default_wallpaper = 0,
        focus_on_activate       = true,
    },
    dwindle = { preserve_split = true },
    master  = { new_status = "slave" },
})
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---- Shortcuts ---- (Super + / shows every one that has a description)
local mod = "SUPER"
local function bind(keys, action, description, opts)
    opts = opts or {}
    opts.description = description
    hl.bind(keys, action, opts)
end
local function run(keys, command, description, opts)
    bind(keys, hl.dsp.exec_cmd(command), description, opts)
end

run(mod .. " + Return",    terminal,              "Terminal")
run(mod .. " + Space",     menu,                  "App launcher")
run(mod .. " + E",         fileManager,           "Files")
run(mod .. " + B",         browser,               "Browser")
run(mod .. " + Tab",       "rofi -show window",   "Switch window")
run(mod .. " + slash",     "archman-keys",         "Show shortcuts")
run(mod .. " + Escape",    "archman-powermenu",    "Power menu")
run(mod .. " + L",         "loginctl lock-session", "Lock screen")
run(mod .. " + N",         "swaync-client -t -sw", "Notifications")
run(mod .. " + V",         "cliphist list | rofi -dmenu -i -p Clipboard -display-columns 2 | cliphist decode | wl-copy", "Clipboard history")
run(mod .. " + period",    "rofi -modi emoji -show emoji", "Emoji picker")
run(mod .. " + W",         "archman-wallpaper pick", "Change wallpaper")
run(mod .. " + SHIFT + N", "archman-nightlight",   "Toggle night light")
run(mod .. " + SHIFT + C", "hyprpicker -a",       "Pick a colour")
run("Print",               "archman-screenshot screen", "Screenshot: whole screen")
run(mod .. " + SHIFT + S", "archman-screenshot region", "Screenshot: region")
run(mod .. " + CTRL + S",  "archman-screenshot edit",   "Screenshot: region, then annotate")

bind(mod .. " + Q",         hl.dsp.window.close(),                     "Close window")
bind(mod .. " + F",         hl.dsp.window.fullscreen(),                "Fullscreen")
bind(mod .. " + T",         hl.dsp.window.float({ action = "toggle" }), "Toggle floating")
bind(mod .. " + P",         hl.dsp.window.pin(),                       "Pin floating window")
bind(mod .. " + J",         hl.dsp.layout("togglesplit"),              "Toggle split direction")
bind(mod .. " + G",         hl.dsp.group.toggle(),                     "Group windows as tabs")
bind(mod .. " + S",         hl.dsp.workspace.toggle_special("magic"),  "Scratchpad")
bind(mod .. " + ALT + S",   hl.dsp.window.move({ workspace = "special:magic" }), "Move window to scratchpad")

for _, dir in ipairs({ "left", "right", "up", "down" }) do
    bind(mod .. " + " .. dir,         hl.dsp.focus({ direction = dir }),       "Focus " .. dir)
    bind(mod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }), "Move window " .. dir)
end
local step = { left = { x = -60, y = 0 }, right = { x = 60, y = 0 }, up = { x = 0, y = -60 }, down = { x = 0, y = 60 } }
for dir, by in pairs(step) do
    bind(mod .. " + CTRL + " .. dir, hl.dsp.window.resize({ x = by.x, y = by.y, relative = true }), "Resize " .. dir, { repeating = true })
end

for i = 1, 10 do
    local key = i % 10
    bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }),       "Workspace " .. i)
    bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), "Move window to workspace " .. i)
end
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- Media keys
local held, locked = { locked = true, repeating = true }, { locked = true }
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume raise"),       held)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume lower"),       held)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"), locked)
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"),  locked)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("swayosd-client --brightness raise"),          held)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("swayosd-client --brightness lower"),          held)
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"),                       locked)
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"),                       locked)
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),                             locked)
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),                         locked)

---- Window rules ----
hl.window_rule({ name = "no-maximize", match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({
    name = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})
hl.window_rule({
    name = "small-tools",
    match = { class = "^(org.pulseaudio.pavucontrol|nm-connection-editor|blueman-manager|org.gnome.Calculator|nwg-look|qt6ct|com.gabm.satty)$" },
    float = true, center = true,
})
hl.window_rule({
    name = "installer",
    match = { class = "^(.*[Cc]alamares.*)$" },
    float = true, center = true, size = "1080 720", opaque = true,
})
hl.window_rule({ name = "pip", match = { title = "^(Picture-in-Picture)$" }, float = true, pin = true })

require("theme")
pcall(require, "user")
