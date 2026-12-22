# right9code.android — Android: phone control

An Omarchy shell plugin that puts an Android phone in your bar. Control devices over **USB, Wi-Fi/LAN, or Tailscale**, mirror or record the screen, browse and transfer files, route audio, stream the camera as a virtual webcam, toggle the flashlight, and run device tools — without leaving the desktop.

```
omarchy plugin add https://github.com/right9code/omarchy-android.git --enable
```

> Plugins run unsandboxed inside the Omarchy shell. Only install code you trust.

---

## Requirements

| Component | Needed for | Notes |
|---|---|---|
| **Omarchy** (Quickshell shell) | Plugin host | Installed as a `bar-widget` plugin |
| **`adb`** (`android-tools`) | Everything | Required |
| **`scrcpy`** | Mirror, Screen-off, Audio, Recording, Webcam, Flashlight, OTG | Required for media/session features |
| **`tailscale`** | Tailscale discovery + Taildrop | Optional; phone must have Tailscale app on the same tailnet |
| **`v4l2loopback`** | Virtual webcam | Optional; the plugin can install/load it for you |
| Phone | USB debugging / Wireless debugging | Android 12+ needed for scrcpy camera streaming |

Install base packages on Arch/Omarchy:

```bash
omarchy pkg add android-tools scrcpy
```

---

## Installation (Omarchy plugin workflow)

The repository root **is** the plugin folder. `manifest.json` declares the plugin id `right9code.android` and entry point `Panel.qml`; no helper script, background daemon, or files outside the plugin directory are installed.

```bash
omarchy plugin add https://github.com/right9code/omarchy-android.git --enable
```

Run this **interactively in a terminal** (normally without `--yes`). Omarchy's plugin installer detects that the manifest is a `bar-widget` and asks where to place the icon, using the same section chooser as every other Omarchy bar widget:

```text
Place right9code.android in which bar section?
  left
  centerBegin
  center
  centerEnd
  right
  tray
```

Pick any section with the arrow keys and Enter. The default highlight is `right` from `barWidget.defaultSection` in `manifest.json`, but the plugin works in **right, tray, centerEnd, center, centerBegin, and left** (and on vertical bars).

- The plugin is placed in `~/.config/omarchy/plugins/right9code.android/` with its git checkout.
- `--yes` / non-interactive installs skip the confirmation and placement chooser and use the manifest default (`right`). To place it afterward:

```bash
# move an already-installed/placed widget
omarchy bar move right9code.android --section tray
omarchy bar move right9code.android --section centerEnd   # beside the clock
omarchy bar move right9code.android --section center
omarchy bar move right9code.android --section left

# or place on enable
omarchy plugin enable right9code.android --section tray
omarchy plugin enable right9code.android --section centerEnd
```

- If the Android icon does not appear on the bar after enabling:

```bash
omarchy bar put right9code.android --section right
```

The bar's own drag-and-drop editor (right-click bar → edit) can also move the widget between sections.

### Update

```bash
omarchy plugin update right9code.android
```

### Uninstall (clean removal)

```bash
omarchy plugin remove right9code.android --yes
```

Because the plugin was installed from git, Omarchy:
- unloads the widget and removes it from the bar,
- stops any running scrcpy sessions / polling,
- deletes `~/.config/omarchy/plugins/right9code.android/` (the git checkout),
- removes the plugin's bar entry from `shell.json`.

The plugin installs **no** system service, cron job, udev rule, or file outside its plugin folder. Optional extras you may want to remove manually:

```bash
# only if you used the in-plugin webcam setup
sudo rm -f /etc/modules-load.d/v4l2loopback.conf /etc/modprobe.d/v4l2loopback.conf
sudo rmmod v4l2loopback 2>/dev/null || true
sudo pacman -Rns v4l2loopback-dkms

# optional: stop the adb server
adb kill-server
```

Saved plugin state (names/folders/recent endpoints) lives inline in the bar widget's entry in `~/.config/omarchy/shell.json` and is removed with the bar entry.

---

## Using the plugin

### Bar icon

| Action | Behaviour |
|---|---|
| **Left click** | Open / close the Android panel |
| **Right click** | Pause / resume the plugin (stops polling + all sessions to save battery) |
| **Middle click** | Refresh devices, capabilities, mDNS, Tailscale |

