# Claude mouse buttons

Give the spare buttons on your mouse a job on the Mac:

| Button | Number | Does |
| --- | --- | --- |
| Wheel click | 3 | Opens a new [Claude Code](https://claude.com/claude-code) session in a new Terminal window. |
| Rear thumb button | 4 | Presses Return, to send what you just dictated or typed without reaching for the keyboard. |
| Front thumb button | 5 | Hold to talk: holds a key of your choice for your dictation app (optional). |

It was made for a wired Logitech G502 and works with any mouse whose extra buttons reach macOS as plain
buttons. It is one small [Hammerspoon](https://www.hammerspoon.org) module; no mouse software is needed.

## What you need

- A Mac, and [Hammerspoon](https://www.hammerspoon.org) (`brew install --cask hammerspoon`).
- [Claude Code](https://claude.com/claude-code), for the session button. `claude` must work in Terminal.
- For the talk button: a dictation app with a push-to-talk key you can choose.

## Install

```sh
git clone https://github.com/HomeFront-tech/claude-mouse-buttons.git
cd claude-mouse-buttons
./install.sh
```

No git? On the repository's page choose **Code > Download ZIP**, unzip it, and in Terminal run
`cd ~/Downloads/claude-mouse-buttons-main && bash install.sh`.

That sets up the wheel click and the rear thumb button, and restarts Hammerspoon. The first time, macOS asks
you to let Hammerspoon control the computer: **System Settings > Privacy & Security > Accessibility**, switch
**Hammerspoon** on. The buttons start by themselves a few seconds later.

Then open Hammerspoon's Preferences and tick **Launch Hammerspoon at login**. The buttons only work while
Hammerspoon is running.

The installer copies the module to `~/.hammerspoon/mouse-buttons/` and adds a few marked lines to
`~/.hammerspoon/init.lua` (it keeps a copy of the file from before, next to it). The rest of your Hammerspoon
setup is left alone.

### Options

Run `./install.sh` again with other options whenever you want to change something.

| Option | Does |
| --- | --- |
| `--folder ~/projects` | The folder a new session opens in (default: your home folder). |
| `--remote` | Starts sessions with Remote Control on, so you can carry on from the Claude app on your phone. |
| `--claude N`, `--enter N` | Use another button; `0` switches that job off. |
| `--talk-key f18` | Switches the talk button on (see below). `--talk N` picks another button. |
| `--skip com.example.game` | An app that keeps the mouse buttons for itself, such as a game. Can be repeated. |

Example: sessions in `~/projects` with Remote Control, and the talk button holding F18:

```sh
./install.sh --folder ~/projects --remote --talk-key f18
```

## The talk button (dictation)

With `--talk-key f18`, the front thumb button holds the F18 key for as long as you hold the button. In your
dictation app, set F18 as the push-to-talk (hold to talk) shortcut: click its shortcut field and hold the
mouse button, or pick F18 from its list. Then hold the button, talk, let go, and press the rear thumb
button to send.

- Use a key nothing else uses. F13 to F20 are good choices; most keyboards don't have them. Modifier keys
  (Fn, Shift, Control, Option, Command) can't be used: macOS drops a held modifier when the mouse moves.
- The app must offer a hold-to-talk key. One that only listens for Fn can't be driven this way.
- If your dictation app can listen to a mouse button by itself, use its own setting and leave `--talk-key`
  out, so the button doesn't get two jobs. [Holler](https://github.com/HomeFront-tech/holler) versions that
  have the `talkMouseButton` setting do this: `defaults write com.github.homefront-tech.holler talkMouseButton -int 5`.

## Good to know

- Buttons are counted from 1, the way mouse makers do: 1 left, 2 right, 3 wheel click, 4 and 5 the thumb
  buttons. Left and right click can never be taken.
- A button with a job belongs to this module. Its clicks no longer reach the app in front: the thumb buttons
  stop going Back and Forward in a browser, and the wheel click stops opening links in new tabs. Apps you
  list with `--skip` get every button as before.
- Pressing the session button twice within a second and a half opens one window, not two.
- Don't give the same button a job in your mouse maker's software as well, or one press does two things.
- Not sure which number a button has? Open Hammerspoon's Console (its menu > Console...), paste this line and
  press the button. Its number shows on screen. A button that shows nothing is handled inside the mouse or by
  its maker's software and can't be used.

  ```lua
  dofile(os.getenv("HOME") .. "/.hammerspoon/mouse-buttons/which-button.lua")
  ```

## Troubleshooting

| What happens | What to do |
| --- | --- |
| No button does anything | Check that Hammerspoon is running (open it from Applications), and that it starts at login. Then look at `~/Library/Logs/mouse-buttons.log`: `mouse button 3 = claude` means the button is on. |
| The log says "waiting for Accessibility" | Switch Hammerspoon on in System Settings > Privacy & Security > Accessibility. If it is already on, switch it off and on again. |
| The thumb buttons still go Back in the browser | The module isn't running (see the first row), or the button has another number: use the line above to find it. |
| The Terminal window says Claude Code was not found | Install Claude Code, and check that typing `claude` in Terminal starts it. |
| A press does two things | The button also has a job somewhere else: your mouse maker's software, your dictation app, or lines of your own in `~/.hammerspoon/init.lua`. |
| The talk button does nothing | Check the key in your dictation app matches `--talk-key`, and that the log shows `mouse button 5 = talk (holds f18)`. |

## Remove

```sh
./uninstall.sh
```

This takes its lines out of `~/.hammerspoon/init.lua`, deletes `~/.hammerspoon/mouse-buttons/` and restarts
Hammerspoon. The buttons go back to what they did before.

## For the curious

- `mouse_buttons.lua` is the whole module. What a press does is decided in `M.decide`, which doesn't touch
  Hammerspoon, so `lua tests/run.lua` can check it on any machine (no mouse, Terminal or Hammerspoon needed).
- A new kind of job is a function, a line in `M.run`, a pair in `M.config`, and tests.
- The session window is opened through a small `.command` file, so macOS never asks whether Hammerspoon may
  control Terminal.

MIT licence. Not affiliated with Anthropic or Logitech.
