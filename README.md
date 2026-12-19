# Mode voyage

A macOS 26+ Control Center toggle that protects the Mac on public Wi-Fi.

- **On**: blocks non-essential incoming connections and enables stealth mode (macOS asks for the password), stops local Supabase stacks while keeping their data, opens NordVPN, then shows a security report.
- **Off**: restores the firewall settings found before activation.

The control shows the real firewall state. While the app runs, it checks the firewall, the VPN and the TCP ports every 10 s; the rest of the report shows its own time. The app stays open while the mode is on. If it quits or crashes, the control switches to "Non vérifié" instead of claiming protection.

## Security rules

- A check that fails is reported as a warning, never as a success.
- Nothing found inside a project is executed: Supabase is stopped through Docker Desktop's own CLI, on the local engine only, and git runs without the repository's fsmonitor, hooks or filters.
- Docker volumes are never removed.
- The password prompt says when the firewall is about to be turned off completely.
- `build.sh` refuses to install a debuggable build.

## Known limits

- UDP services are not checked, nor are system services outside the list in `App/SystemServices.swift`. macOS hides the full socket list from third-party apps: `netstat` returns nothing when launched from here.
- VPN: DNS leaks are not checked, and one direct route to a public host is accepted, since a VPN may need it to reach its server.
- Ports published by Docker Desktop are blocked by the firewall (checked on 2026-12-19 from the firewall log and a phone on the same wifi). They stay a warning: in a test made from the Mac itself, the very first connection went through while the firewall was still registering Docker.
- Docker Desktop restarts the containers that were running when it was last closed. The app reports them but only stops them when the mode is turned on.

## Build and install

```bash
./build.sh               # build, self-test, install into ~/Applications
./build.sh --no-install  # build and self-test only
```

## Check without changing anything

```bash
~/Applications/ModeVoyage.app/Contents/MacOS/ModeVoyage --audit
```

## Layout

- `App/`: the app (not sandboxed); changes the firewall and runs the checks
- `Control/`: the Control Center extension (sandboxed); displays the state
- `Shared/`: code compiled into both
