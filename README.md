# WindBlows: Because Windows Fucking Sucks

WindBlows is [Bazzite](https://bazzite.gg) (KDE Plasma, starting on the
desktop or in Steam Gaming Mode) dressed up for people coming from Windows. It looks like what
you'd get if Windows 7 and Windows 8.1 had a kid: Windows 7's glass, round
Start button, yellow folders and glossy icons, with Windows 8.1's flat
square shapes, red close button and full-screen Start screen.

Underneath it is still Bazzite: Steam, gaming fixes, drivers and updates
all come from upstream. WindBlows changes how the desktop looks and feels,
nothing else.

![WindBlows desktop](art/preview-desktop.png)

*The picture is drawn by `tools/render-preview.sh` from the real theme
files (window borders, colours, icons, wallpaper). The taskbar and the
window contents are mock-ups, not a screenshot of a running system.*

> **Status: boots.** All three images build in GitHub Actions and can be
> downloaded without signing in. `windblows-deck-nvidia` has booted on one
> real PC; the Start screen below has not run on one yet. See
> [What still needs checking](#what-still-needs-checking).

## What's different from stock Bazzite

| From Windows 7 | From Windows 8.1 |
|---|---|
| Blue glass title bars and taskbar with blur | Flat, square window buttons; title centred |
| Round Start button on the taskbar | Wide red close button that is always red |
| Taskbar with pinned, grouped icons | Full-screen Start screen of live tiles (the orb or the Windows key), made for a controller too |
| Yellow manila folders and glossy icons (Oxygen) | Top-left hot corner shows all windows (Overview) |
| Two-line clock with the date | Charms, search pane and Apps view |
| Show Desktop strip at the far right, and the bottom-right hot corner | |
| Recycle Bin on the desktop | |

Also:

- Font: Selawik, Microsoft's open-source (OFL) stand-in for Segoe UI.
- Original wallpaper, Start button art, boot splash and window borders.
  Nothing is copied from Windows.
- An original startup chime plays when the desktop starts (see
  [Startup sound](#startup-sound)).
- Windows keyboard shortcuts (below).
- About This System says WindBlows.
- Discord, Spotify and other everyday apps install themselves (see [Apps](#apps)).

## Start screen

![WindBlows Start screen](art/preview-start.png)

The orb and the Windows key open a Windows 8.1 Start screen in Windows 7
glass, built for WindBlows (`system_files/usr/share/windblows/start/`).
Most of what you'd go to the desktop for is on it: you can stay there
unless you want a window.

- **Play:** your most recent Steam game as a big tile with its art and
  "Continue playing", the next four beside it, then Steam, Gaming Mode
  (or Big Picture on the desktop images), Heroic, Lutris and Bottles.
- **Live tiles:** calendar and clock, disk space, what's playing (Spotify or
  any player, with play/pause), your pictures, recent files, the desktop.
- **Apps view** (arrow at the bottom, or View on a controller): every app
  and Steam game by name or by category.
- **Search** (start typing, or Y): apps, games, settings and open windows,
  and Windows names work too ("task manager", "control panel", "notepad").
- **Charms** (Menu): Search, Gaming Mode, Start, Devices, Settings.
- **Settings pane:** Wi-Fi with password entry, volume, brightness,
  notifications on/off, power, and the tile options.
- **Open windows** down the left edge: A switches, X closes.
- Right-click or press and hold a tile (X on a controller) to unpin,
  resize, move it or turn its live updates off.
- It opens at sign-in. Turn that off under Settings, Tiles.

Everything works with a mouse, a keyboard, a touchscreen, an Xbox-style
controller or a Steam Deck, and the hints at the bottom show the buttons
when a controller is in use:

![Start screen at Steam Deck size, with controller hints](art/preview-start-controller.png)

| Controller | Does |
|---|---|
| D-pad, left stick | Move |
| A | Open |
| B | Back, or close Start |
| X | Options for a tile or app |
| Y | Search (an on-screen keyboard comes up) |
| Menu | Charms |
| View | Apps view and back |
| LB, RB | Previous or next group |
| Hold View + Menu | Open or close Start from anywhere on the desktop |

*The pictures are the real Start screen running with made-up content: the
games, songs, photos and user are invented for the preview.*

## Apps

On the first boot with internet, WindBlows downloads these from Flathub in
the background; a notice says so at sign-in, and each app shows up in the
Start menu when it is ready. Where a Windows program has no Linux version,
the closest Linux app stands in for it.

| Windows app | On WindBlows |
|---|---|
| Steam | Steam (part of Bazzite) |
| Discord | Discord |
| Spotify | Spotify |
| Microsoft Edge | Firefox |
| Epic Games Launcher | Heroic: Epic, GOG and Amazon games |
| Blender | Blender |
| Unity Hub | Unity Hub, with the Linux Unity editors |
| Visual Studio | Visual Studio Code |
| Streamlabs Desktop, DroidCam | OBS Studio with the DroidCam plugin |
| LibreOffice | LibreOffice |
| LocalSend | LocalSend |
| Free Download Manager | Free Download Manager |
| WinRAR | Ark |
| Photos | Gwenview |
| ASUS Aura, Armoury Crate | OpenRGB |
| Virtual Desktop, Meta Horizon Link | WiVRn (Quest PC VR) |
| Tailscale, Git | part of Bazzite |
| Other Windows programs | Bottles, which runs many of them |

The list is `/usr/share/windblows/apps.list`. Apps are downloaded rather
than stored in the image: Flatpak apps live in `/var`, which switching images
does not update, and apps like Discord may not be redistributed. An app you
uninstall stays uninstalled. Games come back from your Steam, Epic or other
library; games with kernel anti-cheat (Call of Duty, for one) do not run on
Linux, so check yours at [areweanticheatyet.com](https://areweanticheatyet.com).

## Installing

WindBlows is installed by switching an existing Bazzite install over to it. Your files, apps and Steam library stay.

1. Install [Bazzite](https://bazzite.gg) with its own installer. In the
   download picker choose the **KDE** desktop, and answer **Steam Gaming Mode**
   the way you want the PC to start: **Yes** starts in Big Picture like a
   console, **No** starts on the desktop.
2. Check that Bazzite itself works: Big Picture (or the desktop) shows up and a
   game runs. If plain Bazzite has a problem, WindBlows will have it too.
3. Open a terminal and run the line that matches the Bazzite you installed.
   In Gaming Mode, get to the desktop first: Steam button, Power, Switch to
   Desktop.

   ```bash
   # AMD or Intel graphics, starts on the desktop
   sudo bootc switch ghcr.io/mshizzie/windblows:latest
   # NVIDIA GTX 16 series or any RTX card, starts on the desktop
   sudo bootc switch ghcr.io/mshizzie/windblows-nvidia:latest
   # NVIDIA GTX 16 series or any RTX card, starts in Steam Gaming Mode
   sudo bootc switch ghcr.io/mshizzie/windblows-deck-nvidia:latest
   ```

4. Restart.

The NVIDIA images use NVIDIA's open driver, which every RTX card needs
(RTX 50 cards work only with it). Older GTX 900 and 1000 cards are not
supported by WindBlows.

In Gaming Mode, Big Picture looks like Steam. The WindBlows look, taskbar,
first-login question and startup chime are all in Desktop Mode.

On the first sign-in WindBlows asks whether to switch to the Windows-style
taskbar. Say yes for the full look. "Keep my layout" keeps your current
panels; you can switch later with `ujust windblows-taskbar`.

To go back to Bazzite, first put your desktop back to the Bazzite look
(this recipe goes away with WindBlows), then switch and restart:

```bash
ujust windblows-undo
sudo bootc switch ghcr.io/ublue-os/bazzite:stable     # or bazzite-nvidia-open:stable, bazzite-deck-nvidia:stable
```

## Commands

| Command | What it does |
|---|---|
| `ujust windblows-taskbar` | Replace your panels with the WindBlows taskbar and Start orb |
| `ujust windblows-apply` | Re-apply WindBlows colours, borders and wallpaper, keep your panels |
| `ujust windblows-undo` | Go back to the stock Bazzite look for your user |
| `ujust windblows-startup-sound FILE` | Play your own .wav or .ogg at startup (`default` or `off` also work) |
| `ujust windblows-apps` | Install any WindBlows apps that are missing now, instead of at the next boot |

## Keyboard shortcuts

| Keys | Does |
|---|---|
| Meta (Windows key) | Start screen |
| Meta+S | Search |
| Meta+C | Charms |
| Meta+X | Power user menu |
| Meta+E | File manager |
| Meta+R | Run (KRunner) |
| Meta+D | Show desktop |
| Meta+L | Lock |
| Meta+I | Settings |
| Ctrl+Shift+Esc | System Monitor (Task Manager) |
| Alt+Tab | Switch windows (thumbnails) |
| Print, Meta+Shift+S | Screenshot |

Meta+R used to start a screen recording in Spectacle; WindBlows gives it to
Run instead, like Windows. Recording a region is still Meta+Shift+R.

## Startup sound

WindBlows plays its own chime when the desktop starts:
`/usr/share/sounds/windblows/windblows-startup.wav`. It is synthesised from
scratch by `tools/make-startup-sound.ps1` (no samples). It is a different
piece, not a copy of any Windows sound.

Microsoft's startup sounds belong to Microsoft, so they cannot ship in a
public image. To use any sound you have the right to, run:

```bash
ujust windblows-startup-sound ~/Music/my-startup.wav
```

`ujust windblows-startup-sound off` silences it, `default` brings the chime
back.

## Icons

The WindBlows icon theme is KDE's Oxygen icons (glossy, from the same era as
Windows 7) with every folder turned Windows-7 yellow. The yellow comes from
Oxygen's own yellow folder; `tools/make-folder-icons.ps1` recolours the
special folders (Documents, Downloads, Music...) and keeps their pictures.
Microsoft's real Windows 7 icons are Microsoft's, so they can't ship here.

## Building it yourself

The image builds in GitHub Actions on every push to `main` and every day
(`.github/workflows/build.yml`). It makes three images from the same files:
`windblows` (on `bazzite:stable`), `windblows-nvidia` (on
`bazzite-nvidia-open:stable`) and `windblows-deck-nvidia` (on
`bazzite-deck-nvidia:stable`, which starts in Steam Gaming Mode). The daily
build is how Bazzite's own updates reach WindBlows PCs.

To publish from your own GitHub account:

1. Put this folder in a GitHub repository (name it `windblows`).
2. Make a signing key: `COSIGN_PASSWORD="" cosign generate-key-pair`.
   Add the contents of `cosign.key` as a repository secret named
   `SIGNING_SECRET`, commit `cosign.pub`, and never commit `cosign.key`
   (`.gitignore` already blocks it).
3. Push. The images appear under the repository's Packages.
4. Optional: run the "Build disk images" workflow for an installer ISO.

## Changing WindBlows later

Every change takes the same path, and nothing has to be reinstalled:

1. Change the files here: the look in `system_files/`, build steps in
   `build_files/build.sh`, apps in `system_files/usr/share/windblows/apps.list`.
2. Push to `main`. GitHub builds all three images again.
3. WindBlows PCs download the new image in the background with Bazzite's
   automatic updates and switch to it at the next restart. To get it straight
   away, run `ujust update` and restart. A line added to `apps.list` installs
   that app at the next boot.

If a new version has a problem, choose the previous one in the boot menu (tap
Esc while the PC starts), then `sudo rpm-ostree rollback` keeps it. Every build
is also kept under its date, for example
`ghcr.io/mshizzie/windblows-deck-nvidia:20261224`, and `sudo bootc switch` can
go back to one. A PC on a dated image stops getting updates until it is
switched back to `:latest`.

## Building locally

To build locally on Linux with podman and [just](https://just.systems):

```bash
just build                                       # AMD/Intel image
BASE_IMAGE=ghcr.io/ublue-os/bazzite-nvidia-open:stable just build windblows-nvidia
BASE_IMAGE=ghcr.io/ublue-os/bazzite-deck-nvidia:stable just build windblows-deck-nvidia
```

## What's where

| Path | What |
|---|---|
| `Containerfile`, `build_files/build.sh` | The image build: copies `system_files/` in, installs packages, writes system defaults, checks nothing is missing |
| `system_files/` | Files copied into the image as they are |
| `.../look-and-feel/org.windblows.desktop/` | The Global Theme: defaults, taskbar layout, boot splash |
| `.../desktoptheme/windblows/` | Plasma style: glass colours and blur for the taskbar and menus |
| `.../aurorae/themes/WindBlows/` | Window borders (made by `tools/make-aurorae.sh`) |
| `.../icons/WindBlows/` | Icon theme (made by `tools/make-folder-icons.ps1`) |
| `.../sounds/windblows/` | Startup chime (made by `tools/make-startup-sound.ps1`) |
| `.../windblows/apps.list`, `windblows-apps` | The apps installed on first boot, and the service that installs them |
| `.../windblows/start/` | The Start screen (Python and QML; `windblows-start.py --check` tests every screen, `--mock` previews it on any PC) |
| `.../plasmoids/org.windblows.startbutton/` | The Start orb on the taskbar |
| `.../plasma-workspace/env/windblows-caches.sh` | At sign-in, clears the user's KDE icon cache and folder previews once when an update changed the icons (every file in the image has the same date, so KDE can't tell by itself) |
| `art/` | Source art: Start button, Start screen icon, wallpaper, logo, the Firefox icon (cut from the logo; `icons/WindBlows/*/apps/` holds its sizes) |
| `tools/preview/` | The preview page behind the picture above |

## What still needs checking

The images build, but nobody has run WindBlows yet. On the first real install, check:

- The image boots, on the AMD/Intel and both NVIDIA images.
- Gaming Mode image: the PC starts in Big Picture, and Switch to Desktop
  opens the WindBlows desktop.
- The window borders draw right: glass, the red close button, maximised
  windows, the window shadow.
- The first-login question appears and the taskbar layout applies.
- The Start screen opens at sign-in, from the orb and from the Windows key,
  and closes again with each. Hold View + Menu on a controller does the same.
- Start screen tiles: Steam game art, live tiles, Wi-Fi, volume and
  brightness controls, power buttons, Gaming Mode.
- Taskbar tray icons show white (Breeze icons follow the colour scheme).
- The yellow folders show in Dolphin and in file dialogs.
- The startup chime plays, and sounds good (nobody has listened to it).
- The apps install on first boot, and the sign-in notice shows while they do.
- Wi-Fi works: some new USB Wi-Fi adapters have no Linux driver yet. Keep a
  network cable handy for the first boot.
- The shortcuts above all work.

## Credits and licences

- Built on [Bazzite](https://github.com/ublue-os/bazzite) and the
  [Universal Blue image template](https://github.com/ublue-os/image-template)
  (Apache-2.0).
- Selawik font by Microsoft, SIL Open Font License 1.1
  (`system_files/usr/share/fonts/selawik/LICENSE.txt`).
- Oxygen icons by KDE, LGPL-3.0-or-later; the recoloured folders are under the
  same licence (`system_files/usr/share/icons/WindBlows/`).
- The Firefox logo (the 2009 design) is a trademark of the Mozilla Foundation.
  WindBlows uses it only as Firefox's own icon (`art/firefox.png`).
- KDE Plasma, Breeze, Aurorae and KWin by KDE.
- The WindBlows art, window borders, startup chime and scripts are this
  project's own; the repository is Apache-2.0 (`LICENSE`).

WindBlows is not made by, affiliated with or endorsed by Microsoft. Windows
is a trademark of Microsoft Corporation.
