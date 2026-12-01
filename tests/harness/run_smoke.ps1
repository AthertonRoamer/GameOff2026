param(
	[string]$Godot = "C:\Users\yello\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe",
	[int]$TimeoutSeconds = 90,
	[switch]$Noray,
	[switch]$Rollback, #use RollbackGameManager and the probe game, and check every peer starts on the scheduled tick
	[switch]$Demo, #run the rollback demo: the first client shoots and moves, then every peer's view of every player must agree
	[switch]$NightShift, #the real game (game/game.tscn): the client works the door console from the lobby-checked spot; every peer must agree on doors (and the tick they changed on), flashlight and interact
	[switch]$Chat, #the real game: every player chats on its channels; each message must reach exactly the players on its channel, a forged one nobody, and the host's spam must be cut off (use -Clients 3 so there is an imposter)
	[switch]$Phases, #with the real game: run the phases before play (the role reveal). Without it every peer skips them (Game.debug_skip_phases), so play begins on the start tick
	[switch]$KillKey, #the real game: the client taps the debug kill key (K) twice; the client and the host must both see the player die (and the fall play) and then come back
	[switch]$Items, #the real game: the host makes the client a technician, who puts the portable generator down, must be shown the prompt to pick it up, and picks it up with E
	[switch]$Hold, #the client and then the host hold each weapon for 3 s; prints every shot event each saw (diagnostic, no pass/fail on cadence)
	[switch]$Combat, #the first client kills the host's player with projectiles; every peer must see it die and respawn at the same place
	[switch]$Moving, #shooter and target run side by side and the shooter fires at where it sees the target; reports how many shots hit
	[switch]$NoLagComp, #with -Moving: the lobby does not rewind targets, for comparison
	[switch]$Leave, #with -Demo: the first client leaves the game gracefully; the host must notice and keep running
	[switch]$Kill, #with -Demo: the first client's process is killed; the host must notice (after ENet times it out) and keep running
	[int]$Clients = 1, #client processes. The first one acts, any others only observe (3 players = -Clients 2)
	[int]$Rounds = 1, #games played back to back in the same lobby (use with -Demo)
	[int]$SoakSeconds = 0, #the real game runs this long with nothing scripted (see run_soak.ps1). Set -TimeoutSeconds well above it
	[switch]$SoakMove, #with -SoakSeconds: every player walks a square instead of standing still
	[double]$LatencyMs = 0, #one-way delay added to the first client's connection through tests/harness/latency_proxy.py
	[double]$BandwidthKBps = 0, #the same proxy: cap each direction to this many kB/s
	[double]$StallSeconds = 0, #the same proxy: nothing gets through for this long, from the moment the match's traffic begins
	[double]$JitterMs = 0,
	[double]$LossPercent = 0
)

# Launches a host and client harness processes, waits for them, prints their output and a PASS/FAIL line.
$project = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$logDir = Join-Path $env:TEMP "godot_smoke"
New-Item -ItemType Directory -Force $logDir | Out-Null
$hostOut = Join-Path $logDir "host.out"; $hostErr = Join-Path $logDir "host.err"
Remove-Item (Join-Path $logDir "*.out"), (Join-Path $logDir "*.err"), (Join-Path $logDir "lobby_hitch.log"), (Join-Path $logDir "lobby.log") -ErrorAction SilentlyContinue

