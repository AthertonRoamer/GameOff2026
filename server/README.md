# Dedicated server

Runs Lockdown's dedicated server on the droplet (159.89.237.170) as a systemd service. Players reach it from the online menu, which connects to `server_ip` in the game configuration.

## First time
1. Install the Linux export templates (Editor → Manage Export Templates) and export the **Linux** preset (x86_64, release) into `exports/server/`.
2. In PowerShell, from the project folder (change the path to wherever your copy of the project is):
   ```powershell
   cd C:\Users\Riyri\Documents\GitHub\GameOff2026
   scp -r server root@159.89.237.170:/root/lockdown-setup
   ssh root@159.89.237.170 "cd /root/lockdown-setup && sh setup.sh"
   .\server\deploy.ps1 -Build exports\server
   ```
   - `scp` copies this folder to the droplet.
   - `ssh ... setup.sh` sets up the droplet: the `lockdown` user, `/opt/lockdown`, the service, and the firewall ports. It's safe to run again.
   - `deploy.ps1` uploads the game and starts the server.

If PowerShell says "running scripts is disabled on this system", allow your own scripts once with `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`, or run the deploy as `powershell -ExecutionPolicy Bypass -File .\server\deploy.ps1 -Build exports\server`.

These commands use your SSH key through an `~/.ssh/config` entry for `159.89.237.170` (`User root`, `IdentityFile` = your key). Without one, add `-i <path to your key>` to `scp` and `ssh`.

## Each new build
Bump `application/config/version`, export the Linux preset into `exports/server/`, then:
```powershell
cd C:\Users\Riyri\Documents\GitHub\GameOff2026
.\server\deploy.ps1 -Build exports\server
```
Players need the same version as the server (the server turns others away), and the restart ends matches in progress.

## Checking on it
- Live log: `ssh root@159.89.237.170 journalctl -u lockdown -f`
- Stop / start: `systemctl stop lockdown` / `systemctl start lockdown` (stopping also stops its lobbies)
- Memory: `free -h`. Each lobby uses about 350 MB; lower `max_server_lobbies` on a small droplet.

## Ports (UDP)
| Port | What | Open? |
|---|---|---|
| 3000 | the server: lobby list, creating lobbies | yes |
| 5000–5002 | one per lobby (`starting_lobby_port`, up to `max_server_lobbies`) | yes |
| 4000 | lobbies to the server, on the droplet itself | no (the game only listens on 127.0.0.1) |

If you change `max_server_lobbies`, change `LOBBY_PORTS` in `setup.sh` and the firewall rule to match.