The status dot shows connected (accent), needs attention (urgent), or disconnected/paused (muted). The icon switches to a camera when a webcam is active and to a power glyph when paused.

### Panel layout

- **Hero:** active phone name (with `▾ N` switcher), model/Android/endpoint line, short serial pill, battery.
- **Mirror / Screenshot** persistent actions (when connected).
- **Tabs:** `1 Phone`, `2 Files`, `3 Media`, `4 Tools`.
- Background-session strip when another phone has a live session (`Switch` / `Stop`).
- Pausing replaces the Phone content with a calm paused card and `Resume`.

### Phone tab — Devices | + Connect

Two modes with a compact pill bar:

**Devices**
- **Needs attention** cards pinned first for unauthorized/offline attached phones (instructions, `Check again`, `OTG keyboard`, `Restart adb`).
- **Active phone focus card:** inline rename pencil/`e`, active-only route pills (`USB`, `Wi-Fi`, `Tailscale`), separate `Disconnect Tailscale/Wi-Fi`, and a contextual `＋ Wireless :5555` chip when on USB without a TCP endpoint.
- **Other attached:** single-line read-only transport/session summary + `Use`.
- **Saved wireless:** previously connected network phones with `Connect` / `Forget`; failed connections show inline closed-port recovery under the row (`Enable :5555` when a USB/LAN endpoint is available).
- `＋ Connect or pair a phone` opens Connect mode.

**Connect**
- Flat transport pills: `Wi-Fi` | `Tailscale` | `Pair (11+)` | `USB`.
- **Wi-Fi:** `adb mdns services` discovery (`_adb-tls-connect`, `_adb-tls-pairing`, legacy `_adb`), manual address, closed-port recovery.
- **Tailscale:** online peers (Edit/Connect), offline peers dimmed with last-seen age, inline port-closed recovery, manual address + recent suggestions.
- **Pair (Android 11+):** address/pairing-code fields, auto-fill from mDNS pairing service, automatic connect after pairing when the connect port appears.
- **USB:** plug-and-play status for attached USB phones, permission help (`Waiting for USB debugging permission`), `Check again`, `OTG keyboard`, `Use`, and saved USB-only devices with `Forget`.
- Utility bar: `Enable :5555 (USB)`, `Restart adb`, `Pause plugin`.

Explicitly disconnecting a network device suppresses auto-reconnect for that address until you press Connect again.

### Files tab

