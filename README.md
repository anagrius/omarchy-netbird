# NetBird for Omarchy

Native Omarchy bar widget for the [NetBird](https://netbird.io) client.

## Install

```bash
omarchy plugin add https://github.com/anagrius/omarchy-netbird.git --enable
```

Then place it if you want:

```bash
omarchy bar move anagrius.netbird --section right
```

## Remove

```bash
omarchy plugin remove anagrius.netbird
```

## Features

- Live connected/disconnected state with the official NetBird mark
- Left-click panel and right-click toggle
- Device identity, NetBird IP, active profile, peer and relay health
- Profile switching
- Network resource selection
- Connected, connecting, and idle peer browser
- Peer copy menu and one-click NetBird SSH terminal
- Managed DNS, service health, versions, session expiry, and recent events
- Keyboard navigation and IPC actions

## Controls

- Left click: open panel
- Right click: toggle NetBird
- Middle click: refresh
- `j`/`k` or arrows: navigate
- `Enter`/`Space`: activate
- `t`: toggle
- `r`: refresh
- `o`: open the NetBird admin console
- `c`: copy selected peer IP
- `n`: copy selected peer name
- `d`: copy selected peer FQDN
- `s`: open NetBird SSH to selected connected peer
- `Esc`: close

## Requirements

- `netbird` CLI on `PATH`
- `wl-copy` for clipboard copy actions
- `xdg-terminal-exec` for NetBird SSH
- A browser launchable via `omarchy-launch-browser` for the admin console

## Settings

| Key | Default | What it does |
|---|---|---|
| `refreshIntervalSec` | `15` | How often status is re-polled |
| `adminUrl` | `https://app.netbird.io/peers` | Console opened with `o` |

```bash
omarchy bar set anagrius.netbird refreshIntervalSec 10
omarchy bar set anagrius.netbird adminUrl 'https://app.netbird.io/peers'
```

## Icon

Renders the official NetBird bird as a monochrome bar mark, colored with the
theme foreground like the other Omarchy icons. Dimmed with a slash when
disconnected, and a warning badge when login or management/signal health
needs attention.

## License

MIT. NetBird and the NetBird mark are trademarks of their respective owners.
