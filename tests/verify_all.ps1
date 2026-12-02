param(
	[switch]$RefreshEditorCache
)

$ErrorActionPreference = "Stop"
$root = "e:\Projekt\Games\Runen-Koloss"
$godot = "C:\Users\andre\AppData\Local\Temp\7c9fb6f8-d29f-4df3-9aa7-c994034df71b_Godot_v4.7.2-stable_win64.exe.zip.71b\Godot_v4.7.2-stable_win64.exe"
$errors = @()

# 1. Static Verification
$files = Get-ChildItem $root -Recurse -File | Where-Object {
	$_.FullName -notmatch "\\neues-spiel\\" -and $_.FullName -notmatch "\\\.git\\" -and $_.FullName -notmatch "\\\.godot\\" -and
	$_.Extension -in @(".gd", ".tscn", ".tres", ".godot")
}

foreach ($f in $files) {
	$rel = $f.FullName.Substring($root.Length + 1).Replace("\", "/")
	$text = Get-Content $f.FullName -Raw -Encoding UTF8

	foreach ($m in [regex]::Matches($text, 'res://([A-Za-z0-9_./-]+)')) {
		$target = Join-Path $root ($m.Groups[1].Value.Replace("/", "\"))
		if (-not (Test-Path $target)) { $errors += "BROKEN res:// in $rel : res://$($m.Groups[1].Value)" }
	}
	if ($text -match '\b(TODO|FIXME)\b') { $errors += "TODO/FIXME in $rel" }

	if ($f.Extension -in @(".tscn", ".tres")) {
		$hdr = [regex]::Match($text, 'load_steps=(\d+)')
		$exts = [regex]::Matches($text, '\[ext_resource [^\]]*id="([^"]+)"') | ForEach-Object { $_.Groups[1].Value }
		$subs = [regex]::Matches($text, '\[sub_resource [^\]]*id="([^"]+)"') | ForEach-Object { $_.Groups[1].Value }
		$expected = @($exts).Count + @($subs).Count + 1
		if ($hdr.Success -and [int]$hdr.Groups[1].Value -ne $expected) {
			$errors += "load_steps mismatch in $rel : got $($hdr.Groups[1].Value), expected $expected"
		}
		foreach ($ref in ([regex]::Matches($text, 'ExtResource\("([^"]+)"\)') | ForEach-Object { $_.Groups[1].Value })) {
			if ($exts -notcontains $ref) { $errors += "Missing ExtResource $ref in $rel" }
		}
		foreach ($ref in ([regex]::Matches($text, 'SubResource\("([^"]+)"\)') | ForEach-Object { $_.Groups[1].Value })) {
			if ($subs -notcontains $ref) { $errors += "Missing SubResource $ref in $rel" }
		}
	}

	if ($f.Extension -eq ".gd") {
		$lines = $text -split "`r?`n"
		for ($i = 0; $i -lt $lines.Count; $i++) {
			$s = $lines[$i].Trim()
			$ln = $i + 1
			if ($s -eq "" -or $s.StartsWith("#")) { continue }
			if ($s -match '^(export|onready)\b') { $errors += "Godot 3 keyword in ${rel}:${ln}" }
			if ($s -match '\b(KinematicBody|Spatial)\b') { $errors += "Godot 3 node in ${rel}:${ln}" }
			if ($s -match 'move_and_slide\([^)]+\)') { $errors += "Godot 3 move_and_slide args in ${rel}:${ln}" }
			if ($s -match '\.connect\("') { $errors += "Godot 3 string connect in ${rel}:${ln}" }
			if ($s -match '^(@export\s+|@onready\s+|static\s+)?var\s+[A-Za-z_][A-Za-z0-9_]*\s*(=|:=)') { $errors += "Untyped var in ${rel}:${ln}: $s" }
			if ($s -match ':=') { $errors += "Walrus := in ${rel}:${ln}: $s" }
		}
		foreach ($m in [regex]::Matches($text, '(?ms)^(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\((.*?)\)\s*(->\s*[^:]+)?:')) {
			if ([string]::IsNullOrWhiteSpace($m.Groups[3].Value)) { $errors += "Missing return type in $rel::$($m.Groups[1].Value)" }
			foreach ($p in ($m.Groups[2].Value -split ",")) {
				$pt = $p.Trim()
				if ($pt -ne "" -and $pt -notmatch ':') { $errors += "Untyped param '$pt' in $rel::$($m.Groups[1].Value)" }
			}
		}
	}
}

$pairs = @(
	@("core/Core.tscn", "core/CoreController.gd"),
	@("parts/BasePart.tscn", "parts/BasePart.gd"),
	@("enemies/BaseEnemy.tscn", "enemies/BaseEnemy.gd"),
	@("enemies/Boss.tscn", "enemies/BossController.gd"),
	@("world/DestructibleCamp.tscn", "world/DestructibleCamp.gd"),
	@("ui/HUD.tscn", "ui/HUD.gd"),
	@("ui/MainMenu.tscn", "ui/MainMenu.gd"),
	@("world/MainArena.tscn", "world/MainArena.gd")
)
foreach ($pair in $pairs) {
	$tscnTxt = Get-Content (Join-Path $root $pair[0]) -Raw -Encoding UTF8
	$gdTxt = Get-Content (Join-Path $root $pair[1]) -Raw -Encoding UTF8
	$nodes = New-Object System.Collections.Generic.HashSet[string]
	foreach ($m in [regex]::Matches($tscnTxt, '\[node name="([^"]+)"[^\]]*')) {
		$nname = $m.Groups[1].Value
		$parM = [regex]::Match($m.Value, 'parent="([^"]+)"')
		if ($parM.Success) {
			$par = $parM.Groups[1].Value
			$path = if ($par -eq ".") { $nname } else { "$par/$nname" }
			[void]$nodes.Add($path)
		}
	}
	foreach ($m in [regex]::Matches($gdTxt, '@onready\s+var\s+\w+\s*:[^=]+=\s*\$([A-Za-z0-9_/]+)')) {
		$np = $m.Groups[1].Value
		if (-not $nodes.Contains($np)) { $errors += "@onready `$$np in $($pair[1]) missing in $($pair[0])" }
	}
}

$ebPath = Join-Path $root "autoload\EventBus.gd"
if (Test-Path $ebPath) {
	$ebTxt = Get-Content $ebPath -Raw -Encoding UTF8
	$ebSigs = @{}
	foreach ($sm in [regex]::Matches($ebTxt, 'signal\s+(\w+)\s*\(([^)]*)\)')) {
		$pStr = $sm.Groups[2].Value.Trim()
		$ebSigs[$sm.Groups[1].Value] = if ($pStr -eq '') { 0 } else { ($pStr -split ',').Count }
	}
	foreach ($f in ($files | Where-Object { $_.Extension -eq ".gd" })) {
		$rel = $f.FullName.Substring($root.Length + 1).Replace("\", "/")
		$gdLines = Get-Content $f.FullName -Encoding UTF8
		for ($li = 0; $li -lt $gdLines.Count; $li++) {
			$line = $gdLines[$li]
			foreach ($em in [regex]::Matches($line, 'EventBus\.(\w+)\.(emit|connect|disconnect|is_connected)\s*\(')) {
				$sname = $em.Groups[1].Value
				$op = $em.Groups[2].Value
				if (-not $ebSigs.ContainsKey($sname)) {
					$errors += "Unknown EventBus signal in ${rel}:$($li + 1) -> EventBus.$sname.$op"
				} elseif ($op -eq "emit") {
					$startIdx = $em.Index + $em.Length
					$depth = 1; $commas = 0; $hasContent = $false; $inStr = $false; $quoteCh = [char]0
					for ($ci = $startIdx; $ci -lt $line.Length -and $depth -gt 0; $ci++) {
						$ch = $line[$ci]
						if ($inStr) {
							if ($ch -eq '\' -and ($ci + 1) -lt $line.Length) { $ci++; continue }
							if ($ch -eq $quoteCh) { $inStr = $false }
							continue
						}
						if ($ch -eq '"' -or $ch -eq "'") { $inStr = $true; $quoteCh = $ch; $hasContent = $true; continue }
						if ($ch -eq '(' -or $ch -eq '[' -or $ch -eq '{') { $depth++; $hasContent = $true }
						elseif ($ch -eq ')' -or $ch -eq ']' -or $ch -eq '}') { $depth-- }
						elseif ($ch -eq ',' -and $depth -eq 1) { $commas++ }
						elseif ($ch -notmatch '\s') { $hasContent = $true }
					}
					if ($depth -eq 0) {
						$actual = if ($hasContent) { $commas + 1 } else { 0 }
						if ($actual -ne $ebSigs[$sname]) {
							$errors += "EventBus.$sname.emit arity mismatch in ${rel}:$($li + 1) (expected $($ebSigs[$sname]), got $actual)"
						}
					}
				}
			}
		}
	}
}

if ($errors.Count -gt 0) {
	Write-Output "STATIC_FAIL ($($errors.Count)):"
	$errors | ForEach-Object { Write-Output " - $_" }
	exit 1
}
Write-Output "STATIC_OK: $($files.Count) files, 0 errors"

# 2. Optional Godot Editor class cache refresh
if ($RefreshEditorCache) {
	$logImp = "$env:TEMP\rk_imp.log"
	if (Test-Path $logImp) { Remove-Item $logImp -Force }
	$null = Start-Process -FilePath $godot -ArgumentList "--headless","--editor","--path",$root,"--quit-after","3","--log-file",$logImp -Wait -PassThru -NoNewWindow
	if (Test-Path $logImp) { Remove-Item $logImp -Force }
}

# 3. MainMenu & MainArena headless smoke checks
foreach ($sceneSpec in @(@{name="MainMenu"; arg=""}, @{name="MainArena"; arg="res://world/MainArena.tscn"})) {
	$logS = "$env:TEMP\rk_$($sceneSpec.name).log"
	if (Test-Path $logS) { Remove-Item $logS -Force }
	$args = @("--headless","--path",$root)
	if ($sceneSpec.arg -ne "") { $args += $sceneSpec.arg }
	$args += @("--quit-after","6","--log-file",$logS)
	$p = Start-Process -FilePath $godot -ArgumentList $args -Wait -PassThru -NoNewWindow
	$txt = if (Test-Path $logS) { Get-Content $logS -Raw } else { "" }
	if (Test-Path $logS) { Remove-Item $logS -Force }
	if ($p.ExitCode -ne 0 -or $txt -match "ERROR:|SCRIPT ERROR:|Parse Error") {
		Write-Output "SCENE_FAIL $($sceneSpec.name) EXIT=$($p.ExitCode):"
		Write-Output $txt
		exit 1
	}
	Write-Output "SCENE_OK: $($sceneSpec.name)"
}

# 4. Automated 10-Mission Playtest
$logPlay = "$env:TEMP\rk_playtest.log"
if (Test-Path $logPlay) { Remove-Item $logPlay -Force }
$pPlay = Start-Process -FilePath $godot -ArgumentList "--headless","--path",$root,"--script","res://tests/AutoPlaytest.gd","--log-file",$logPlay -Wait -PassThru -NoNewWindow
$txtPlay = if (Test-Path $logPlay) { Get-Content $logPlay -Raw } else { "" }
if (Test-Path $logPlay) { Remove-Item $logPlay -Force }

$errCount = ([regex]::Matches($txtPlay, "(?m)^(ERROR:|SCRIPT ERROR:|Parse Error)")).Count
$warnCount = ([regex]::Matches($txtPlay, "(?m)^WARNING:")).Count
$metricsLine = ([regex]::Match($txtPlay, "METRICS_JSON:\s*(\{.*\})")).Groups[1].Value

Write-Output "PLAYTEST_EXIT=$($pPlay.ExitCode) LOG_ERRORS=$errCount LOG_WARNINGS=$warnCount"
if ($metricsLine) { Write-Output "METRICS_JSON: $metricsLine" }
if ($pPlay.ExitCode -ne 0 -or $errCount -gt 0) {
	Write-Output $txtPlay
	exit 1
}
