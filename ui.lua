-- Native surfaces that are not webview panels, styled to match them: the hs.alert toasts used by
-- every tool and the hs.chooser pickers (Twistia, Snipstia). Call UI.start() once from init.lua.
local Panel = require("panel")
local UI = {}

local FONT = ".AppleSystemUIFont"

local function isDark()
  local t = Panel.theme()
  if t == "auto" then return hs.host.interfaceStyle() == "Dark" end
  return t == "dark"
end

-- Resolve the user's choice for native alerts too, including Lexstia's OCR preview.
function UI.refresh()
  local dark = isDark()
  hs.alert.defaultStyle = {
    strokeWidth = 1,
    strokeColor = { hex = dark and "#424C57" or "#CBD5E1" },
    fillColor = { hex = dark and "#18181B" or "#FFFFFF", alpha = 0.98 },
    textColor = { hex = dark and "#FAFAFA" or "#0F172A" },
    textFont = FONT, textSize = 14, radius = 14, padding = 14,
    atScreenEdge = 0, fadeInDuration = 0.12, fadeOutDuration = 0.18,
    textStyle = { paragraphStyle = { alignment = "center", lineSpacing = 3 } },
  }
end

function UI.start()
  UI.refresh()
  require("native").start()
  if hs.distributednotifications then
    UI.appearanceWatcher = hs.distributednotifications.new(function()
      if Panel.theme() == "auto" then UI.refresh() end
    end, "AppleInterfaceThemeChangedNotification"):start()
  end
end

-- Theme a chooser right before it is shown, so it follows the light/dark switch.
function UI.styleChooser(ch)
  if not ch then return ch end
  local dark = isDark()
  ch:bgDark(dark)
  ch:fgColor({ hex = dark and "#FAFAFA" or "#0F172A" })
  ch:subTextColor({ hex = dark and "#B4BDC9" or "#475569" })
  return ch
end

return UI
