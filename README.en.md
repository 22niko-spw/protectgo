<p align="center"><img src="docs/logo.svg" width="128" alt="ProtectGo logo: an orange suitcase shaped like a shield"></p>

<h1 align="center">ProtectGo</h1>

<p align="center">Protects your Mac on public Wi-Fi, in one click from Control Center.</p>

<p align="center"><a href="https://22niko-spw.github.io/protectgo/en/">Website</a> · <a href="README.md">Français</a> · English</p>

On a train, in a café or at a hotel, other devices on the network can try to reach your Mac. ProtectGo blocks non-essential incoming connections, stops your local Supabase databases, opens your VPN and tells you what is left to fix. If your VPN drops along the way, a notification warns you.

The app is in English or French. It follows your Mac's language, and shows English if that is another one.

<p align="center"><img src="docs/app.en.png" width="480" alt="ProtectGo window: protection is on, with a security report and one orange backup warning"></p>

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

When the firewall has to change, macOS asks for Touch ID or your password. ProtectGo sees neither. If you built the app yourself, only the password is offered.

## Install

You need macOS 26 or later. A VPN app and Docker Desktop are optional. The app is built for both Apple and Intel Macs, but has not been tried on Intel.

### Download the app

1. Download `ProtectGo-….zip` from the [latest release](https://github.com/22niko-spw/protectgo/releases/latest).
2. Open the zip and drag **ProtectGo** to the **Applications** folder.
3. Open the app and confirm if macOS asks you to. It has been checked by Apple.

To update, quit ProtectGo with ⌘Q, then replace the app with the new version. Your settings are kept.

ProtectGo is not on the App Store, where Apple forbids apps from asking for the administrator rights needed to change the firewall.

### Add the toggle

1. Open Control Center, then **Edit Controls**.
2. Search for **ProtectGo** and add it.

### Choose your VPN

<p align="center"><img src="docs/vpn.en.png" width="420" alt="ProtectGo's first screen: choose your VPN app, or say that you do not use one"></p>

When first opened, ProtectGo asks which VPN app to open on every activation. If you have none, tick **I do not use a VPN**.

Your choice is kept, even after turning protection off and quitting. To change it, click the gear: it applies right away, without restarting. If the chosen app is uninstalled, ProtectGo asks again the next time it opens.

If the chosen app does not look like a VPN, a warning appears, but you can continue: some real VPNs do not declare themselves to macOS.

This choice does not affect the check: ProtectGo looks at whether the Mac's traffic goes through a VPN tunnel, whatever the brand. Only NordVPN has been tested. For a VPN without an app, for instance one set up in System Settings, tick **I do not use a VPN**: it is still checked. A browser extension, or a VPN that covers only part of the traffic, shows as not connected.

### Choose your projects folder

The **Backup** line of the report checks the projects in `~/Projets`. If yours are elsewhere, click the gear, then **Change…** next to **Projects folder**. You can choose a folder that holds several projects, or a single project.

### Build the app from the code

This is the other way to install it, if you would rather start from the code. **An ordinary Apple account is enough, with no developer subscription.** First set up Xcode, only once:

1. Install [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 or later from the App Store, then open it once. It is a large download.
2. In Xcode, open **Settings › Accounts** and add your Apple account.
3. Click **Manage Certificates**, then **+** and **Apple Development**.

This certificate signs the app, so that macOS knows it comes from you.

Then, in the Terminal:

```bash
git clone https://github.com/22niko-spw/protectgo.git
cd protectgo
./build.sh
```

The script builds the app, runs its tests and installs it in `~/Applications`. Then open ProtectGo and choose your VPN.

To update, quit ProtectGo, then run `git pull` and `./build.sh` in the same folder.

Keep a single version of the app: this one, or the one you downloaded.

## Use

1. Before joining a public Wi-Fi network, click the toggle and confirm with Touch ID or your password.
2. Connect your VPN.
3. Read the report and fix anything that is not green.
4. Back on a trusted network, click again.

### VPN alert

While protection is on, a notification warns you if your VPN:

- is still not connected after about a minute;
- drops for more than about 5 seconds;
- is bypassed by the network.

macOS asks you to allow notifications on the first activation. The gear lets you check or change this permission. Merely losing Wi-Fi sends nothing. If you ticked **I do not use a VPN**, ProtectGo never asks you to connect one.

The alert arrives less than 20 seconds after the drop and does not block traffic. For that, turn on your VPN's kill switch if it has one. A Focus mode, such as Do Not Disturb, can hide the alert.

The app stays open while protection is on, even with its window closed: it is what watches the firewall.

| The toggle shows | Meaning |
|---|---|
| **Incoming blocked** | The firewall blocks non-essential incoming connections. This says nothing about the VPN. |
| **Off** | Full blocking is not active. |
| **Unverified** | The app is closed or cannot read the firewall. It may still be on, but nothing is watching it. |

## Read the report

Each line has a color: **green**, all good; **orange**, to check; **red**, to fix. A check that fails is never green.

| Line | What is checked |
|---|---|
| **Firewall** | The macOS firewall blocks all non-essential incoming connections. Stealth mode is mentioned when it is on. |
| **VPN** | IPv4 and IPv6 traffic goes through the tunnel, and the network adds no route to bypass it. |
| **Wi-Fi** | The network is encrypted, or your traffic goes through the VPN. ProtectGo does not read the network's name and does not ask for your location. |
| **Supabase** | No local Supabase database is running in Docker Desktop. |
| **TCP ports** | Your programs that listen on the network, and 16 common macOS services such as SSH, file sharing or screen sharing. The line is green if the firewall filters them. |
| **Disk** | FileVault encrypts the disk: without your password, a thief cannot read your files. |
| **Lock** | The delay before macOS asks for the password after sleep. |
| **Backup** | In your [projects folder](#choose-your-projects-folder), every project is in git and everything has been sent to its remote. |

The **Backup** line reports:

- projects without git or without a remote;
- uncommitted changes and unpushed commits;
- stashed changes that are on no remote branch;
- files whose changes git was told to ignore;
- projects that cannot be checked safely, because they define their own git filters.

It relies on the last exchange with the remote and does not replace a real backup of your Mac, such as Time Machine.

### What to do for each message

🟠 to check, 🔴 to fix. The app also shows how to fix the most common problems, with a button to the right setting for FileVault and the lock. Once the problem is solved, click **Refresh**.

| Line | Message | What to do |
|---|---|---|
| **Firewall** | 🔴 Off | Click **Turn On**. |
| | 🔴 Unreadable state | Click **Refresh**. If it persists, look at the firewall in System Settings › Network. |
| | 🟠 On, but accepts allowed apps | Click **Turn On** to block everything. |
| **VPN** | 🔴 This network diverts traffic out of the VPN | Leave this network, for instance for your phone's hotspot. |
| | 🟠 Not connected | Connect in your VPN app. |
| | 🟠 Connected, but IPv6 traffic goes around it | Turn on your VPN's IPv6 protection, if it has one. Otherwise, change network or VPN. |
| | 🟠 Connected, but the routes cannot be checked | Reconnect your VPN. |
| | 🟠 No internet connection | Join the Wi-Fi network and complete its login page. |
| **Wi-Fi** | 🟠 Open network | Connect your VPN, or use your phone's hotspot. |
| | 🟠 Outdated encryption, easy to break | Same solution: this network uses WEP or the first WPA. |
| | 🟠 The network's protection cannot be checked | Same solution, to be safe. |
| **Supabase** | 🟠 Running | Turn ProtectGo on, which stops it and keeps its data, or run `supabase stop` in the project. |
| | 🟠 Cannot be checked: Docker does not answer | Wait for Docker Desktop to finish starting, or quit it. Other engines, such as OrbStack, are not checked. |
| **TCP ports** | 🟠 Visible from the network | Click **Turn On** to filter them, or quit the apps listed. |
| | 🟠 Docker exposes ports, filtered by the firewall | Quit Docker Desktop if you are not using it. |
| | 🟠 Cannot be checked | Click **Refresh**. |
| **Disk** | 🔴 FileVault not confirmed | Turn on FileVault in System Settings › Privacy & Security, and keep the recovery key safe. |
| | 🔴 Being decrypted | Turn FileVault back on once decryption is finished. |
| | 🟠 Encryption not finished yet | Keep the Mac plugged in until it is done, and restart it if macOS asks. |
| **Lock** | 🟠 Password required 5 min after sleep | Choose "Immediately" in System Settings › Lock Screen. |
| | 🟠 Password after sleep not confirmed | Check the same setting. |
| **Backup** | 🟠 uncommitted, unpushed commit | Commit, then push the project listed. |
| | 🟠 no git, no remote | Create a git repository and link it to a service such as GitHub, or back the project up another way. |
| | 🟠 unsaved stash | Bring the changes back with `git stash pop`, then commit and push. |
| | 🟠 file hidden from git | Remove the flag with `git update-index --no-assume-unchanged <file>`. |
| | 🟠 custom git filters, not checked | Check the project yourself with `git status`, if you trust it. |
| | 🟠 unreadable | Open the project in the Terminal and run `git status` to see the error. |
| | 🟠 No project, or Cannot read the folder | [Choose your projects folder](#choose-your-projects-folder) with the gear. |

The firewall, VPN, Wi-Fi and ports are checked again every 10 seconds and whenever the network changes. The rest is checked at launch, on every toggle and with **Refresh**.

To get the report in the Terminal, without changing anything:

```bash
/Applications/ProtectGo.app/Contents/MacOS/ProtectGo --audit
```

If you built the app yourself, replace `/Applications` with `~/Applications`.

## What ProtectGo does not protect

- **Outgoing connections:** it does not protect against fake websites or malware that is already installed.
- **The VPN:** it is opened and checked, but connecting it is up to you. DNS leaks are not detected, and one direct route to a single public address is accepted, since a VPN may need it. In IPv6, the local network itself has a public address: a direct route to a block of that size (/64) is accepted too.
- **Wi-Fi:** an encrypted network is not necessarily safe. A fake one can have the same name and password as the real one. The VPN is still useful.
- **UDP ports:** they are not checked. Among system services, only those listed in `App/SystemServices.swift` are.
- **Docker:** its ports are blocked by the firewall but stay orange. In a test made from the Mac itself, the very first connection went through while the firewall was registering Docker. Docker Desktop also restarts the containers that were running when it was last closed: quit it if you are not using it.

## How it works

```mermaid
flowchart TD
    toggle["Control Center toggle"] -->|"a click opens the app"| app["ProtectGo app"]
    app -->|"with your approval"| firewall["macOS firewall"]
    app -->|"stops"| supabase["Local Supabase stacks"]
    app -->|"opens"| vpn["Your VPN app"]
    app -->|"updates"| state["State file"]
    watchdog["Second process"] -.->|"watches"| app
    watchdog -.->|"switches to Unverified if the app crashes"| state
    state -->|"is read by"| toggle
```

1. On a click, macOS opens the app. The toggle is sandboxed by macOS and cannot change the firewall itself.
2. The app saves the firewall state, then asks macOS to block everything. It then reads the real state again instead of assuming that the change worked.
3. It stops local Supabase stacks, opens your VPN and shows the report.
4. Every 10 seconds, and whenever the network changes, it reads the firewall again, checks the VPN, Wi-Fi and ports, and updates the state file. Once that file is more than 90 seconds old, it is no longer trusted: the state shown becomes "Unverified".
5. If the VPN no longer protects the traffic, it checks again about 5 seconds later, then sends a single notification. It removes it when the VPN is back.
6. When turned off, it restores the saved state. If the firewall was off before, it is turned off again.

### Why it works this way

| Choice | Reason |
|---|---|
| Touch ID only with the downloaded version | In this prompt, macOS reserves Touch ID for apps checked by Apple. An app built with `build.sh` always asks for the password. |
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
- If the app crashes, a second process withdraws the "Incoming blocked" state. Nothing permanent is installed.
- `build.sh` refuses to install a debuggable build.

## Troubleshooting

| Problem | Solution |
|---|---|
| The toggle shows "Unverified" | Open ProtectGo. |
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
4. Move ProtectGo, in the Applications folder (or `~/Applications` if you built it), and `~/Library/Application Support/ProtectGo` to the Trash.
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

`release.sh` prepares the download: it signs the app, has it checked by Apple and creates the zip. It needs a paid Apple Developer account and publishes nothing by itself.

| Folder | Contents |
|---|---|
| `App/` | The app, its checks, its tests and its icon |
| `Control/` | The Control Center toggle, sandboxed by macOS |
| `Shared/` | Code used by both |
| `Config/` | The toggle's settings and entitlements |
| `docs/` | The landing page, the logo and the screenshots |

## License

[MIT](LICENSE): you may use, modify and share this code, as long as you keep the author's notice.
