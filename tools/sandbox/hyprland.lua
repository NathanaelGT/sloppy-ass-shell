package.path = os.getenv("HOME") .. "/.config/hypr/?.lua;" .. package.path
package.loaded["hyprland.execs"] = true
package.loaded["hyprland.monitors"] = true

hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "1920x0", scale = 1 })

dofile(os.getenv("HOME") .. "/.config/hypr/hyprland.lua")

hl.config({
  ecosystem = { no_donation_nag = true, no_update_news = true },
  misc = { disable_watchdog_warning = true },
})
