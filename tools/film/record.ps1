# Records the tutorial film to tools/film/out/lockdown_tutorial.avi (1920x1080, 30 fps, with the game's sound).
# Movie Maker takes its picture size from the window, so a window size override is put in place for the run and taken away after.
param([string]$godot = "C:\Users\yello\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe", [string]$only = "")
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$out = Join-Path $PSScriptRoot "out"
New-Item -ItemType Directory -Force $out | Out-Null
$override = Join-Path $project "override.cfg"
if (Test-Path $override) { throw "override.cfg already exists in the project: move it aside first" }
[IO.File]::WriteAllText($override, "[display]`n`nwindow/size/window_width_override=1920`nwindow/size/window_height_override=1080`n")
try {
	$arguments = @("--path", "`"$project`"", "--resolution", "1920x1080", "--fixed-fps", "30", "--write-movie", "`"$out\lockdown_tutorial.avi`"", "res://tools/film/tutorial_film.tscn")
	if ($only -ne "") { $arguments += @("--", "--only=$only") }
	$run = Start-Process $godot -ArgumentList $arguments -PassThru -NoNewWindow -RedirectStandardOutput "$out\record.log" -RedirectStandardError "$out\record.err"
	$run.WaitForExit()
} finally {
	Remove-Item $override -Force
}
Get-Content "$out\record.log" | Select-String "FILM|recorded"
