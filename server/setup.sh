#!/bin/sh
# One-time setup of the Lockdown dedicated server on the droplet. Run as root, from this folder:  sh setup.sh
# Creates the lockdown user and /opt/lockdown, installs the systemd service, and opens the game's ports in ufw.
# The game itself is uploaded with deploy.ps1, which also starts the service.
set -e

LOBBY_PORTS="5000:5002" # one per lobby: starting_lobby_port up to starting_lobby_port + max_server_lobbies - 1 (see configuration.gd)

id lockdown >/dev/null 2>&1 || useradd --system --home /opt/lockdown --shell /usr/sbin/nologin lockdown
mkdir -p /opt/lockdown
chown lockdown /opt/lockdown

cp lockdown.service /etc/systemd/system/lockdown.service
systemctl daemon-reload
systemctl enable lockdown

if command -v ufw >/dev/null 2>&1; then
	ufw allow 3000/udp comment "Lockdown server"
	ufw allow "$LOBBY_PORTS/udp" comment "Lockdown lobbies"
	# port 4000 (lobbies to their lobby manager) stays closed: the game only listens on it from this machine
else
	echo "ufw not found: open UDP 3000 and $LOBBY_PORTS in your firewall yourself"
fi

echo "Setup done. Upload the game with deploy.ps1 (it starts the service)."
echo "If the droplet also has a DigitalOcean Cloud Firewall, open the same UDP ports there."