$scene = "res://tests/harness/harness.tscn"
$common = @()
if ($Noray) { $common += "--noray" }
if ($Rollback) { $common += "--rollback" }
if ($Demo -or $Leave -or $Kill -or $Combat -or $Hold) { $common += "--demo" }
if ($Moving) { $common += "--moving" }
if ($Combat) { $common += "--combat" }
if ($Hold) { $common += "--hold" }
if ($NightShift) { $common += "--night-shift" }
if ($Chat) { $common += "--chat" }
if ($Phases) { $common += "--phases" }
if ($KillKey) { $common += @("--night-shift", "--killkey") }
if ($Items) { $common += @("--night-shift", "--items") }
if ($Leave) { $common += "--leave" }
if ($Kill) { $common += "--kill" }
if ($SoakSeconds -gt 0) { $common += @("--soak", $SoakSeconds) }
if ($SoakMove) { $common += "--soak-move" }
$common += @("--players", ($Clients + 1), "--rounds", $Rounds)
$hostArgs = @("--path", "`"$project`"", $scene, "--", "--role", "host") + $common
if ($NoLagComp) { $hostArgs += "--no-lagcomp" }
$hostProc = Start-Process $Godot -WorkingDirectory $project -PassThru -NoNewWindow -ArgumentList $hostArgs `
	-RedirectStandardOutput $hostOut -RedirectStandardError $hostErr

$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
while ((Get-Date) -lt $deadline -and -not ((Test-Path $hostOut) -and (Select-String -Path $hostOut -Pattern "HOST_READY|FAIL" -Quiet))) {
	Start-Sleep -Milliseconds 500
}

$proxyProc = $null
if ($LatencyMs -gt 0 -or $JitterMs -gt 0 -or $LossPercent -gt 0 -or $BandwidthKBps -gt 0 -or $StallSeconds -gt 0) {
	$proxyOut = Join-Path $logDir "proxy.out"; $proxyErr = Join-Path $logDir "proxy.err"
	$proxyProc = Start-Process py -PassThru -NoNewWindow `
		-ArgumentList "-3", "`"$PSScriptRoot\latency_proxy.py`"", "--listen", "5100", "--target", "5000", "--delay-ms", $LatencyMs, "--jitter-ms", $JitterMs, "--loss", $LossPercent, "--kbps", $BandwidthKBps, "--stall", $StallSeconds `
		-RedirectStandardOutput $proxyOut -RedirectStandardError $proxyErr
	Start-Sleep -Seconds 1
}

# client 1 acts and (if asked) goes through the proxy; the others observe and join directly
$clientProcs = @(); $clientOuts = @(); $clientErrs = @()
foreach ($n in 1..$Clients) {
	$suffix = if ($n -eq 1) { "" } else { "$n" }
	$out = Join-Path $logDir "client$suffix.out"; $err = Join-Path $logDir "client$suffix.err"
	$clientArgs = @("--path", "`"$project`"", $scene, "--", "--role", "client", "--name", "ClientPlayer$n") + $common
	if ($Noray) {
		$gameId = (Select-String -Path $hostOut -Pattern "\[HOST\] GAME_ID (\S+)").Matches.Groups[1].Value
		$clientArgs += @("--game-id", $gameId)
	}
	if ($n -gt 1) { $clientArgs += "--observer" }
	elseif ($null -ne $proxyProc) { $clientArgs += @("--join-port", "5100") }
	$clientProcs += Start-Process $Godot -WorkingDirectory $project -PassThru -NoNewWindow -ArgumentList $clientArgs `
		-RedirectStandardOutput $out -RedirectStandardError $err
	$clientOuts += $out; $clientErrs += $err
	Start-Sleep -Seconds 2
}

$killed = $false
$allProcs = @($hostProc) + $clientProcs
while ((Get-Date) -lt $deadline -and -not (($allProcs | Where-Object { -not $_.HasExited }).Count -eq 0)) {
	if ($Kill -and -not $killed -and (Select-String -Path $clientOuts[0] -Pattern "\[CLIENT\] GAME_STARTED" -Quiet)) {
		Start-Sleep -Seconds 1
		Stop-Process -Id $clientProcs[0].Id -Force
		$killed = $true
		"(killed the first client process)"
	}
	Start-Sleep -Milliseconds 500
}

foreach ($p in ($allProcs + @($proxyProc))) { if ($null -ne $p -and -not $p.HasExited) { Stop-Process -Id $p.Id -Force } }
Start-Sleep -Seconds 1

"----- HOST -----"; Get-Content $hostOut | Where-Object { $_ -match '^\[HOST\]|ERROR|SCRIPT' }
foreach ($n in 1..$Clients) {
	"----- CLIENT $n -----"; Get-Content $clientOuts[$n - 1] | Where-Object { $_ -match '^\[CLIENT\]|ERROR|SCRIPT' }
}
"----- STDERR (host/clients) -----"; Get-Content (@($hostErr) + $clientErrs) -ErrorAction SilentlyContinue | Select-Object -First 20

$ok = Select-String -Path $hostOut -Pattern "\[HOST\] DONE" -Quiet
foreach ($n in 1..$Clients) {
	if ($Kill -and $n -eq 1) { continue } #killed on purpose, it never finishes
	if (-not (Select-String -Path $clientOuts[$n - 1] -Pattern "\[CLIENT\] DONE" -Quiet)) { "client $n did not finish"; $ok = $false }
}

if ($Rollback) {
	$pattern = "scheduled_tick=(\d+) started_at_tick=(-?\d+)"
	$reports = @(Select-String -Path (@($hostOut) + $clientOuts) -Pattern $pattern | ForEach-Object { $_.Matches[0] })
	if ($reports.Count -lt $Clients + 1) {
		"ROLLBACK START: expected $($Clients + 1) start reports, found $($reports.Count)"; $ok = $false
	} else {
		$ticks = @($reports | ForEach-Object { "$($_.Groups[1].Value)/$($_.Groups[2].Value)" } | Select-Object -Unique)
		"ROLLBACK START: scheduled/started per peer: $(($reports | ForEach-Object { "$($_.Groups[1].Value)/$($_.Groups[2].Value)" }) -join ', ')"
		$aligned = $reports.Count -gt 0 -and ($ticks.Count -eq 1) -and ($ticks[0].Split('/')[0] -eq $ticks[0].Split('/')[1])
		if ($aligned) { "ROLLBACK START: aligned" } else { "ROLLBACK START: MISALIGNED"; $ok = $false }
	}
}


if ($KillKey) {
	# whichever peer drew the attackers' side presses K (the match ends when the last attacker is out, so that is the death that could end it)
	$actorFile = (@($hostOut) + $clientOuts) | Where-Object { Select-String -Path $_ -Pattern "KILLKEY_ACTOR" -Quiet } | Select-Object -First 1
	if ($null -eq $actorFile) { "KILLKEY: no peer played the attacker"; $ok = $false } else {
		$watcherFile = (@($hostOut) + $clientOuts) | Where-Object { $_ -ne $actorFile } | Select-Object -First 1
		"KILLKEY: the attacker is $(Split-Path $actorFile -Leaf)"
		$line = (Select-String -Path $actorFile -Pattern "KILLKEY_ACTOR after_K died=(\w+) health=(\d+) skin=(\w+) frame=(\d+) playing=(\w+) legs_visible=(\w+) match_ended=(\w+) end_screen=(\w+)").Matches
		if ($line.Count -eq 0) { "KILLKEY: the attacker reported nothing"; $ok = $false } else {
			$g = $line[0].Groups
			"KILLKEY: after K: died=$($g[1].Value) health=$($g[2].Value) pose=$($g[3].Value) frame $($g[4].Value) still playing=$($g[5].Value) legs visible=$($g[6].Value) match ended=$($g[7].Value) end screen=$($g[8].Value)"
			if ($g[1].Value -ne "True" -or $g[2].Value -ne "0") { "KILLKEY: the player did not die"; $ok = $false }
			if ($g[3].Value -ne "death_front" -or $g[5].Value -ne "False" -or $g[6].Value -ne "False") { "KILLKEY: the first kill (shot from the front) should play death_front, play out and hold"; $ok = $false }
			if ($g[7].Value -ne "false" -and $g[7].Value -ne "False") { "KILLKEY: the match ended over the debug kill"; $ok = $false }
			if ($g[8].Value -ne "false" -and $g[8].Value -ne "False") { "KILLKEY: the end screen came up over the debug kill"; $ok = $false }
		}
		$back = (Select-String -Path $actorFile -Pattern "KILLKEY_ACTOR after_second_K back=(\w+) health=(\d+) legs_visible=(\w+) active=(\w+)").Matches
		if ($back.Count -eq 0) { "KILLKEY: no report after the second K"; $ok = $false } else {
			$g = $back[0].Groups
			"KILLKEY: after the second K: back=$($g[1].Value) health=$($g[2].Value) legs visible=$($g[3].Value) active=$($g[4].Value)"
			if ($g[1].Value -ne "True" -or $g[2].Value -ne "50" -or $g[3].Value -ne "True" -or $g[4].Value -ne "True") { "KILLKEY: the player did not come back"; $ok = $false }
		}
		$second = (Select-String -Path $actorFile -Pattern "KILLKEY_ACTOR second_kill died=(\w+) fall=(\w+) mirrored=(\w+) frame=(\d+) match_ended=(\w+)").Matches
		if ($second.Count -eq 0) { "KILLKEY: no report of the second kill"; $ok = $false } else {
			$g = $second[0].Groups
			"KILLKEY: second kill (from 45 degrees right): died=$($g[1].Value) fall=$($g[2].Value) mirrored=$($g[3].Value) frame $($g[4].Value) match ended=$($g[5].Value)"
			if ($g[1].Value -ne "True" -or $g[2].Value -ne "death_front_right" -or $g[3].Value -match "(?i)true" -or $g[5].Value -match "(?i)true") { "KILLKEY: the second kill should fall from the front right, not mirrored, without ending the match"; $ok = $false }
		}
		$saw = @(Get-Content $watcherFile | Select-String "KILLKEY_WATCHER saw_health=(\d+) skin_dead=(\w+) fall=(\S+) mirrored=(\w+)" | ForEach-Object { "health $($_.Matches[0].Groups[1].Value) dead=$($_.Matches[0].Groups[2].Value)" + $(if ($_.Matches[0].Groups[3].Value -ne "-") { " fall=$($_.Matches[0].Groups[3].Value)" } else { "" }) })
		"KILLKEY: the other peer saw the attacker's player: $($saw -join ' -> ')"
		if (-not ($saw -contains "health 0 dead=True fall=death_front") -or -not ($saw -contains "health 0 dead=True fall=death_front_right") -or -not ($saw -contains "health 50 dead=False")) { "KILLKEY: the other peer did not see the death and the return"; $ok = $false }
		$fin = (Select-String -Path $watcherFile -Pattern "KILLKEY_WATCHER final match_ended=(\w+) end_screen=(\w+)").Matches
		if ($fin.Count -gt 0) {
			"KILLKEY: the other peer: match ended=$($fin[0].Groups[1].Value) end screen=$($fin[0].Groups[2].Value)"
			if ($fin[0].Groups[1].Value -match "(?i)true" -or $fin[0].Groups[2].Value -match "(?i)true") { "KILLKEY: the other peer saw the match end"; $ok = $false }
		}
	}
}
if ($NightShift) {
	$reports = @()
	foreach ($file in (@($hostOut) + $clientOuts[0])) {
		$m = (Select-String -Path $file -Pattern "NS_RESULT doors=(\w+) changes=(\{.*\}) players=\[(.*)\]").Matches
		if ($m.Count -eq 0) { "NIGHT SHIFT: $(Split-Path $file -Leaf) sent no report"; $ok = $false; continue }
		$reports += ,@($m[0].Groups[1].Value, $m[0].Groups[2].Value, $m[0].Groups[3].Value)
		"NIGHT SHIFT: $(Split-Path $file -Leaf): doors $($m[0].Groups[1].Value) changes $($m[0].Groups[2].Value)"
		"NIGHT SHIFT:   players $($m[0].Groups[3].Value)"
	}
	$shotsHost = (Select-String -Path $hostOut -Pattern "NS_SHOTS seen=(\d+)").Matches
	$shotsClient = (Select-String -Path $clientOuts[0] -Pattern "NS_SHOTS seen=(\d+)").Matches
	if ($shotsHost.Count -eq 0 -or $shotsClient.Count -eq 0) { "NIGHT SHIFT: no shot counts reported"; $ok = $false }
	else {
		"NIGHT SHIFT: the client fired $($shotsClient[0].Groups[1].Value) shots, the host saw $($shotsHost[0].Groups[1].Value)"
		if ([int]$shotsClient[0].Groups[1].Value -lt 3 -or $shotsHost[0].Groups[1].Value -ne $shotsClient[0].Groups[1].Value) { "NIGHT SHIFT: every shot must be seen by every peer"; $ok = $false }
	}
	$blocked = (Select-String -Path $hostOut -Pattern 'NS_BLOCKED occupant=(\d+) own_id=(\d+) opened=(\w+) prompt="(.*)"').Matches
	if ($blocked.Count -eq 0) { "NIGHT SHIFT: the host never tried the console the client was at"; $ok = $false }
	else {
		"NIGHT SHIFT: the host tried the console the client was at: opened=$($blocked[0].Groups[3].Value), it says '$($blocked[0].Groups[4].Value)'"
		if ($blocked[0].Groups[3].Value -match "(?i)true" -or $blocked[0].Groups[1].Value -eq $blocked[0].Groups[2].Value -or $blocked[0].Groups[4].Value -notmatch "in use") { "NIGHT SHIFT: a second player must not be able to use a console somebody is at"; $ok = $false }
	}
	if ($reports.Count -eq 2) {
		foreach ($r in $reports) {
			$expected = "COOC" + ("O" * [Math]::Max(0, $r[0].Length - 4)) #doors 0 and 3 closed by the test, every other door open, however many the map has
			if ($r[0].Length -lt 4 -or $r[0] -ne $expected) { "NIGHT SHIFT: doors should be $expected (door 1, asked for from the spawn, must stay open)"; $ok = $false } }
		if ($reports[0][1] -ne $reports[1][1]) { "NIGHT SHIFT: the doors changed on different ticks"; $ok = $false } else { "NIGHT SHIFT: doors changed on the same tick everywhere" }
		$clientId = ((Select-String -Path $clientOuts[0] -Pattern "DEMO_POS|GAME_STARTED me=(\d+)").Matches | Select-Object -First 1).Groups[1].Value
		foreach ($r in $reports) {
			if ($r[2] -notmatch "${clientId}:flash=false,interacting=true,torso=torso_typing") { "NIGHT SHIFT: the client's player should show flashlight off and the interact animation (id $clientId)"; $ok = $false }
		}
	}
}
function Get-Positions($file, $label) {
	$line = (Select-String -Path $file -Pattern "$label me=(\d+) (.*)$").Matches
	if ($line.Count -eq 0) { return $null }
	$result = @{ me = $line[0].Groups[1].Value; players = @{} }
	foreach ($e in $line[0].Groups[2].Value.Trim() -split ";") {
		if ($e -match "^(\d+)=(-?[\d.]+),(-?[\d.]+),(\d+)$") { $result.players[$Matches[1]] = @([double]$Matches[2], [double]$Matches[3], [int]$Matches[4]) }
	}
	return $result
}

if ($Hold) {
	foreach ($file in (@($hostOut) + $clientOuts[0])) {
		foreach ($line in (Select-String -Path $file -Pattern "HOLD_(HOST|CLIENT) (fire|alt)=\[(.*)\]")) {
			$m = $line.Matches[0]
			$ticks = @($m.Groups[3].Value -split ",\s*" | Where-Object { $_ -ne "" } | ForEach-Object { [int]$_ })
			$gaps = @(); for ($i = 1; $i -lt $ticks.Count; $i++) { $gaps += ($ticks[$i] - $ticks[$i-1]) }
			"HOLD: $($m.Groups[1].Value) $($m.Groups[2].Value): $($ticks.Count) events, gaps between them: $($gaps -join ' ')"
		}
	}
} elseif ($Combat) {
	foreach ($file in (@($hostOut) + $clientOuts)) {
		$name = Split-Path $file -Leaf
		$dead = Get-Positions $file "COMBAT_DEAD"
		$back = Get-Positions $file "COMBAT_RESPAWNED"
		if ($null -eq $dead -or $null -eq $back) { "COMBAT: $name sent no report"; $ok = $false; continue }
		$victims = @($dead.players.Keys | Where-Object { $dead.players[$_][2] -eq 0 })
		$survivors = @($dead.players.Keys | Where-Object { $dead.players[$_][2] -ne 0 })
		"COMBAT: $name saw dead: $($victims -join ',') (hp 0), survivors at hp $(($survivors | ForEach-Object { $dead.players[$_][2] }) -join ',')"
		if ($victims.Count -ne 1) { "COMBAT: expected exactly one dead player"; $ok = $false; continue }
		if (@($survivors | Where-Object { $dead.players[$_][2] -ne 100 }).Count -gt 0) { "COMBAT: a survivor was hurt"; $ok = $false }
		$v = $back.players[$victims[0]]
		"COMBAT: $name saw the victim respawn at ($($v[0]), $($v[1])) hp $($v[2]) (expected 400, 400, 100)"
		if ([math]::Abs($v[0] - 400.0) -gt 2.0 -or [math]::Abs($v[1] - 400.0) -gt 2.0 -or $v[2] -ne 100) { "COMBAT: respawn wrong"; $ok = $false }
	}
} elseif ($Moving) {
	$m =(Select-String -Path $hostOut -Pattern "MOVING_RESULT health=(\d+)").Matches
	if ($m.Count -eq 0) {
		"MOVING: no result found"; $ok = $false
	} else {
		$hits = (1000 - [int]$m[0].Groups[1].Value) / 25
		$s = (Select-String -Path $clientOuts[0] -Pattern "MOVING_SHOTS shots=(\d+) rtt_ms=(\d+) view_lag=(\d+)").Matches
		$fired = if ($s.Count -gt 0) { $s[0].Groups[1].Value } else { "?" }
		$rtt = if ($s.Count -gt 0) { "measured rtt $($s[0].Groups[2].Value) ms, view lag $($s[0].Groups[3].Value) ticks" } else { "" }
		"MOVING: latency ${LatencyMs}ms each way, lag compensation $(if ($NoLagComp) { 'OFF' } else { 'ON' }): $hits shots hit of $fired fired ($rtt)"
	}
} elseif ($Leave -or $Kill) {
	$d = (Select-String -Path $hostOut -Pattern "DEPARTURE_RESULT ok=(\w+) players=(\d+) seconds=([\d.]+)").Matches
	$r = (Select-String -Path $hostOut -Pattern "HOST_STILL_RUNS moved=(-?[\d.]+)").Matches
	if ($d.Count -eq 0 -or $r.Count -eq 0) {
		"DEPARTURE: no result found"; $ok = $false
	} else {
		"DEPARTURE: host noticed ok=$($d[0].Groups[1].Value), $($d[0].Groups[2].Value) players left, after $($d[0].Groups[3].Value) s; host's own player then moved $($r[0].Groups[1].Value) px"
		if ($d[0].Groups[1].Value -ne "True" -or [double]$r[0].Groups[1].Value -lt 100) { "DEPARTURE: host did not cope"; $ok = $false }
	}
} elseif ($Demo) {
	$hp = Get-Positions $hostOut "DEMO_POS"
	$acting = Get-Positions $clientOuts[0] "DEMO_POS"
	if ($null -eq $hp -or $null -eq $acting) {
		"DEMO: no position report found"; $ok = $false
	} else {
		$moved = $acting.players[$acting.me][0] - 200.0
		if ($Clients -eq 1) {
			"DEMO: client player moved $([math]::Round($moved,1)) px right (expected roughly 250)"
			if ($moved -lt 150 -or $moved -gt 350) { "DEMO: movement out of range"; $ok = $false }
		} else {
			"DEMO: client player moved $([math]::Round($moved,1)) px right (another player stands in the way, so less than 250 is expected)"
		}
		foreach ($n in 1..$Clients) {
			$cp = Get-Positions $clientOuts[$n - 1] "DEMO_POS"
			if ($null -eq $cp) { "DEMO: client $n sent no position report"; $ok = $false; continue }
			foreach ($id in $hp.players.Keys) {
				$a = $hp.players[$id]; $b = $cp.players[$id]
				if ($null -eq $b) { "DEMO: player $id missing for client $n"; $ok = $false; continue }
				$diff = [math]::Max([math]::Abs($a[0] - $b[0]), [math]::Abs($a[1] - $b[1]))
				# the first client's host-side opponent was hit exactly once (100 -> 75), nobody else was hit
				$shooterId = $acting.me
				$expected = if ($id -eq $shooterId) { 100 } elseif ($a[0] -eq 100.0 -and $a[1] -eq 100.0) { 75 } else { 100 }
				"DEMO: client $n, player ${id}: host sees ($($a[0]), $($a[1])) hp $($a[2]), client sees ($($b[0]), $($b[1])) hp $($b[2]), diff $([math]::Round($diff,2)), expected hp $expected"
				if ($diff -gt 2.0) { "DEMO: views disagree"; $ok = $false }
				if ($a[2] -ne $expected -or $b[2] -ne $expected) { "DEMO: health wrong"; $ok = $false }
			}
		}
		if ($Rounds -gt 1) {
			foreach ($round in 2..$Rounds) {
				foreach ($file in (@($hostOut) + $clientOuts)) {
					$p = Get-Positions $file "ROUND_$round POS"
					if ($null -eq $p) { "ROUNDS: round $round report missing in $(Split-Path $file -Leaf)"; $ok = $false; continue }
					foreach ($id in $p.players.Keys) {
						$e = $p.players[$id]
						$fresh = ($e[2] -eq 100) -and ($e[1] -eq 100.0) -and (@(100.0, 200.0, 300.0) -contains $e[0])
						if (-not $fresh) { "ROUNDS: round $round in $(Split-Path $file -Leaf): player $id is not fresh ($($e[0]), $($e[1]) hp $($e[2]))"; $ok = $false }
					}
				}
				"ROUNDS: round $round started on every peer with fresh players"
			}
		}
	}
	Select-String -Path $clientOuts[0] -Pattern "LOCAL_RESPONSE" | ForEach-Object { $_.Line }
}
if ($Chat) {
	# every player's report: its channels and what it got. A message on channel c must reach exactly the players on c; a forged one nobody
	$reports = @{}
	foreach ($m in (Select-String -Path (@($hostOut) + $clientOuts) -Pattern "CHAT_REPORT me=(\d+) channels=([\d,]*) got=(\S*) notices=(\d+) window=(\w+) header=(\w+)" | ForEach-Object { $_.Matches[0] })) {
		$reports[$m.Groups[1].Value] = @{ channels = @($m.Groups[2].Value.Split(',', [StringSplitOptions]::RemoveEmptyEntries)); got = @($m.Groups[3].Value.Split('|', [StringSplitOptions]::RemoveEmptyEntries)); notices = [int]$m.Groups[4].Value; window = $m.Groups[5].Value; header = $m.Groups[6].Value }
	}
	if ($reports.Count -lt $Clients + 1) { "CHAT: expected $($Clients + 1) reports, found $($reports.Count)"; $ok = $false }
	$sent = @(Select-String -Path (@($hostOut) + $clientOuts) -Pattern "CHAT_SENT me=(\d+) ch=(\d) text=(\S+)" | ForEach-Object { $_.Matches[0] })
	foreach ($s in $sent) {
		$entry = "$($s.Groups[2].Value):$($s.Groups[3].Value)"
		foreach ($id in $reports.Keys) {
			$should = $reports[$id].channels -contains $s.Groups[2].Value
			$has = $reports[$id].got -contains $entry
			if ($should -ne $has) { "CHAT: $entry " + $(if ($should) { "did not reach" } else { "LEAKED to" }) + " player $id"; $ok = $false }
		}
	}
	foreach ($id in $reports.Keys) {
		$r = $reports[$id]
		if (@($r.got | Where-Object { $_ -match 'forged_' }).Count -gt 0) { "CHAT: a forged message reached player $id"; $ok = $false }
		$wantHeader = "true" #every chat window names its channel (an imposter has a tab for each)
		if ($r.window -ne "true" -or $r.header -ne $wantHeader) { "CHAT: player $id window=$($r.window) header=$($r.header), expected window=true header=$wantHeader"; $ok = $false }
		"CHAT: player $id on channels [$($r.channels -join ',')] got $($r.got.Count) messages, $($r.notices) notices, header=$($r.header)"
	}
	$spammer = Select-String -Path $hostOut -Pattern "CHAT_SPAMMED me=(\d+)" | ForEach-Object { $_.Matches[0].Groups[1].Value } | Select-Object -First 1
	if ($null -ne $spammer) {
		$spamOwn = @($reports[$spammer].got | Where-Object { $_ -match 'spam_' }).Count
		"CHAT: the host spammed 8, $spamOwn went through, $($reports[$spammer].notices) refusals"
		if ($spamOwn -ge 8 -or $reports[$spammer].notices -lt 1) { "CHAT: the spam was not cut off"; $ok = $false }
	}
	if (@($sent).Count -eq 0) { "CHAT: nothing was sent"; $ok = $false }
	# pings go by the same channels: each must reach exactly the players on its channel, with its place and name, and be on their maps
	$pingGot = @{}; $onMaps = @{}
	foreach ($m in (Select-String -Path (@($hostOut) + $clientOuts) -Pattern "PING_REPORT me=(\d+) got=(\S*) on_maps=(\d+)" | ForEach-Object { $_.Matches[0] })) {
		$pingGot[$m.Groups[1].Value] = @($m.Groups[2].Value.Split('|', [StringSplitOptions]::RemoveEmptyEntries)); $onMaps[$m.Groups[1].Value] = [int]$m.Groups[3].Value
	}
	$pings = @(Select-String -Path (@($hostOut) + $clientOuts) -Pattern "PING_SENT me=(\d+) entry=(\S+)" | ForEach-Object { $_.Matches[0].Groups[2].Value })
	foreach ($entry in $pings) {
		foreach ($id in $reports.Keys) {
			$should = $reports[$id].channels -contains $entry.Substring(0, 1)
			$has = $pingGot[$id] -contains $entry
			if ($should -ne $has) { "PING: $entry " + $(if ($should) { "did not reach" } else { "LEAKED to" }) + " player $id"; $ok = $false }
		}
	}
	foreach ($id in $reports.Keys) {
		if (@($pingGot[$id] | Where-Object { $_ -match 'forged_' }).Count -gt 0) { "PING: a forged ping reached player $id"; $ok = $false }
		if ($onMaps[$id] -ne @($pingGot[$id]).Count) { "PING: player $id got $(@($pingGot[$id]).Count) pings but has $($onMaps[$id]) on its maps"; $ok = $false }
		"PING: player $id got $(@($pingGot[$id]).Count)"
	}
	if ($pings.Count -eq 0) { "PING: nothing was sent"; $ok = $false }
}
if ($ok) { "SMOKE: PASS" } else { "SMOKE: FAIL" }
