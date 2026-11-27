# VIctory NVIDIA Easy Setup

A one-file, double-click setup tool for [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA),
the VIctory version tuned for NVIDIA RTX cards (DLSS and frame generation).
It is made for people who are not comfortable with command lines. It asks simple questions and does the rest in a few minutes.

> **No game files and no NVIDIA files are included.** You need your **own** copy of the game
> (Xbox Series version 1.0.2.1, the folder with `game_scarlett_master.exe`).
> This tool is not affiliated with or endorsed by the game's developer or publisher, nor by NVIDIA.

## Download

**[⬇ Download VIctory-NVIDIA-Setup.bat](https://github.com/0xiiii/victory-nvidia-setup-tool/releases/latest/download/VIctory-NVIDIA-Setup.bat)**

## How to use

1. Double-click **`VIctory-NVIDIA-Setup.bat`**.
   If Windows says *"Windows protected your PC"*, click **More info**, then **Run anyway**.
2. Type **1** and press **Enter**.
3. Follow the questions on screen. Press **Enter** to say yes.
4. When asked, pick the folder that holds **your copy of the game**.
5. When it says **All done!**, double-click **Play VIctory NVIDIA** on your desktop.

In the game, **F1** opens the settings menu (DLSS, frame generation, frame rate cap) and **F3** shows the stats panel.

## What it does

1. **Checks your PC**: 64-bit Windows, a processor with AVX2, memory, and an NVIDIA RTX card with its driver version.
   - Shows how much frame generation your card supports (2x on RTX 40, up to 6x on RTX 50).
   - Picks the faster **Series S** mode on cards with 8 GB of video memory or less.
   - Offers to open Windows' *Hardware-accelerated GPU scheduling* setting if it is turned off (frame generation needs it).
2. **Finds your game**: you pick the folder, it finds `game_scarlett_master.exe`.
3. **Downloads the newest `victory.exe`** from the [VIctory-NVIDIA releases](https://github.com/trustno1-coder/VIctory-NVIDIA/releases)
   and puts it next to the game. The download is checked against the SHA-256 checksum GitHub publishes.
4. **Offers to download NVIDIA's DLSS and frame generation files** (about 70 MB, from NVIDIA's own GitHub, via `victory.exe get-dlss`).
5. **Adds desktop shortcuts**: *Play VIctory NVIDIA* and *VIctory NVIDIA Setup and Help*.

## The Setup and Help menu

| Key | What it does |
|---|---|
| 1 | Play |
| 2 | Switch between **Series X** (sharper) and **Series S** (faster) |
| 3 | **Check for updates** |
| 4 | Download NVIDIA's DLSS files |
| 5 | Reset the in-game (F1) settings to default |
| 6 | Change the game folder |
| 7 | **Get help**: copies your PC info and the end of the last game log, ready to paste on Discord |
| 8 | **Repair**: run the full setup again |

Game logs are in `%LOCALAPPDATA%\victory\logs`, the tool's own logs in `%LOCALAPPDATA%\victory-nvidia-setup\logs`.

## Requirements

- Windows 10 or 11, 64-bit
- A processor with AVX2
- An NVIDIA GeForce RTX card with a recent driver (RTX 40 or newer for frame generation; more than 2x needs an RTX 50)
- 32 GB of RAM or more, and an SSD
- Your own copy of the game

## For people sharing this tool

The settings are at the top of `VIctory-NVIDIA-Setup.bat`:

```powershell
$ReleaseRepo = 'trustno1-coder/VIctory-NVIDIA'
$HelpChannel = '#gtavi-general'
```

## Credits

VIctory-NVIDIA is by [trustno1-coder](https://github.com/trustno1-coder/VIctory-NVIDIA), built on
[VIctory](https://github.com/Marvisak/VIctory) by Marvisak and many other contributors (GPL-3.0-or-later).
This repository only holds the setup tool.
