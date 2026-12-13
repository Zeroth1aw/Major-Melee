# Major Melee

Major Melee is a 2D fighting game built with Godot 4. Players choose engineering
disciplines and fight using movement, jumps, attacks, blocks, and discipline-specific
skills. The game supports same-screen play, LAN rooms, and a dedicated campus server.

## Run from source

Install Godot 4.7.2, open `client/project.godot`, and press **F5**.
Select **开始** on the title screen, then choose a mode.

| Mode | How to play |
| --- | --- |
| **校园联机** | Connect to the configured campus server. One player creates a room and shares its six-digit code. The other players enter that code. |
| **本地同屏** | Play with two sets of keys on one computer. Choose both characters and start the match. |
| **局域网 · 创建房间** | Start a LAN room and share the host address, UDP port, and six-digit room code shown in the lobby. |
| **局域网 · 加入房间** | Enter the host's LAN address and port, then enter the six-digit room code. |

Same-screen and LAN hosting start the server in the background. From source, keep
`client/` and `server/` next to each other. For the Windows release, extract
the entire archive, including the `server/` folder next to `Major Melee.exe`.
If a LAN guest cannot reach the host, check whether the machines can communicate
on the local network and whether the host allows inbound UDP on the displayed port.

## Connect to a dedicated server

Use the address supplied by the server operator. For a Windows build, open
PowerShell in the extracted client directory:

```powershell
$serverAddress = '192.0.2.10' # Replace with the actual server address.
& ".\Major Melee.exe" -- --host $serverAddress --port 7777
```

For source builds, pass the same arguments after `--` when starting Godot
with `--path client`. The default
endpoint is `127.0.0.1:7777`. By default, a room keeps its code through
successive matches until its owner leaves or creates another room.

To run a dedicated server from source, execute these commands from the repository root:

```bash
godot --headless --path server --import
godot --headless --path server -- --port 7777
```

For the Linux export, keep `major-melee-server.x86_64` and its `.pck` together
and run `./major-melee-server.x86_64 --headless -- --port 7777`.

## Controls

Remote players use the Player 1 bindings. Both columns are active in same-screen mode.

| Action | Player 1 | Player 2 |
| --- | --- | --- |
| Move | A / D | Left / Right |
| Jump | W | Up |
| Attack | U | / |
| Skills 1 / 2 / 3 | J / K / L | B / N / M |
| Block | S | Down |
| Electronic stun shot | E | . |

The software discipline also uses **Tab** to toggle its code-blade state.

## Project layout

- `client/` contains the menus, controls, graphics, animations, audio, and game views.
- `server/` contains room management, combat rules, physics, and match results.

The server owns gameplay rules across all three play modes. The client sends inputs
and renders the state received from the server.

## Current status

This is an early playable prototype. Character balance, visual polish, and some
effects are still subject to change.

## License

Add the project license here before publishing the repository publicly.
