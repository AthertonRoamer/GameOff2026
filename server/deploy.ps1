## Uploads a Linux export of Lockdown to the droplet and restarts the server. Restarting ends any matches in progress.
## Usage:  .\server\deploy.ps1 -Build <folder with Lockdown.x86_64 and Lockdown.pck>
## Bump application/config/version before exporting: players need the same version as the server.
param(
	[Parameter(Mandatory = $true)][string]$Build,
	[string]$Server = "root@159.89.237.170",
	[string]$Name = "Lockdown" #the export's file name, without extension
)
$ErrorActionPreference = "Stop"
$binary = Join-Path $Build "$Name.x86_64"
$pack = Join-Path $Build "$Name.pck"
foreach ($file in $binary, $pack) {
	if (-not (Test-Path $file)) { throw "Missing $file. Export the Linux preset into $Build first." }
}

"Uploading..."
ssh $Server "mkdir -p /tmp/lockdown-upload"
if ($LASTEXITCODE -ne 0) { throw "Can't reach $Server over ssh" }
scp $binary $pack "${Server}:/tmp/lockdown-upload/"
if ($LASTEXITCODE -ne 0) { throw "Upload failed" }

"Installing and restarting..."
#the old build keeps running until the new files are in place, then the restart swaps them
ssh $Server "install -o lockdown -m 755 /tmp/lockdown-upload/$Name.x86_64 /opt/lockdown/ && install -o lockdown -m 644 /tmp/lockdown-upload/$Name.pck /opt/lockdown/ && rm -r /tmp/lockdown-upload && systemctl restart lockdown && sleep 3 && systemctl is-active lockdown && journalctl -u lockdown -n 15 --no-pager"
if ($LASTEXITCODE -ne 0) { throw "The server didn't start. See: ssh $Server journalctl -u lockdown -n 50" }
"Deployed."
