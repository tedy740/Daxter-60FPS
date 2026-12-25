# Daxter 60 FPS

**Public Beta** · PSP (All Models) · ARK-5 · Daxter v1.00 · Europe `UCES00044` / USA `UCUS98618`

> [!WARNING]
> **Highly experimental.** Physics, animations and scripted events may behave incorrectly. You may see frame drops, slowdowns, visual glitches or crashes. **Back up your saves and test on a spare slot.**

[**Download 0.99Full Public Beta (.zip)**](./downloads/Daxter-60FPS-0.99Full-Public-Beta.zip?raw=1) · [Text guide](./INSTALL.txt) · [Checksums](./SHA256SUMS)

This unofficial plugin adds intermediate frames to smooth out camera movement and animation. Keeps V-Sync and shadows enabled and leaves the game image unchanged.

**Recommended minimum for 60FPS — 403 MHz CPU (overclocked)**

The test PSP 3000 struggled in busy areas at 333 MHz. The game felt smoother at 403 MHz, and higher settings generally gave steadier frame rates. Results vary. A steady 60 FPS is never guaranteed.

The plugin leaves the [ARK-5 CPU Clock in Game setting](https://github.com/PSP-Arkfive/ARK-5/wiki/Custom-Firmware-Settings#cpu-clock-in-game) unchanged. Overclocking above 333 MHz can cause glitches or crashes and drain the battery faster. If your PSP becomes unstable, return to its previous stable setting.

**Hardware testing** · Europe was tested on a PSP-3000 at 403 MHz and 433 MHz. USA was tested in PPSSPP only.
PSP-1000, PSP-2000, PSP Go and PSP Street are untested on hardware.

## Install in 3 steps

You need your own copy of Daxter. Close the game, connect via USB and unzip the download on your computer. Back up `PSP/SAVEDATA` and any existing `SEPLUGINS` folder. Disable other Daxter FPS patches. (if exists, but i guess we are the first one)

1. **Copy.** On the Memory Stick or PSP Go internal storage, find or create `SEPLUGINS` next to `PSP`. Copy the extracted `Daxter60` folder into `SEPLUGINS`.
2. **Enable.** Open or create `SEPLUGINS/PLUGINS.TXT` as plain text. Copy only the line for your region and storage. Europe uses `UCES00044` and USA uses `UCUS98618`. Replace any previous Daxter60 line and keep all other entries.

   **Memory Stick · Europe**

   ```text
   UCES00044, ms0:/SEPLUGINS/Daxter60/Daxter60.prx, on
   ```

   **Memory Stick · USA**

   ```text
   UCUS98618, ms0:/SEPLUGINS/Daxter60/Daxter60.prx, on
   ```

   **PSP Go internal storage · Europe**

   ```text
   UCES00044, ef0:/SEPLUGINS/Daxter60/Daxter60.prx, on
   ```

   **PSP Go internal storage · USA**

   ```text
   UCUS98618, ef0:/SEPLUGINS/Daxter60/Daxter60.prx, on
   ```

3. **Play.** Save the file, safely eject the PSP, exit USB mode and launch Daxter. Try rotating the camera with L or R.

<details>
<summary>Check the folder layout</summary>

```text
Memory Stick or PSP Go internal storage
├── PSP/
│   └── SAVEDATA/
└── SEPLUGINS/
    ├── PLUGINS.TXT
    └── Daxter60/
        └── Daxter60.prx
```

</details>

## Turn it off

Wait for saving to finish and close Daxter. Change `on` to `off` on the Daxter60 line, save the file and restart the game. To uninstall, remove that line and `Daxter60.prx`.

<details>
<summary>Nothing changed?</summary>

- Check the game ID and version above.
- Use the default game memory setting (24 MiB). Extra memory prevents activation.
- Check for a second `.txt` extension. A per-game plugin can show **None** in the [ARK-5 plugin manager](https://github.com/PSP-Arkfive/ARK-5/wiki/Plugin-Management#configuring-plugins-xmb).

</details>

## Report a problem

The full campaign, bosses and minigames still need testing. Open an issue with your setup, location in the game and steps to reproduce the problem. Keep game files, saves and personal information private.

## Contributors

- **Project maintainer** — project direction and testing on a physical PSP-3000.
- **ChatGPT** — AI assistance with engine analysis, programming and test design.
