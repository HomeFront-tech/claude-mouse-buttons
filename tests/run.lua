-- Tests for mouse_buttons.lua's decisions. No Hammerspoon, no mouse, no Terminal: safe any time.
--   lua tests/run.lua
local ROOT = arg[0]:match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/mouse_buttons.lua")
local passed, failed = 0, 0
local function check(name, ok)
  if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name) end
end

local cfg = M.config({ claudeButton = 4, enterButton = 6, folder = "~/dev", remote = true, skip = { "com.example.game" } })
check("button 4 is macOS button 3", cfg.actions[3] == "claude")
check("button 6 is macOS button 5", cfg.actions[5] == "enter")
check("folder ~ expands", cfg.folder == os.getenv("HOME") .. "/dev")
check("left click can't be taken", next(M.config({ claudeButton = 1 }).actions) == nil)
check("right click can't be taken", next(M.config({ enterButton = 2 }).actions) == nil)
check("no button means off", next(M.config({}).actions) == nil)
check("a word for a button means off", next(M.config({ claudeButton = "five" }).actions) == nil)
check("the same button for both presses Return", M.config({ claudeButton = 4, enterButton = 4 }).actions[3] == "enter")

local s = {}
local swallow, action = M.decide(s, cfg, 3, true, "com.google.Chrome", 100)
check("press opens a session and is kept from the app", swallow and action == "claude")
swallow, action = M.decide(s, cfg, 3, false, "com.google.Chrome", 100.1)
check("release is kept from the app and does nothing", swallow and not action)
swallow, action = M.decide(s, cfg, 3, true, "com.google.Chrome", 100.5)
check("a second press right away opens nothing but is still kept", swallow and not action)
M.decide(s, cfg, 3, false, "com.google.Chrome", 100.6)
swallow, action = M.decide(s, cfg, 3, true, nil, 102.5)
check("a press later opens another session", swallow and action == "claude")
M.decide(s, cfg, 3, false, nil, 102.6)

swallow, action = M.decide(s, cfg, 5, true, "com.google.Chrome", 150)
check("the Return button presses Return and is kept from the app", swallow and action == "enter")
swallow, action = M.decide(s, cfg, 5, false, "com.google.Chrome", 150.05)
check("its release does nothing", swallow and not action)
swallow, action = M.decide(s, cfg, 5, true, "com.google.Chrome", 150.2)
check("Return can be pressed again right away", swallow and action == "enter")
M.decide(s, cfg, 5, false, "com.google.Chrome", 150.3)

swallow, action = M.decide(s, cfg, 4, true, "com.google.Chrome", 200)
check("a button with no job is left alone", not swallow and not action)
swallow, action = M.decide(s, cfg, 2, true, "com.google.Chrome", 200)
check("the wheel click is left alone when it has no job", not swallow and not action)

swallow, action = M.decide(s, cfg, 3, true, "com.example.game", 300)
check("a skipped app keeps the press", not swallow and not action)
swallow, action = M.decide(s, cfg, 5, true, "com.example.game", 300.1)
check("and the Return button's press", not swallow and not action)
swallow, action = M.decide(s, cfg, 3, false, "com.google.Chrome", 300.2)
check("and the release, even after an app switch", not swallow and not action)
swallow, action = M.decide(s, cfg, 5, false, "com.google.Chrome", 300.3)
check("each button remembers its own press", not swallow and not action)
swallow, action = M.decide(s, cfg, 3, true, "com.google.Chrome", 300.4)
check("a skipped press doesn't count toward the double-press guard", swallow and action == "claude")

-- The talk button: holds a key while it is held.
local talk = M.config({ claudeButton = 3, enterButton = 4, talkButton = 5, talkKey = "F18", skip = { "com.example.game" } })
check("talk button 5 is macOS button 4", talk.actions[4] == "talk")
check("the talk key is lower-cased", talk.talkKey == "f18")
check("no talk key means no talk button", M.config({ talkButton = 5 }).actions[4] == nil)
check("a modifier can't be the talk key", M.config({ talkButton = 5, talkKey = "fn" }).actions[4] == nil)
check("nor can shift", M.talkKey("Shift") == nil)
check("nor a number", M.talkKey(18) == nil)
check("nor nothing", M.talkKey("") == nil)
check("Return wins a button shared with talk", M.config({ talkButton = 4, talkKey = "f18", enterButton = 4 }).actions[3] == "enter")
check("a session wins a button shared with talk", M.config({ talkButton = 3, talkKey = "f18", claudeButton = 3 }).actions[2] == "claude")

