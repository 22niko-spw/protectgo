<p align="center"><img src="docs/logo.svg" width="128" alt="ProtectGo logo: an orange suitcase shaped like a shield"></p>

<h1 align="center">ProtectGo</h1>

<p align="center">Protects your Mac on public Wi-Fi, in one click from Control Center.</p>

<p align="center"><a href="README.md">Français</a> · English</p>

On a train, in a café or at a hotel, other devices on the network can try to reach your Mac. ProtectGo blocks non-essential incoming connections, stops your local Supabase databases, opens your VPN and tells you what is left to fix. If your VPN drops along the way, a notification warns you.

The app's interface is in French. Its labels are quoted below with their meaning.

<p align="center"><img src="docs/app.png" width="480" alt="ProtectGo window: protection is on, with a security report and one orange backup warning"></p>

<p align="center"><sub>The app's interface, with example data.</sub></p>

**Contents:** [What the toggle does](#what-the-toggle-does) · [Install](#install) · [Use](#use) · [Read the report](#read-the-report) · [Limits](#what-protectgo-does-not-protect) · [How it works](#how-it-works) · [Privacy](#privacy) · [Troubleshooting](#troubleshooting) · [Uninstall](#uninstall) · [Develop](#develop)

## What the toggle does

| Turning on | Turning off |
|---|---|
| Blocks non-essential incoming connections and enables stealth mode | Restores the firewall to the state found before activation |
| Stops local Supabase stacks, keeping their data | Does not restart Supabase |
| Opens your VPN, without connecting it for you | Does not close your VPN |
| Watches your VPN and [alerts you](#vpn-alert) when it does not protect you | Stops the alerts |
| Shows a security report | Refreshes the report |

macOS asks for your password when the firewall has to change. ProtectGo never sees it.

## Install

For now, you build the app on your Mac from the code. It is free: **an ordinary Apple account is enough, with no developer subscription.**

You need macOS 26 or later. A VPN app and Docker Desktop are optional.

### 1. Set up Xcode

Only once:

1. Install [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 or later from the App Store, then open it once. It is a large download.
2. In Xcode, open **Settings › Accounts** and add your Apple account.
3. Click **Manage Certificates**, then **+** and **Apple Development**.

This certificate signs the app, so that macOS knows it comes from you.

### 2. Build and install the app

In the Terminal:

```bash
git clone https://github.com/22niko-spw/protectgo.git
cd protectgo
./build.sh
```

The script builds the app, runs its tests and installs it in `~/Applications`. Then open ProtectGo and choose your VPN.

To update, quit ProtectGo, then run `git pull` and `./build.sh` in the same folder.

### What about without Xcode?

A ready-to-download version, checked by Apple, is planned. It will be offered here, not on the App Store, where Apple forbids apps from asking for the administrator rights needed to change the firewall.

### Add the toggle

1. Open Control Center, then **Edit Controls**.
2. Search for **ProtectGo** and add it.

### Choose your VPN

<p align="center"><img src="docs/vpn.png" width="420" alt="ProtectGo's first screen: choose your VPN app, or say that you do not use one"></p>

When first opened, ProtectGo asks which VPN app to open on every activation. If you have none, tick **Je n'utilise pas de VPN** (I do not use a VPN).

Your choice is kept, even after turning protection off and quitting. To change it, click the gear: it applies right away, without restarting. If the chosen app is uninstalled, ProtectGo asks again the next time it opens.

If the chosen app does not look like a VPN, a warning appears, but you can continue: some real VPNs do not declare themselves to macOS.

This choice does not affect the check: ProtectGo looks at whether the Mac's traffic goes through a VPN tunnel, whatever the brand. Only NordVPN has been tested. For a VPN without an app, for instance one set up in System Settings, tick **Je n'utilise pas de VPN**: it is still checked. A browser extension, or a VPN that covers only part of the traffic, shows as not connected.

### Choose your projects folder

The "Sauvegarde" (backup) line of the report checks the projects in `~/Projets`. If yours are elsewhere, click the gear, then **Changer…** (change) next to **Dossier de projets** (projects folder). You can choose a folder that holds several projects, or a single project.

## Use

1. Before joining a public Wi-Fi network, click the toggle and enter your password.
2. Connect your VPN.
3. Read the report and fix anything that is not green.
4. Back on a trusted network, click again.

### VPN alert

While protection is on, a notification warns you if your VPN:

- is still not connected after about a minute;
- drops for more than about 5 seconds;
- is bypassed by the network.

macOS asks you to allow notifications on the first activation. The gear lets you check or change this permission. Merely losing Wi-Fi sends nothing. If you ticked **Je n'utilise pas de VPN** (I do not use a VPN), ProtectGo never asks you to connect one.

The alert arrives less than 20 seconds after the drop and does not block traffic. For that, turn on your VPN's kill switch if it has one. A Focus mode, such as Do Not Disturb, can hide the alert.

The app stays open while protection is on, even with its window closed: it is what watches the firewall.

| The toggle shows | Meaning |
|---|---|
| **Entrées bloquées** (incoming blocked) | The firewall blocks non-essential incoming connections. This says nothing about the VPN. |
| **Désactivé** (off) | Full blocking is not active. |
| **Non vérifié** (unverified) | The app is closed or cannot read the firewall. It may still be on, but nothing is watching it. |

## Read the report

| Line | What is checked |
|---|---|
| Pare-feu (firewall) | Full blocking and stealth mode |
| VPN | IPv4 and IPv6 traffic goes through the tunnel, and no route bypasses it |
| Supabase | No local database is running |
| Ports TCP | Services on your Mac that are open to the network |
| Disque (disk) | FileVault encryption |
| Verrouillage (lock) | The delay before a password is required after sleep |
| Sauvegarde (backup) | Git projects in your projects folder are committed and pushed, as of the last exchange with the remote |

The firewall, VPN and ports are checked again every 10 seconds and whenever the network changes. The rest is checked at launch, on every toggle and with **Actualiser** (refresh).

To get the report in the Terminal, without changing anything:

```bash
~/Applications/ProtectGo.app/Contents/MacOS/ProtectGo --audit
```

## What ProtectGo does not protect

- **Outgoing connections:** it does not protect against fake websites or malware that is already installed.
- **The VPN:** it is opened and checked, but connecting it is up to you. DNS leaks are not detected, and one direct route to a single public address is accepted, since a VPN may need it.
- **UDP ports:** they are not checked. Among system services, only those listed in `App/SystemServices.swift` are.
- **Docker:** its ports are blocked by the firewall but stay orange. In a test made from the Mac itself, the very first connection went through while the firewall was registering Docker. Docker Desktop also restarts the containers that were running when it was last closed: quit it if you are not using it.

## How it works

```mermaid
flowchart TD
    toggle["Control Center toggle"] -->|"a click opens the app"| app["ProtectGo app"]
    app -->|"with your password"| firewall["macOS firewall"]
    app -->|"stops"| supabase["Local Supabase stacks"]
    app -->|"opens"| vpn["Your VPN app"]
    app -->|"updates"| state["State file"]
    watchdog["Second process"] -.->|"watches"| app
    watchdog -.->|"switches to Non vérifié if the app crashes"| state
    state -->|"is read by"| toggle
```

1. On a click, macOS opens the app. The toggle is sandboxed by macOS and cannot change the firewall itself.
2. The app saves the firewall state, then asks macOS to block everything. It then reads the real state again instead of assuming that the change worked.
3. It stops local Supabase stacks, opens your VPN and shows the report.
4. Every 10 seconds, and whenever the network changes, it reads the firewall again, checks the VPN and updates the state file. Once that file is more than 90 seconds old, it is no longer trusted: the state shown becomes "Non vérifié".
5. If the VPN no longer protects the traffic, it checks again about 5 seconds later, then sends a single notification. It removes it when the VPN is back.
6. When turned off, it restores the saved state. If the firewall was off before, it is turned off again.

### Why it works this way

| Choice | Reason |
|---|---|
| A password, not Touch ID | macOS refuses Touch ID in this prompt for apps that Apple has not notarized, which requires a paid developer account. |
| No permanent administrator service | It would avoid the password, but would run all the time with full rights. |
| The app stays open | Without it, nothing would know whether the firewall is still on. |
| The VPN is not connected for you | Every VPN app connects in its own way. ProtectGo opens yours, then checks where traffic really goes. |
| Supabase is not restarted | You choose which databases to restart, and when. |

## Privacy

ProtectGo sends no data: no account, no statistics, no server. To check ports, it only connects to your own Mac's addresses. Alerts are created by the app itself, without going through a server.

| What is stored | Where |
|---|---|
| The state shown by the toggle | `~/Library/Application Support/ProtectGo/state` |
| The chosen VPN app and projects folder | The `com.niko.protectgo` preferences |
| The firewall state before activation, erased once blocking is lifted | The `com.niko.protectgo` preferences |

The report shows project and app names, but it is not stored. Read it again before sharing a screenshot.

## Security rules of the code

- A check that fails gives a warning, never a green result.
- Nothing found inside a project is executed: no git hooks, filters or fsmonitor, and no local CLI.
- Docker volumes are never removed.
- The password prompt warns when the firewall is about to be turned off completely.
- If the app crashes, a second process withdraws the "Entrées bloquées" state. Nothing permanent is installed.
- `build.sh` refuses to install a debuggable build.

## Troubleshooting

| Problem | Solution |
|---|---|
| The toggle shows "Non vérifié" | Open ProtectGo. |
| ProtectGo is missing from Control Center | Open the app once, then reopen **Edit Controls**. |
| File or screen sharing no longer works | Blocking causes this. Turn ProtectGo off on a trusted network. |
| `build.sh` fails right away | Check that the "Apple Development" certificate exists in Xcode. |
| A message says `xcodebuild` requires Xcode | Run `sudo xcode-select -s /Applications/Xcode.app`, then try again. |
| The old version is still there after an update | Quit ProtectGo with ⌘Q, then reopen it. |
| The Wi-Fi login page does not open | Turn the VPN off while you complete it, then reconnect it right away. |
| The message says your VPN did not open | Open it yourself: the firewall stays on. If the app cannot be found, choose it again with the gear. |
| No VPN alert appears | Check the permission with the gear, and check that no Focus mode is on. |
| A Supabase stack no longer answers | It was stopped on activation. Run `supabase start` in its project. |

## Uninstall

1. **Turn ProtectGo off first**, so that your firewall returns to its previous state. Otherwise it keeps blocking everything.
2. Quit the app with ⌘Q.
3. Remove the toggle in **Edit Controls**.
4. Move `~/Applications/ProtectGo.app` and `~/Library/Application Support/ProtectGo` to the Trash.
5. Erase the preferences. If the command says they do not exist, there is nothing to erase:

```bash
defaults delete com.niko.protectgo
```

If you deleted the app without turning it off, lift the blocking in System Settings › Network › Firewall.

## Develop

```bash
./build.sh --no-install
```

This builds the app and runs the tests without installing.

`release.sh` prepares the future download. It needs a paid Apple Developer account and has not been tried end to end yet.

| Folder | Contents |
|---|---|
| `App/` | The app, its checks, its tests and its icon |
| `Control/` | The Control Center toggle, sandboxed by macOS |
| `Shared/` | Code used by both |
| `Config/` | The toggle's settings and entitlements |
| `docs/` | The logo and the screenshots |

## License

[MIT](LICENSE): you may use, modify and share this code, as long as you keep the author's notice.