- Browse `/storage/emulated/0` (or the phone's last folder per device).
- Fuzzy search, sort by Name/Size/Date, hidden files toggle, breadcrumbs, free space.
- Select (checkbox/Shift+Enter/Space) and download selected files, pull the current folder, upload files via the Omarchy file picker.
- Inline **New folder** (`n`), **Rename** (`e`), **Delete** (`D` or Delete when selected) with validation and confirmation; refuses deleting from `/`.
- Downloads/pull-folder avoid overwriting: duplicate names get `name (1).ext`.
- Separate **transfer lane** so pulls/uploads/installs never block short control commands; Cancel button and cross-tab transfer strip.

### Media tab

- **Mirror** (`scrcpy -s <serial>`) with `Auto` / `Low bandwidth` (`-m 1280 -b 4M`) quality.
- **Screen-off** (`scrcpy -S`).
- **Audio**: route phone audio to laptop (mutes phone) or `Keep playing on phone` (`--audio-source=playback --audio-dup`), headless with `--no-window`.
- **Recording**: headless `scrcpy --record=~/Videos/android-<stamp>.mp4` (`v` shortcut).
- **Webcam**: virtual camera through v4l2loopback, with:
  - device selector when multiple loopback devices exist,
  - Facing Back / Front,
  - Quality Sharp / Saver (default Saver = 720p; works reliably on more phones),
  - Orientation 0°/90°/180°/270°,
  - `Switch to front/back camera` while running,
  - **Flashlight** real toggle (back-camera torch without needing the webcam running; if webcam is running it restarts with torch on/off).
- Sessions are per physical device: switching phones does not kill another phone's Mirror/Audio/Recording/Webcam; endpoints disappearing stop only the sessions bound to that endpoint.

### Tools tab

- **Device:** `Sleep / Lock` (`KEYCODE_SLEEP`), USB tether toggle when supported, OTG keyboard/mouse for sole USB device, `Pause plugin`.
- **Send to phone:** open URLs in the phone browser or type printable ASCII text (`input text`), optional `Press Enter after typing`.
- **Taildrop:** send a laptop file via `tailscale file cp` to the active phone's Tailscale peer; chooser when multiple online Android peers exist.
- **Apps:** `Install APK…` via `adb install -r`.
- **Requirements:** live chips for `adb`, `scrcpy`, `tailscale`, `v4l2loopback`, plus version and refresh interval footer.

### Keyboard shortcuts

| Key | Action |
|---|---|
| `1`–`4` | Phone / Files / Media / Tools (when connected) |
| `c` | Toggle `Devices ↔ Connect`; from other tabs jumps to Phone → Connect |
| `g` | Toggle hero device switcher |
| `[` / `]` | Cycle ready phones |
| `e` | Rename active phone (Phone → Devices) / rename file in Files |
| `r` | Refresh everything |
| `Esc` | Cancel rename → return Connect→Devices (when ready) → close panel |
| `/` | Jump to Files search |
| `m` | Toggle Mirror |
| `v` | Toggle Recording |
| `s` | Screenshot to `~/Pictures/android-<stamp>.png` |
| `w` | Enable wireless adb (`adb tcpip 5555`) |
| Files: `n` | New folder |
| Files: `e` | Rename selected item |
| Files: `D` | Delete selected items |
| Files: `a` / `d` / `u` / `U` / `p` / `o` | Select all / download selected / choose upload / upload / pull folder / open Downloads |
| Files: arrows / `j` `k`, Enter, Shift+Enter/Space, Backspace | Move cursor, open/download, select, go up |

---

## Webcam setup (v4l2loopback)

The virtual webcam needs the `v4l2loopback` kernel module.

**In-plugin (recommended):** open **Media → Webcam** and click **Set up webcam support**. Omarchy's polkit dialog asks for your password once; the plugin then:
1. installs `v4l2loopback-dkms` if missing,
2. runs `modprobe v4l2loopback card_label=PhoneWebcam exclusive_caps=1`,
3. writes:
   - `/etc/modules-load.d/v4l2loopback.conf`
   - `/etc/modprobe.d/v4l2loopback.conf`
4. refreshes the capability probe.

**Manual fallback:**

```bash
sudo pacman -S --needed v4l2loopback-dkms
sudo modprobe v4l2loopback card_label=PhoneWebcam exclusive_caps=1
echo v4l2loopback | sudo tee /etc/modules-load.d/v4l2loopback.conf
echo 'options v4l2loopback card_label=PhoneWebcam exclusive_caps=1' | sudo tee /etc/modprobe.d/v4l2loopback.conf
```

Verify:

```bash
lsmod | grep v4l2loopback
for d in /sys/class/video4linux/video*; do echo "$(basename "$d")=$(cat "$d/name")"; done
```

Then press `r` in the panel or right-click/middle-click refresh; Tools → Requirements should show `v4l2loopback ✓` and Media → Webcam should show `Webcam: stopped` with `Start webcam` enabled.

Notes:
- Webcam streams the phone's camera to `/dev/videoN` (label `PhoneWebcam`); pick that camera in Zoom/Meet/browser.
- Camera streaming over scrcpy requires Android 12+; the plugin warns and disables Start on older phones/no-camera devices.
- **Saver** (720p) is the default quality because some phones/encoders fail at the highest camera size; choose Sharp if your phone supports it.
- **Flashlight** uses the back camera's torch via a headless scrcpy camera stream (`--record=/dev/null`), so it works without starting the virtual webcam. Phones without a camera flash will fail with a notice.
- Stop the webcam before changing Facing/Quality/Orientation; Switch camera restarts the stream on the other lens.

---

## Device identity, multi-device & persistence

- Every ready endpoint is probed with `adb -s <endpoint> shell getprop ro.serialno`; USB, Wi-Fi and Tailscale endpoints for one physical phone merge into one logical device card with route pills.
- Saved state lives inline in the bar widget's `shell.json` entry:
  - `devices`: per-canonical-id custom name, model, last folder, preferred transport, known endpoints,
  - `endpointIndex`: endpoint → canonical id,
  - `history` / `last`: network addresses for manual quick-fill/auto-reconnect,
  - `lastActiveDeviceId`.
- Explicit disconnect suppresses auto-reconnect for that address; manual Connect clears the suppression.
- Custom names and last folders follow the phone across USB/Wi-Fi/Tailscale.
- Saved USB-only devices are hidden from daily device rows and live under **Connect → USB → Saved USB devices**.

---

## Scripting hooks (IPC)

```bash
# open / close / toggle the panel
omarchy-shell right9code.android open
omarchy-shell right9code.android close
omarchy-shell right9code.android toggle

# control lane
omarchy-shell right9code.android.control connect 100.x.y.z:5555
omarchy-shell right9code.android.control disconnect 100.x.y.z:5555
omarchy-shell right9code.android.control pause
omarchy-shell right9code.android.control resume
omarchy-shell right9code.android.control torch

# files lane
omarchy-shell right9code.android.files push /path/on/laptop
omarchy-shell right9code.android.files cd /storage/emulated/0/Download
omarchy-shell right9code.android.files download some-file.txt
```

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| **ADB not found** | Install `android-tools` (`omarchy pkg add android-tools`), then refresh/reopen |
| **Waiting for USB debugging permission** | Unlock phone, enable USB debugging, tap Allow; then `Check again` |
| **Unresponsive (adb offline)** | Replug USB cable or `Restart adb` in Connect/USB/utility bar |
| **Pixel/phone not shown in mDNS** | Enable Wireless debugging in Android Developer options; phone and laptop on same LAN; press refresh/select Wi-Fi |
| **Tailscale peer offline** | Phone Tailscale app asleep/offline; bring it online; peer dims with last-seen age |
| **Tailscale `Port 5555 closed`** | Use `Enable :5555` if phone has USB/LAN attached, or enter current Wireless debugging port via Edit/manual address |
| **Webcam unavailable** | Install/load v4l2loopback via `Set up webcam support`; check `lsmod` and `/dev/video*` labels |
| **Webcam starts then errors / black** | Try Quality `Saver` (720p); update scrcpy; ensure Android 12+; close other camera apps |
| **Flashlight doesn't light** | Phone needs a back-camera flash; ensure Android 12+ (scrcpy camera); stop webcam before starting flashlight; try `Saver` camera/ restart |
| **Plugin seems frozen/no polling** | Right-click bar icon or Tools/Phone `Pause plugin` to resume; paused state stops all background work |
| **Sessions stopped on unplug** | Expected: when a session's endpoint disappears it stops; start again on the remaining transport |

Diagnostics:

```bash
adb devices -l
scrcpy --version
omarchy plugin validate ~/.config/omarchy/plugins/right9code.android
omarchy plugin list
journalctl --user -n 80 -o cat | grep -i -E 'right9code|plugin|adb|scrcpy'
```

---

## Repository layout

```
manifest.json        plugin manifest (id right9code.android, bar-widget, entry Panel.qml)
Panel.qml            root widget, panel shell, mode/state, command queues, sessions
PhonePane.qml        Phone tab — Devices | + Connect modes
FilesPane.qml        Files tab — browser/search/toolbar
FileRow.qml          Files list row
FilesFooter.qml      Files transfer/selection/upload/prompt footer
MediaPane.qml        Media tab — mirror/screen-off/audio/recording/webcam
ToolsPane.qml        Tools tab — device/send/taildrop/apps/requirements
Service.qml          background polling, adb devices/identity/capabilities/tailscale/mDNS
Model.js             pure parsing/sorting/state/probe helpers
SessionProc.qml      reusable scrcpy child-process runner
AppButton.qml        themed panel button
Callout.qml          notice/callout surface
i18n/en.json         English strings (Omarchy fallback catalog)
README.md
LICENSE
```

Everything the plugin needs is in this repository; installation is a standard `git clone` via `omarchy plugin add`, and removal is the standard `omarchy plugin remove`.

---

## License

MIT — see [LICENSE](LICENSE).
