-- Shows the number of every spare mouse button you press, for one minute. Listen-only: the
-- press still does whatever it did before. Left and right click are never shown.
--
-- Run it in the Hammerspoon Console (Hammerspoon's menu > Console...), after install.sh:
--   dofile(os.getenv("HOME") .. "/.hammerspoon/mouse-buttons/which-button.lua")
--
-- The number shown is the one install.sh wants (counted from 1: 3 is the wheel click). A button
-- that shows nothing is handled inside the mouse or by its maker's software, and can't be used.
if WhichButton then WhichButton.stop() end
WhichButton = {}
local types, prop = hs.eventtap.event.types, hs.eventtap.event.properties.mouseEventButtonNumber
WhichButton.tap = hs.eventtap.new({ types.otherMouseDown }, function(e)
  local n = e:getProperty(prop) + 1 -- macOS counts from 0
  hs.alert.show("Button " .. n, 1.5)
  print("which-button: button " .. n)
  return false
end)
function WhichButton.stop()
  pcall(function() WhichButton.tap:stop() end)
  pcall(function() WhichButton.timer:stop() end)
  WhichButton = nil
end
WhichButton.tap:start()
WhichButton.timer = hs.timer.doAfter(60, function()
  if WhichButton then WhichButton.stop(); hs.alert.show("Button finder off", 1.5) end
end)
hs.alert.show("Press a mouse button (60 seconds)", 2)
