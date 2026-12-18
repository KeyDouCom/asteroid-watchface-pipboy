<p align="center">
  <img src="screenshots/icon.png" width="115" alt="Pip-Boy 3000 Watchface Icon"/>
</p>

<h1 align="center">Pip-Boy 3000 Watchface for AsteroidOS</h1>

<p align="center">
  Animated Fallout Pip-Boy 3000 watchface for <strong>AsteroidOS 2.x</strong> smartwatches — all 16 Vault Boy animations, 6 phosphor CRT palettes, live steps, heart rate & weather, on-watch config menu, and a glowing phosphor Always-On Display.
</p>

<p align="center">
  <img src="screenshots/main.png" width="210" alt="Pip-Boy 3000 Watchface"/>
  &nbsp;&nbsp;
  <img src="screenshots/settings.png" width="210" alt="On-Watch Pip-Boy Config"/>
  &nbsp;&nbsp;
  <img src="screenshots/aod.png" width="210" alt="Glowing Phosphor AOD"/>
</p>

---

## Features
- **All 16 Vault Boy Animations (207 frames):**
  - **`BY HOUR` mode:** Automatically changes Vault Boy throughout the day (Wake Up, Jump Rope, News, Walk, Thumbs, Nuka-Cola, Cheers, Wink, Nuke Ride, X-Ray, TNT, On Fire, Reading, Flex, Tired, Sleepy).
  - **`AUTO` mode:** Classic Walk loop with random break animations every 8–18 seconds.
  - **Manual mode:** Lock any of the 16 animations, and tap Vault Boy anytime to replay or trigger a break.
- **6 Phosphor CRT Color Themes:** Green, Amber, Red, Silver, Cyan, and Gold (plus toggleable CRT scanlines).
- **6 Footer Logos:** Fallout, New Vegas, Vault-Tec, Nuka-Cola, RobCo, and West Tek.
- **Live Stats & Weather:** Real step counter, heart rate (`sensorfwd`), battery bar, and automatic weather (uses AsteroidOS's built-in synced weather out of the box and upgrades to live Open-Meteo when Watch Wi-Fi or the [AsteroidSync+](https://github.com/KeyDouCom/AsteroidSyncPlus) BLE Bridge is available).
- **Quick Tap Shortcuts:** Tap the **Date** on the left to open Calendar, tap the **Heart** on the right to open the Heart Rate monitor, tap **Vault Boy** to replay/trigger an animation, and tap the **Footer** banner to open Pip-Boy Config.
- **Glowing Phosphor AOD:** Minimal horizontal `HH:MM` Monofonto clock with CRT glow on pure AMOLED black (respects AsteroidOS's global Burn-in Protection setting).

---

## Install

### Option 1 — AsteroidSync+ Watch Store *(Recommended)*
Open **AsteroidSync+ → Watch Store → Watchfaces → Character & Pop Culture → Pip-Boy 3000** and tap **Install** *(requires AsteroidSync+ v1.5.0+)*.

### Option 2 — Manual Install (ARMv7 AsteroidOS 2.x)
Download `asteroid-watchface-pipboy-armv7.tar.gz` from [Releases](https://github.com/KeyDouCom/asteroid-watchface-pipboy/releases) and extract onto your watch:
```bash
tar -xzf asteroid-watchface-pipboy-armv7.tar.gz
cp 018-pipboy-3000.qml /usr/share/asteroid-launcher/watchfaces/
mkdir -p /usr/share/asteroid-launcher/watchfaces-preview/182
cp preview_182.png /usr/share/asteroid-launcher/watchfaces-preview/182/018-pipboy-3000.png
mkdir -p /usr/lib/qml/org/pipboy/sensors
cp libpipboysensors.so qmldir /usr/lib/qml/org/pipboy/sensors/
mkdir -p /usr/share/asteroid-launcher/watchfaces-img/pipboy
cp -r pipboy/. /usr/share/asteroid-launcher/watchfaces-img/pipboy/
```

---

## Credits
- Ported to AsteroidOS using assets and design from [WF-Pipboy-Remake](https://github.com/KirillCh143/WF-Pipboy-Remake) by [KirillCh143](https://github.com/KirillCh143).
- Weather data provided by [Open-Meteo](https://open-meteo.com/).

---

## License
Released under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).
