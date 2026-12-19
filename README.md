# Mode voyage

A macOS 26+ Control Center toggle that protects the Mac on public Wi-Fi.

- **On**: blocks every incoming connection and enables stealth mode (macOS asks for the password), stops local Supabase stacks while keeping their data, opens NordVPN, then shows a security report.
- **Off**: restores the firewall settings found before activation.

The control shows the real firewall state, refreshed every 10 s while the app runs. The app stays open while the mode is on.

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
