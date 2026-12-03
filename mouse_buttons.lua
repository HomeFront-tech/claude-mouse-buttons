-- Mouse buttons (Hammerspoon module): spare mouse buttons that do a job of their own.
--   claudeButton  opens a new Claude Code session in a new Terminal window
--   enterButton   presses Return (send what was just dictated without reaching for the keyboard)
--   talkButton    holds a key for as long as the button is held (push-to-talk for a dictation app)
--
--   MouseButtons = dofile(os.getenv("HOME") .. "/.hammerspoon/mouse-buttons/mouse_buttons.lua").start({
--     claudeButton = 3,      -- counted from 1 like mouse makers do: 3 wheel click, 4 and 5 the thumb buttons
--     enterButton = 4,       -- leave any of them out to switch it off
--     talkButton = 5,
--     talkKey = "f18",       -- the key the talk button holds; set the same key in your dictation app
--     folder = "~",          -- where the session opens
--     remote = false,        -- true: Remote Control on, so the session can be driven from the Claude app
--     skip = { "com.example.game" }, -- apps that keep the buttons for themselves (bundle ids)
--   })
--
-- These buttons then belong to this module: their clicks no longer reach the app in front (no
-- Back in a browser). Every other button is left alone. Needs Accessibility for Hammerspoon;
-- until that is switched on it keeps trying and starts by itself once it is.

local M = { DEBOUNCE = 1.5 }
local HOME = os.getenv("HOME") or ""
local DIR = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."

-- Keys a mouse button must never hold: a held modifier changes every click and key press made
-- meanwhile, and macOS drops a posted modifier as soon as the mouse moves.
local MODIFIER = {
  cmd = true, rightcmd = true, alt = true, rightalt = true, ctrl = true, rightctrl = true,
  shift = true, rightshift = true, fn = true, capslock = true,
}

-- The decision, kept apart from Hammerspoon so tests/run.lua can check it.
-- state: { passing = buttons whose press went to the app in front, lastFire = when a session last opened }
-- Returns swallow, action ("claude", "enter", "talkDown", "talkUp" or nil).
function M.decide(state, cfg, number, down, frontBundle, now)
  local action = cfg.actions[number]
  if not action then return false, nil end
  state.passing = state.passing or {}
  if not down then
    -- The release goes wherever its press went, even if another app came to the front meanwhile.
    if state.passing[number] then state.passing[number] = nil; return false, nil end
    return true, action == "talk" and "talkUp" or nil
  end
  if frontBundle ~= nil and cfg.skip[frontBundle] == true then
    state.passing[number] = true
    return false, nil
  end
  if action == "talk" then return true, "talkDown" end
  if action == "claude" then
    -- One window per press: a bouncing switch or a double press opens one session, not two.
    if state.lastFire and now - state.lastFire < M.DEBOUNCE then return true, nil end
    state.lastFire = now
  end
  return true, action
end

-- Left and right click can never be taken; anything else that isn't a button number is off.
local function number(button)
  button = math.tointeger(button)
  return (button and button >= 3 and button <= 32) and button - 1 or nil
end

-- The key the talk button holds, or nil when it can't be used (not text, or a modifier).
function M.talkKey(key)
  if type(key) ~= "string" then return nil end
  key = key:lower()
  if key == "" or MODIFIER[key] then return nil end
  return key
end

function M.config(opts)
  opts = opts or {}
  local cfg = { actions = {}, skip = {} }
  cfg.talkKey = M.talkKey(opts.talkKey)
  -- If two jobs name the same button, the later one in this list wins: Return over a stray new
  -- window, and both over a talk key.
  for _, pair in ipairs({
    { "talk", cfg.talkKey and opts.talkButton or nil },
    { "claude", opts.claudeButton },
    { "enter", opts.enterButton },
  }) do
    local n = number(pair[2])
    if n then cfg.actions[n] = pair[1] end
  end
  for _, id in ipairs(opts.skip or {}) do cfg.skip[id] = true end
  cfg.folder = (opts.folder or "~"):gsub("^~", HOME)
  cfg.remote = opts.remote == true
  cfg.runDir = opts.runDir or (DIR .. "/run")
  return cfg
end

local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

-- What Terminal runs in the new window.
function M.script(cfg)
  return table.concat({
    "#!/bin/bash",
    "# Written by mouse_buttons.lua at each start; edit the options in ~/.hammerspoon/init.lua instead.",
    "cd " .. quote(cfg.folder) .. " || { echo 'Folder not found: '" .. quote(cfg.folder) .. "; exit 1; }",
    "# Terminal's own PATH can miss the folders Claude Code installs into.",
    'PATH="$PATH:$HOME/.local/bin:$HOME/.claude/local:/opt/homebrew/bin:/usr/local/bin"',
    "if ! command -v claude >/dev/null 2>&1; then",
    "  echo 'Claude Code was not found. Install it first: https://claude.com/claude-code'",
    "  exit 1",
    "fi",
    "exec claude" .. (cfg.remote and " --remote-control" or ""),
    "",
  }, "\n")
