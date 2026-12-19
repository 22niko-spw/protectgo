<p align="center"><img src="docs/logo.svg" width="128" alt="ProtectGo logo: an orange suitcase shaped like a shield"></p>

<h1 align="center">ProtectGo</h1>

<p align="center">Protects your Mac on public Wi-Fi, in one click from Control Center.</p>

<p align="center"><a href="README.md">Français</a> · English</p>

On a train, in a café or at a hotel, other devices on the network can try to reach your Mac. ProtectGo blocks non-essential incoming connections, stops your local Supabase databases, opens your VPN and tells you what is left to fix.

The app's interface is in French. Its labels are quoted below with their meaning.

## What the toggle does

| Turning on | Turning off |
|---|---|
| Blocks non-essential incoming connections and enables stealth mode | Restores the firewall to the state found before activation |
| Stops local Supabase stacks, keeping their data | Does not restart Supabase |
| Opens NordVPN, without connecting it for you | Does not close NordVPN |
| Shows a security report | Refreshes the report |

macOS asks for your password when the firewall has to change. ProtectGo never sees it.

## Install

You need:

- macOS 26 or later;
- Xcode 26 or later;
- an "Apple Development" certificate: in Xcode, add your (free) Apple account in Settings › Accounts, then open Manage Certificates.

NordVPN and Docker Desktop are optional.

From the project folder:

```bash
./build.sh
```

The script builds the app, runs its tests and installs it in `~/Applications`. Then open ProtectGo once.

### Add the toggle

1. Open Control Center, then **Edit Controls**.
2. Search for **ProtectGo** and add it.

## Use

1. Before joining a public Wi-Fi network, click the toggle and enter your password.
2. Connect your VPN.
3. Read the report and fix anything that is not green.
4. Back on a trusted network, click again.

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
| Sauvegarde (backup) | Git projects in `~/Projets` are committed and pushed |

The firewall, VPN and ports are checked again every 10 seconds. The rest is checked at launch, on every toggle and with **Actualiser** (refresh).

To get the report in the Terminal, without changing anything:

```bash
~/Applications/ProtectGo.app/Contents/MacOS/ProtectGo --audit
```

## What ProtectGo does not protect

- **Outgoing connections:** it does not protect against fake websites or malware that is already installed.
- **The VPN:** it is opened and checked, but connecting it is up to you. DNS leaks are not detected, and one direct route to a single public address is accepted, since a VPN may need it.
- **UDP ports:** they are not checked. Among system services, only those listed in `App/SystemServices.swift` are.
- **Docker:** its ports are blocked by the firewall but stay orange. In a test made from the Mac itself, the very first connection went through while the firewall was registering Docker. Docker Desktop also restarts the containers that were running when it was last closed: quit it if you are not using it.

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
| A Supabase stack no longer answers | It was stopped on activation. Run `supabase start` in its project. |

## Develop

```bash
./build.sh --no-install
```

This builds the app and runs the tests without installing.

| Folder | Contents |
|---|---|
| `App/` | The app, its checks, its tests and its icon |
| `Control/` | The Control Center toggle, sandboxed by macOS |
| `Shared/` | Code used by both |
| `Config/` | The toggle's settings and entitlements |
| `docs/` | The logo |

The app was first called "Mode voyage". Its internal identifiers (`com.niko.modevoyage`) keep that name, to preserve the settings and the toggle already placed.
