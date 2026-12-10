-- Standalone Hyprcards integration for Hyprland (~/.config/hypr/hyprland.lua)

-- Start the background popup host once at session login (optional: `hyprcards open`
-- also auto-starts the daemon on first use).
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprcards daemon")
end)

-- Open or toggle Hyprcards pages directly from keyboard shortcuts:
hl.bind("SUPER + CTRL + ALT + K", hl.dsp.exec_cmd("hyprcards toggle"))
hl.bind("SUPER + CTRL + ALT + C", hl.dsp.exec_cmd("hyprcards open edit"))
hl.bind("SUPER + CTRL + ALT + L", hl.dsp.exec_cmd("hyprcards open library"))
hl.bind("SUPER + CTRL + ALT + S", hl.dsp.exec_cmd("hyprcards open settings"))
