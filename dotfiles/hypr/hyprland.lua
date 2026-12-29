-- Hyprland config. Wiki: https://wiki.hypr.land/Configuring/Start/

-- colors.lua is written by `theme`.
local configHome = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
package.path = configHome .. "/hypr/?.lua;" .. package.path
 require("colors")

-- Monitors

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "1",
})
hl.monitor({
    output   = "Virtual-1",
    mode     = "1920x1080@60",
    position = "auto",
    scale    = "1",
})
hl.monitor({
    output   = "desc:AOC U34G2G4R3 0x00001E8F",
    mode     = "preferred",
    position = "auto-left",
    scale    = "1",
})
hl.monitor({
    output   = "desc:Dell Inc. DELL U4025QW 5FPGKF4",
    mode     = "5120x2160@30.00Hz",
    position = "auto-right",
    scale    = "1",
})

-- Programs

local terminal    = "foot"
local fileManager = "nautilus"
local menu          = "qs ipc call launcher toggle"

local browser = "firefox"
local browser_private = "firefox --private-window"
local editor = "code"

-- Autostart

hl.on("hyprland.start", function ()
    hl.exec_cmd("systemctl --user start hypridle")
    hl.exec_cmd("bitwarden")
    hl.exec_cmd("qs")
end)

-- Environment (the cursor theme comes from modules/hyprland/home.nix)

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")
hl.env("OZONE_PLATFORM", "wayland")
hl.env("CHROMIUM_FLAGS", "--enable-features=UseOzonePlatform --ozone-platform=wayland --gtk-version=4")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
hl.env("QT_QPA_PLATFORMTHEME_QT6", "gtk3")

-- Look and feel

hl.config({
    general = {
        gaps_in  = 3,
        gaps_out = 6,

        border_size = 2,

        col = {
            active_border   = "rgb("..primary_container..")",
            inactive_border = "rgba("..primary_container.."BB)",
        },

        resize_on_border = true,
        allow_tearing = false,
    },

    decoration = {
        rounding       = 30,
        rounding_power = 1,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = "rgba(1a1a1aee)",
        },

        blur = {
            enabled   = true,
            size      = 3,
            passes    = 1,
            vibrancy  = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },
})

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1.0 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 3.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = false })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3, bezier = "easeOutQuint", style = "slidevert" })

-- Layouts

hl.config({
    dwindle = {
        preserve_split = true,
    },
})

hl.config({
    master = {
        new_status = "slave",
        orientation = "center",
        slave_count_for_center_master = 2,
        mfact = 0.5
    },
})
dofile(os.getenv("HOME") .. "/.config/hypr/custom-layout.lua")
hl.config({ general = { layout = "lua:master-scroll" } })

-- Misc

hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        focus_on_activate = true,
    },
})

-- Input

hl.config({
    input = {
        kb_layout  = "se",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 1,

        sensitivity = 0,

        touchpad = {
            natural_scroll = false,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

-- Keybindings

local mainMod = "SUPER"

-- tmux-session (modules/tmux) reattaches a detached session or starts one.
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal .. " tmux-session"))
local closeWindowBind = hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(terminal .. " bluetui"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd(terminal .. " nmtui"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd(terminal .. " wiremix"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd(browser_private))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(editor))
hl.bind(mainMod .. " + ALT + 1", function()
                 hl.timer(function()
                   hl.dispatch(hl.monitor({ output = "eDP-1", disabled = true }))
                 end, {timeout = 500, type = "oneshot"})
               end)
hl.bind(mainMod .. " + ALT + 2", hl.dsp.exec_cmd("hyprctl reload"))
hl.bind(mainMod .. " + ALT + 0", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen_state({ internal=0, client=2, action="toggle" }))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))

-- Super+F1 passes every key to the focused window until pressed again.
hl.bind(mainMod .. " + F1", hl.dsp.submap("passthrough"))

hl.define_submap("passthrough", function()

    hl.bind(mainMod .. " + F1", hl.dsp.submap("reset"))

end)
for i = 1, 10 do
    local key = i % 10 -- 10 is key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus(({workspace = i, on_current_monitor = true})))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + S",         hl.dsp.exec_cmd("hyprshot -m region"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("hyprshot -m window"))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
-- Navigation in custom-layout.lua's master-scroll layout.
hl.bind("SUPER + up",   hl.dsp.layout("up"),   { repeating = true })
hl.bind("SUPER + down", hl.dsp.layout("down"), { repeating = true })
hl.bind("SUPER + left",  hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + right", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + SHIFT + Return", hl.dsp.layout("promote"))
hl.bind("SUPER + CTRL + left",  hl.dsp.layout("master prev"))
hl.bind("SUPER + CTRL + right", hl.dsp.layout("master next"))
hl.bind("SUPER + mouse_up",   hl.dsp.layout("up"))
hl.bind("SUPER + mouse_down", hl.dsp.layout("down"))

-- Window rules

local suppressMaximizeRule = hl.window_rule({
    -- Ignore apps asking to maximize.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

hl.window_rule({
    -- Fixes dragging in some XWayland apps.
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})
hl.window_rule({
    name  = "float-bitwarden",
    match = { class = "Bitwarden" },

    size  = "1100 800",
    float = true,
})
hl.window_rule({
    name  = "float-xdp-portal",
    match = { class = "xdg-desktop-portal-gtk", title = "Open Folder" },
    size  = "1100 800",

    float = true,
})
hl.window_rule({
    name  = "float-code",
    match = { class = "code", title = "Open Folder" },
    size  = "1100 800",

    float = true,
})
hl.window_rule({
    name  = "float-firefox-pip",
    match = { class = "firefox", title = "Picture-in-Picture" },

    float = true,
})
