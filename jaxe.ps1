# jaxe launcher (NVIDIA): pick the game folder, a few plain settings, PLAY. Settings kept in jaxe.ini beside this file.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$Root = $PSScriptRoot
$Ini = Join-Path $Root 'jaxe.ini'

# The game's executable comes from the folder's own MicrosoftGame.Config, so any title folder works.
function Get-GameExe($dir) {
    $cfg = if ($dir) { Join-Path $dir 'MicrosoftGame.Config' } else { $null }
    if (-not $cfg -or -not (Test-Path -LiteralPath $cfg)) { return $null }
    $exe = [regex]::Match((Get-Content -LiteralPath $cfg -Raw), '<Executable\s+Name="([^"]+)"').Groups[1].Value
    if ($exe -and (Test-Path -LiteralPath (Join-Path $dir $exe))) { Join-Path $dir $exe } else { $null }
}

$s = [ordered]@{ GameDir = ''; WorldDetail = 'Performance'; Upscaler = 'DLSS Quality'; FrameGen = 'Off'; Window = 'Borderless'; Precompile = 'On' }
if (Test-Path $Ini) { Get-Content $Ini | Where-Object { $_ -match '^(\w+)=(.*)$' } | ForEach-Object { $s[$Matches[1]] = $Matches[2] } }
if (-not $s.GameDir) { foreach ($d in @((Split-Path $Root), $Root)) { if (Get-GameExe $d) { $s.GameDir = $d; break } } }

$Green = [Drawing.Color]::FromArgb(118, 185, 0); $Dark = [Drawing.Color]::FromArgb(20, 22, 20)
$Panel = [Drawing.Color]::FromArgb(36, 40, 36); $Muted = [Drawing.Color]::FromArgb(150, 156, 150)
$f = New-Object Windows.Forms.Form -Property @{ Text = 'jaxe'; Size = '520,470'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; BackColor = $Dark; ForeColor = 'White'; Font = New-Object Drawing.Font('Segoe UI', 10) }
$f.Controls.Add((New-Object Windows.Forms.Label -Property @{ Text = 'jaxe'; Font = New-Object Drawing.Font('Segoe UI Semibold', 22); ForeColor = $Green; Location = '20,12'; AutoSize = $true }))
$f.Controls.Add((New-Object Windows.Forms.Label -Property @{ Text = 'Xbox Series compatibility layer - NVIDIA build'; ForeColor = $Muted; Location = '22,58'; AutoSize = $true }))
$tips = New-Object Windows.Forms.ToolTip -Property @{ AutoPopDelay = 30000; InitialDelay = 300 }
$boxes = @{}; $y = 92
function Add-Row($label, $key, $items, $tip) {
    $l = New-Object Windows.Forms.Label -Property @{ Text = "$label (?)"; Location = "22,$($script:y + 3)"; Size = '150,24' }
    $c = New-Object Windows.Forms.ComboBox -Property @{ DropDownStyle = 'DropDownList'; Location = "180,$script:y"; Size = '300,26'; BackColor = $Panel; ForeColor = 'White'; FlatStyle = 'Flat' }
    $c.Items.AddRange($items); $c.SelectedItem = $s[$key]; if ($c.SelectedIndex -lt 0) { $c.SelectedIndex = 0 }
    $tips.SetToolTip($l, $tip); $tips.SetToolTip($c, $tip)
    $f.Controls.AddRange(@($l, $c)); $script:boxes[$key] = $c; $script:y += 36
}
Add-Row 'World detail' 'WorldDetail' @('Performance', 'Balanced', 'High') "How far away buildings, trees and ground keep full detail.`nPerformance: detail drops sooner, more fps (recommended).`nHigh: full detail everywhere, slowest."
Add-Row 'Upscaler' 'Upscaler' @('DLSS Quality', 'DLSS Balanced', 'DLSS Performance', 'Off') "DLSS renders fewer pixels and sharpens the picture up to 1080p.`nQuality looks best, Performance is fastest. Off: the picture is stretched (fast, softer)."
Add-Row 'Frame generation' 'FrameGen' @('Off', 'On') "On: DLSS frame generation shows twice the frames (RTX 40 / 50).`nIt does not make the game itself faster."
Add-Row 'Window' 'Window' @('Borderless', 'Windowed') 'Borderless covers the whole screen; Alt+Enter switches while playing.'
Add-Row 'Compile shaders first' 'Precompile' @('On', 'Off') "Compiles shaders earlier sessions met before the game starts, so play does not stutter.`nThe first time can take a while."

$f.Controls.Add((New-Object Windows.Forms.Label -Property @{ Text = 'Game folder'; Location = "22,$($y + 3)"; Size = '150,24' }))
$gt = New-Object Windows.Forms.TextBox -Property @{ Text = $s.GameDir; Location = "180,$y"; Size = '230,26'; BackColor = $Panel; ForeColor = 'White'; BorderStyle = 'FixedSingle' }
$gb = New-Object Windows.Forms.Button -Property @{ Text = 'Browse'; Location = "415,$($y - 1)"; Size = '65,28'; FlatStyle = 'Flat'; BackColor = $Panel }
$gb.Add_Click({ $d = New-Object Windows.Forms.FolderBrowserDialog; if ($d.ShowDialog() -eq 'OK') { $gt.Text = $d.SelectedPath } })
$f.Controls.AddRange(@($gt, $gb)); $y += 50

$play = New-Object Windows.Forms.Button -Property @{ Text = 'PLAY'; Location = "22,$y"; Size = '458,48'; FlatStyle = 'Flat'; BackColor = $Green; ForeColor = 'Black'; Font = New-Object Drawing.Font('Segoe UI Semibold', 14) }
$play.FlatAppearance.BorderSize = 0
$play.Add_Click({
    foreach ($k in $boxes.Keys) { $s[$k] = [string]$boxes[$k].SelectedItem }
    $s.GameDir = $gt.Text.Trim()
    $exe = Get-GameExe $s.GameDir
    if (-not $exe) { [void][Windows.Forms.MessageBox]::Show('Pick the game folder (the one with MicrosoftGame.Config and the game''s .exe).', 'jaxe'); return }
    $s.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" } | Set-Content $Ini -Encoding UTF8
    $lod = switch ($s.WorldDetail) { 'High' { '1.0' } 'Balanced' { '0.75' } default { '0.5' } }
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$Root\scripts\play-nvidia.ps1`"", '-Exe', "`"$exe`"")
    $env:JAXE_LOD_SCALE = $lod
    if ($s.Upscaler -eq 'Off') { $a += '-NoDlss' } else { $a += '-Dlss', ($s.Upscaler -replace '^DLSS ', '').ToLower() }
    if ($s.FrameGen -eq 'On') { $a += '-FrameGen', '2' } else { $a += '-NoFrameGen' }
    if ($s.Window -eq 'Borderless') { $a += '-Fullscreen' }
    if ($s.Precompile -eq 'Off') { $a += '-NoPrecompile' } else { $a += '-PrecompileUsed' }
    Start-Process powershell -ArgumentList $a -WorkingDirectory $Root
    $f.Close()
})
$f.Controls.Add($play)
[void]$f.ShowDialog()
