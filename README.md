# Local Time Clock

A small World of Warcraft addon that shows your computer's local time, frame rate and latency in one movable bar.

![Local Time Clock in game](screenshot.png)

## Features

- Local time in 24-hour format, with seconds
- Current FPS
- World latency in milliseconds
- Drag the bar with the left mouse button to move it

## Installation

1. Download or clone this repository.
2. Put the files in a folder named `LocalTimeClock` inside your WoW client's `Interface/AddOns` folder. The folder name must match exactly.
3. Restart the game, or type `/reload` if the addon was already installed.

The addon targets interface version 16001. On other client versions, you may need to enable "Load out of date AddOns" in the addon list.

## Commands

| Command | Action |
| --- | --- |
| `/ltc show` | Show the clock |
| `/ltc hide` | Hide the clock |
| `/ltc reset` | Show the clock and move it back to the top center |
| `/ltc` | List the commands |

## Development

The unit tests run outside the game with Lua 5.1 or LuaJIT. From the addon folder:

```
lua tests/run.lua
```

## License

[MIT](LICENSE)