local t = {}
swallow, action = M.decide(t, talk, 4, true, "com.google.Chrome", 400)
check("talk press holds the key and is kept from the app", swallow and action == "talkDown")
swallow, action = M.decide(t, talk, 4, false, "com.google.Chrome", 403)
check("talk release lets the key go and is kept from the app", swallow and action == "talkUp")
swallow, action = M.decide(t, talk, 4, true, "com.google.Chrome", 403.1)
check("talk can be pressed again right away", swallow and action == "talkDown")
swallow, action = M.decide(t, talk, 4, false, "com.apple.Terminal", 404)
check("the release ends the hold even after an app switch", swallow and action == "talkUp")
swallow, action = M.decide(t, talk, 4, true, "com.example.game", 500)
check("a skipped app keeps the talk press", not swallow and not action)
swallow, action = M.decide(t, talk, 4, false, "com.example.game", 501)
check("and its release, with no key let go", not swallow and not action)
swallow, action = M.decide(t, talk, 2, true, "com.google.Chrome", 600)
check("the other buttons still work beside talk", swallow and action == "claude")

-- The key itself, with a stand-in for Hammerspoon.
local posted = {}
hs = { eventtap = { event = { newKeyEvent = function(mods, key, down)
  return { post = function() posted[#posted + 1] = key .. (down and " down" or " up") .. (#mods == 0 and "" or " +mods") end }
end } } }
M.cfg, M.talking = talk, nil
M.talkUp()
check("letting go of a key that isn't held does nothing", #posted == 0)
M.talkDown(); M.talkDown()
check("the key goes down once, with no modifiers", #posted == 1 and posted[1] == "f18 down")
M.talkUp(); M.talkUp()
check("and comes up once", #posted == 2 and posted[2] == "f18 up")
M.talkDown(); M.stop()
check("stopping the module lets a held key go", posted[#posted] == "f18 up" and not M.talking)
posted = {}
M.enter()
check("Return is a press and a release", #posted == 2 and posted[1] == "return down" and posted[2] == "return up")
hs = nil

local script = M.script(cfg)
check("script goes to the folder", script:find("\ncd '" .. os.getenv("HOME") .. "/dev' || ", 1, true) ~= nil)
check("script starts Claude Code with Remote Control", script:find("\nexec claude --remote-control\n", 1, true) ~= nil)
check("plain style has no Remote Control", M.script(M.config({ claudeButton = 4 })):find("\nexec claude\n", 1, true) ~= nil)
check("a quote in the folder name can't break out", M.script(M.config({ claudeButton = 4, folder = "/tmp/it's" })):find("\ncd '/tmp/it'\\''s' || ", 1, true) ~= nil)

-- The script must be real bash: run it against a made-up home with and without Claude Code.
local tmp = os.tmpname(); os.remove(tmp)
local work = tmp .. "/my work"
os.execute("mkdir -p '" .. tmp .. "/bin' '" .. work .. "'")
local function run(folder, withClaude)
  local path = tmp .. "/session.command"
  local f = assert(io.open(path, "w")); f:write(M.script(M.config({ claudeButton = 3, folder = folder, remote = true }))); f:close()
  local fake = tmp .. "/bin/claude"
  if withClaude then
    f = assert(io.open(fake, "w")); f:write('#!/bin/bash\necho "claude $* in $PWD"\n'); f:close()
    os.execute("chmod +x '" .. fake .. "'")
  else
    os.remove(fake)
  end
  local env = "HOME='" .. tmp .. "/nohome' PATH='" .. tmp .. "/bin:/usr/bin:/bin' "
  local p = io.popen(env .. "/bin/bash -n '" .. path .. "' 2>&1 && " .. env .. "/bin/bash '" .. path .. "' 2>&1; echo \"exit $?\"")
  local out = p:read("a"); p:close()
  return out
end
local out = run(work, true)
check("the script runs Claude Code in the folder", out:find("claude --remote-control in " .. work, 1, true) ~= nil and out:find("exit 0", 1, true) ~= nil)
out = run(tmp .. "/nowhere", true)
check("a missing folder is said and stops", out:find("Folder not found", 1, true) ~= nil and out:find("exit 1", 1, true) ~= nil)
-- The script also looks in the usual install folders; where one of those holds a real Claude
-- Code, "not found" can't be staged, so that check is left out on such a Mac.
local real = io.open("/opt/homebrew/bin/claude") or io.open("/usr/local/bin/claude")
if real then real:close() else
  out = run(work, false)
  check("without Claude Code it says so and stops", out:find("Claude Code was not found", 1, true) ~= nil and out:find("exit 1", 1, true) ~= nil)
end
os.execute("rm -rf '" .. tmp .. "'")

for _, name in pairs(talk.actions) do
  if name ~= "talk" then check("action " .. name .. " has something to run", type(M.run[name]) == "function") end
end
check("talk has both halves to run", type(M.run.talkDown) == "function" and type(M.run.talkUp) == "function")

print(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0 and 0 or 1)