end

local function log(text)
  local f = io.open(HOME .. "/Library/Logs/mouse-buttons.log", "a")
  if f then f:write(os.date("%Y-%m-%d %H:%M:%S "), text, "\n"); f:close() end
end

-- Opening a .command file gives a new Terminal window without scripting Terminal, so no
-- "Hammerspoon wants to control Terminal" permission is needed.
function M.open()
  local task = hs.task.new("/usr/bin/open", function(code, _, err)
    if code ~= 0 then log("could not open Terminal: " .. tostring(err)) end
  end, { "-a", "Terminal", M.command })
  if not task or not task:start() then log("could not start /usr/bin/open") end
  log("opened a Claude Code session in " .. M.cfg.folder)
end

-- A plain Return, with no modifiers even if one is held on the keyboard.
function M.enter()
  hs.eventtap.event.newKeyEvent({}, "return", true):post()
  hs.eventtap.event.newKeyEvent({}, "return", false):post()
end

-- The talk key goes down with the button and comes up with it.
function M.talkDown()
  if M.talking then return end
  M.talking = true
  hs.eventtap.event.newKeyEvent({}, M.cfg.talkKey, true):post()
end

function M.talkUp()
  if not M.talking then return end
  M.talking = false
  hs.eventtap.event.newKeyEvent({}, M.cfg.talkKey, false):post()
end

-- What each action does. A new action needs a line here, a pair in M.config and tests.
M.run = { claude = M.open, enter = M.enter, talkDown = M.talkDown, talkUp = M.talkUp }

local function listen()
  local types, prop = hs.eventtap.event.types, hs.eventtap.event.properties.mouseEventButtonNumber
  M.tap = hs.eventtap.new({ types.otherMouseDown, types.otherMouseUp }, function(e)
    local ok, swallow, action = pcall(function()
      local front = hs.application.frontmostApplication()
      return M.decide(M.state, M.cfg, e:getProperty(prop), e:getType() == types.otherMouseDown,
        front and front:bundleID() or nil, hs.timer.secondsSinceEpoch())
    end)
    if not ok then log("error: " .. tostring(swallow)); return false end
    -- Off the event path: the click must never wait on Terminal or on the key press.
    local run = action and M.run[action]
    if run then hs.timer.doAfter(0, run) end
    return swallow
  end)
  M.tap:start()
end

function M.start(opts)
  M.stop()
  M.cfg, M.state = M.config(opts), {}
  if opts and opts.talkButton and not M.cfg.talkKey then
    log("talk button is off: talkKey must be a plain key such as \"f18\", not a modifier")
  end
  if next(M.cfg.actions) == nil then log("no usable button set; off"); return M end
  -- A key name Hammerspoon doesn't know would fail at every press; say so once and drop it.
  if M.cfg.talkKey and not hs.keycodes.map[M.cfg.talkKey] then
    log("talk button is off: Hammerspoon has no key called \"" .. M.cfg.talkKey .. "\"")
    for n, action in pairs(M.cfg.actions) do if action == "talk" then M.cfg.actions[n] = nil end end
    M.cfg.talkKey = nil
    if next(M.cfg.actions) == nil then return M end
  end
  os.execute("mkdir -p " .. quote(M.cfg.runDir))
  M.command = M.cfg.runDir .. "/new-claude-session.command"
  local f = io.open(M.command, "w")
  if not f then log("could not write " .. M.command); return M end
  f:write(M.script(M.cfg)); f:close()
  os.execute("chmod +x " .. quote(M.command))
  -- macOS switches a slow event tap off without a word, and Accessibility may be granted
  -- after start: look every few seconds and (re)start the tap when it should be on. The tap
  -- itself is the test: a Hammerspoon that was running when Accessibility was granted can go
  -- on answering "not trusted" while its taps work.
  local told = false
  local function check()
    if not M.tap then listen() elseif not M.tap:isEnabled() then M.tap:start() end
    local on = M.tap:isEnabled()
    -- A tap that was switched off may have missed the release: never leave the talk key down.
    if not on then M.talkUp() end
    if on and told ~= "on" then
      told = "on"
      for n, action in pairs(M.cfg.actions) do
        log("mouse button " .. (n + 1) .. " = " .. action .. (action == "talk" and " (holds " .. M.cfg.talkKey .. ")" or ""))
      end
    elseif not on and told ~= "off" then
      told = "off"; log("waiting for Accessibility (System Settings > Privacy & Security > Accessibility > Hammerspoon)")
    end
  end
  check()
  M.watch = hs.timer.doEvery(5, check)
  return M
end

function M.stop()
  if M.talking then pcall(M.talkUp) end
  if M.watch then M.watch:stop(); M.watch = nil end
  if M.tap then M.tap:stop(); M.tap = nil end
  return M
end

return M
