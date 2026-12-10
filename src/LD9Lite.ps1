#requires -Version 5.1
[CmdletBinding()]
param()
Set-StrictMode -Version 2
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$script:BackupDir = Join-Path $env:LOCALAPPDATA "LD9Lite\Backups"
New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null

function Safe-Property($Object,[string]$Name) {
    if ($null -eq $Object) { return $null }
    $p = $Object.PSObject.Properties | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
    if ($p) { return $p.Value }
    return $null
}
function Find-Console {
    $paths = New-Object System.Collections.Generic.List[string]
    # Prefer the valid dnconsole binary; ldconsole may be an empty/broken stub.
    $paths.Add((Join-Path $env:SystemDrive "LDPlayer\LDPlayer9\dnconsole.exe"))
    $paths.Add((Join-Path $env:SystemDrive "LDPlayer\LDPlayer9\ldconsole.exe"))
    $keys = @("HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*","HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*","HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*")
    foreach ($key in $keys) {
        foreach ($entry in @(Get-ItemProperty -Path $key -ErrorAction SilentlyContinue)) {
            $name = [string](Safe-Property $entry "DisplayName")
            if ($name -match "LDPlayer|LD Player") {
                $dir = [string](Safe-Property $entry "InstallLocation")
                if ($dir) { $paths.Add((Join-Path $dir "ldconsole.exe")); $paths.Add((Join-Path $dir "dnconsole.exe")) }
                $ico = [string](Safe-Property $entry "DisplayIcon")
                if ($ico) {
                    $ico = ($ico -replace ',\d+$','').Trim('"')
                    if (Test-Path -LiteralPath $ico) { $dir = Split-Path $ico; $paths.Add((Join-Path $dir "ldconsole.exe")); $paths.Add((Join-Path $dir "dnconsole.exe")) }
                }
            }
        }
    }
    $pf86 = [Environment]::GetFolderPath("ProgramFilesX86")
    @("$env:ProgramFiles\LDPlayer\ldconsole.exe","$env:ProgramFiles\LDPlayer9\ldconsole.exe","$pf86\LDPlayer\ldconsole.exe","$pf86\LDPlayer9\ldconsole.exe","$env:ProgramFiles\LDPlayer\dnconsole.exe","$env:ProgramFiles\LDPlayer9\dnconsole.exe","$pf86\LDPlayer\dnconsole.exe","$pf86\LDPlayer9\dnconsole.exe") | ForEach-Object { $paths.Add($_) }
    foreach ($p in $paths) {
        if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) {
            $file = Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
            if ($file -and $file.Length -gt 0) { return $p }
        }
    }
    return $null
}
function Run-LD([string[]]$Arguments) {
    if (-not $script:Console) { throw "ldconsole.exe not found." }
    $out = @(& $script:Console @Arguments 2>&1)
    [pscustomobject]@{ Code=$LASTEXITCODE; Text=($out -join [Environment]::NewLine) }
}
function Android([int]$Index,[string]$Cmd) {
    if (-not $script:Adb) { throw "adb.exe not found beside ldconsole.exe." }
    # LDPlayer index 0 uses emulator-5554; each following index advances by 2.
    $port = 5554 + (2 * $Index)
    $serial = "emulator-$port"
    $shellCommand = $Cmd -replace '^\s*shell\s+',''
    $out = @(& $script:Adb -s $serial shell $shellCommand 2>&1)
    $code = $LASTEXITCODE
    $message = ($out -join [Environment]::NewLine)
    if ($code -ne 0) { throw ("ADB command failed for instance {0} ({1}):{2}{3}" -f $Index,$serial,[Environment]::NewLine,$message) }
    return $message
}
function Get-Instances {
    $r = Run-LD @("list2")
    if ($r.Code -ne 0) { throw $r.Text }
    $list = @()
    foreach ($line in ($r.Text -split "\r?\n")) {
        if ($line -match '^\s*(\d+),([^,]*),') {
            $p = $line.Trim() -split ","
            $list += [pscustomobject]@{ Index=[int]$p[0]; Name=$p[1]; State=$(if ($p.Count -gt 4 -and $p[4] -eq "1") {"Running"} else {"Stopped"}) }
        }
    }
    return $list
}
function Info([string]$Title,[string]$Message) {
    [void][System.Windows.Forms.MessageBox]::Show($Message,$Title,[System.Windows.Forms.MessageBoxButtons]::OK,[System.Windows.Forms.MessageBoxIcon]::Information)
}
function Refresh-Instances {
    $script:Instances.Items.Clear()
    $script:Target.Items.Clear()
    $script:TargetIndices = @()
    try {
        foreach ($i in @(Get-Instances)) {
            $v = New-Object System.Windows.Forms.ListViewItem([string]$i.Index)
            [void]$v.SubItems.Add($i.Name); [void]$v.SubItems.Add($i.State); $v.Tag=$i
            [void]$script:Instances.Items.Add($v)
            [void]$script:Target.Items.Add(("{0} - {1} [{2}]" -f $i.Index,$i.Name,$i.State))
            $script:TargetIndices += [int]$i.Index
        }
        if ($script:Target.Items.Count) { $script:Target.SelectedIndex=0 }
        $script:Status.Text = "Instances loaded: $($script:Instances.Items.Count)"
    } catch { $script:Status.Text=$_.Exception.Message }
}
function Get-TargetInstanceIndex {
    $position = $script:Target.SelectedIndex
    if ($position -lt 0 -or $position -ge $script:TargetIndices.Count) { return -1 }
    return [int]$script:TargetIndices[$position]
}
function Selected-Instances {
    $a=@(); foreach ($x in $script:Instances.SelectedItems) { $a += $x.Tag }; return $a
}
function Scan-Packages {
    $idx = Get-TargetInstanceIndex
    if ($idx -lt 0) { $script:Status.Text="Select an instance first."; return }
    $script:Packages.Items.Clear()
    try {
        $allText = Android $idx "shell pm list packages"
        $sysText = Android $idx "shell pm list packages -s"
        $usrText = Android $idx "shell pm list packages -3"
        $disText = Android $idx "shell pm list packages -d"

        $all = @([regex]::Matches([string]$allText,'package:([A-Za-z0-9._]+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $sys = @([regex]::Matches([string]$sysText,'package:([A-Za-z0-9._]+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $usr = @([regex]::Matches([string]$usrText,'package:([A-Za-z0-9._]+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $dis = @([regex]::Matches([string]$disText,'package:([A-Za-z0-9._]+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)

        if ($all.Count -eq 0) {
            $details = "ADB connected to instance index $idx but returned no package names."
            $details += "`r`n`r`nFull package-list response:`r`n" + [string]$allText
            if (-not [string]$allText) { $details += "`r`n(empty response)" }
            throw $details
        }

        foreach ($pkg in $all) {
            $type = if ($sys -contains $pkg) { "System" } elseif ($usr -contains $pkg) { "User" } else { "Unknown" }
            $state = if ($dis -contains $pkg) { "Disabled" } else { "Enabled" }
            $safeCategory = Get-SafeCleanupCategory $pkg
            $reviewCategory = Get-ReviewCategory $pkg
            $hint = if ($safeCategory) { "Safe: " + $safeCategory } elseif ($reviewCategory) { $reviewCategory } elseif ($pkg -match '(?i)browser|weather|store') { "Review manually" } else { "" }
            $v = New-Object System.Windows.Forms.ListViewItem($pkg)
            [void]$v.SubItems.Add($type); [void]$v.SubItems.Add($state); [void]$v.SubItems.Add($hint)
            $v.Tag = [pscustomobject]@{Package=$pkg;Type=$type;State=$state}
            [void]$script:Packages.Items.Add($v)
        }
        $script:Status.Text = "$($all.Count) packages loaded from instance $idx. Nothing changed automatically."
    } catch {
        $script:Status.Text = "Package scan failed: $($_.Exception.Message)"
        Info "ADB package scan failed" $_.Exception.Message
    }
}
function Disable-Packages {
    $idx=Get-TargetInstanceIndex
    $selected=@($script:Packages.SelectedItems | ForEach-Object {$_.Tag} | Where-Object {$_.Type -eq "System" -and $_.State -eq "Enabled"})
    if ($idx -lt 0 -or $selected.Count -eq 0) { Info "LD9 Lite" "Select enabled System packages only."; return }
    $names=@($selected | ForEach-Object {$_.Package})
    $msg="This disables selected Android system packages for user 0. It does not delete their APKs. Some packages may be essential. Review the exact names first:" + [Environment]::NewLine + [Environment]::NewLine + ($names -join [Environment]::NewLine) + [Environment]::NewLine + [Environment]::NewLine + "Continue?"
    $ok=[System.Windows.Forms.MessageBox]::Show($msg,"Confirm debloat",[System.Windows.Forms.MessageBoxButtons]::YesNo,[System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($ok -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $file=Join-Path $script:BackupDir ("disabled-{0}.json" -f $idx)
    $saved=@(); if (Test-Path $file) { try {$saved=@(Get-Content $file -Raw | ConvertFrom-Json)} catch {$saved=@()} }
    foreach ($x in $selected) {
        [void](Android $idx ("shell pm disable-user --user 0 " + $x.Package))
        if ($saved -notcontains $x.Package) { $saved += $x.Package }
    }
    $saved | ConvertTo-Json | Set-Content -LiteralPath $file -Encoding UTF8
    Scan-Packages
    Info "Debloat" "Selected packages disabled. Select them and press Enable selected to restore."
}
function Enable-Packages {
    $idx=Get-TargetInstanceIndex
    $selected=@($script:Packages.SelectedItems | ForEach-Object {$_.Tag} | Where-Object {$_.State -eq "Disabled"})
    if ($idx -lt 0 -or $selected.Count -eq 0) { Info "LD9 Lite" "Select disabled packages first."; return }
    foreach ($x in $selected) { [void](Android $idx ("shell pm enable " + $x.Package)) }
    Scan-Packages
    Info "Restore" "Selected packages enabled again."
}
function Disable-Animations {
    $idx=Get-TargetInstanceIndex
    if ($idx -lt 0) { return }
    $keys=@("window_animation_scale","transition_animation_scale","animator_duration_scale")
    $data=@{}
    foreach ($k in $keys) {
        $v=Android $idx ("shell settings get global " + $k)
        $v=($v -split "\r?\n" | Select-Object -Last 1).Trim()
        if (-not $v -or $v -eq "null") {$v="1.0"}
        $data[$k]=$v
    }
    $file=Join-Path $script:BackupDir ("animations-{0}.json" -f $idx)
    $data | ConvertTo-Json | Set-Content -LiteralPath $file -Encoding UTF8
    foreach ($k in $keys) { [void](Android $idx ("shell settings put global " + $k + " 0")) }
    Info "UI profile" "Android UI animations disabled. This does not increase game FPS; original values saved for restore."
}
function Restore-Animations {
    $idx=Get-TargetInstanceIndex
    if ($idx -lt 0) {return}
    $file=Join-Path $script:BackupDir ("animations-{0}.json" -f $idx)
    if (-not (Test-Path $file)) {Info "Restore" "No animation backup for this instance.";return}
    $data=Get-Content $file -Raw | ConvertFrom-Json
    foreach ($k in @("window_animation_scale","transition_animation_scale","animator_duration_scale")) {
        $v=[string](Safe-Property $data $k); if (-not $v) {$v="1.0"}
        [void](Android $idx ("shell settings put global " + $k + " " + $v))
    }
    Info "Restore" "Original animation values restored."
}
function Trim-Cache {
    $idx=Get-TargetInstanceIndex
    if ($idx -lt 0) {return}
    $ok=[System.Windows.Forms.MessageBox]::Show("Android will trim app caches where possible. Apps may load more slowly next time. Continue?","Trim cache",[System.Windows.Forms.MessageBoxButtons]::YesNo,[System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($ok -eq [System.Windows.Forms.DialogResult]::Yes) { [void](Android $idx "shell pm trim-caches 512M"); Info "Cache" "Cache trim command sent." }
}

function Get-SafeCleanupCategory([string]$Package) {
    $rules = @{
        "com.android.gallery3d" = "Gallery"
        "com.google.android.apps.photos" = "Google Photos"
        "com.android.music" = "Music"
        "com.google.android.music" = "Google Music"
        "com.google.android.videos" = "Google Videos"
        "com.android.videoeditor" = "Video Editor"
        "com.android.wallpaper.livepicker" = "Live Wallpapers"
        "com.android.dreams.basic" = "Screensaver"
        "com.android.dreams.phototable" = "Photo screensaver"
        "com.android.soundrecorder" = "Sound Recorder"
        "com.android.printspooler" = "Print Spooler"
        "com.android.traceur" = "System Tracing"
        "com.android.ld.appstore" = "LDPlayer App Store"
        "com.google.android.feedback" = "Google Feedback"
        "com.android.providers.calendar" = "Calendar provider"
        "com.android.providers.contacts" = "Contacts provider"
        "com.android.contacts" = "Contacts app"
        "com.android.providers.userdictionary" = "User dictionary"
        "com.android.bookmarkprovider" = "Bookmarks provider"
        "com.android.storagemanager" = "Storage manager UI"
        "com.android.settings.intelligence" = "Settings suggestions"
        "com.google.android.syncadapters.contacts" = "Google contacts sync"
        "com.google.android.syncadapters.calendar" = "Google calendar sync"
        "com.google.android.backuptransport" = "Google backup transport"
        "com.android.wallpaperbackup" = "Wallpaper backup"
        "com.google.android.play.games" = "Google Play Games"
        "com.google.android.tts" = "Google text-to-speech"
        "com.google.android.partnersetup" = "Google partner setup"
        "com.google.android.onetimeinitializer" = "Google initial setup"
        "com.google.ar.core" = "Google AR services"
    }
    if ($rules.ContainsKey($Package)) { return $rules[$Package] }
    return $null
}
function Get-ReviewCategory([string]$Package) {
    if ($Package -match '(?i)(telemetry|analytics|adservice|adsdk|advertis|tracking|feedback|reporting|recommend|gamecenter|facebook)') {
        return "Review: ads/analytics"
    }
    return ""
}
function Optimize-Instance([int]$Index) {
    $allText = Android $Index "shell pm list packages"
    $all = @([regex]::Matches([string]$allText,'package:([A-Za-z0-9._]+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    if ($all.Count -eq 0) { throw "No packages found on instance $Index." }
    $file = Join-Path $script:BackupDir ("optimized-{0}.json" -f $Index)
    $saved = @()
    if (Test-Path -LiteralPath $file) {
        try { $saved = @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json) } catch { $saved = @() }
    }
    $disabledText = Android $Index "shell pm list packages -d"
    $disabled = @([regex]::Matches([string]$disabledText,'package:([A-Za-z0-9._]+)') | ForEach-Object { $_.Groups[1].Value })
    $changed = @()
    foreach ($pkg in $all) {
        $category = Get-SafeCleanupCategory $pkg
        if ($category -and $saved -notcontains $pkg -and $disabled -notcontains $pkg) {
            [void](Android $Index ("shell am force-stop " + $pkg))
            [void](Android $Index ("shell pm disable-user --user 0 " + $pkg))
            $saved += $pkg
            $saved | ConvertTo-Json | Set-Content -LiteralPath $file -Encoding UTF8
            $changed += $pkg
        }
    }
    if (-not (Test-Path -LiteralPath $file)) { @() | ConvertTo-Json | Set-Content -LiteralPath $file -Encoding UTF8 }
    $animationFile = Join-Path $script:BackupDir ("animations-{0}.json" -f $Index)
    if (-not (Test-Path -LiteralPath $animationFile)) {
        $data = @{}
        foreach ($key in @("window_animation_scale","transition_animation_scale","animator_duration_scale")) {
            $value = Android $Index ("shell settings get global " + $key)
            $value = ($value -split "\r?\n" | Select-Object -Last 1).Trim()
            if (-not $value -or $value -eq "null") { $value = "1.0" }
            $data[$key] = $value
        }
        $data | ConvertTo-Json | Set-Content -LiteralPath $animationFile -Encoding UTF8
    }
    foreach ($key in @("window_animation_scale","transition_animation_scale","animator_duration_scale")) {
        [void](Android $Index ("shell settings put global " + $key + " 0"))
    }
    return [pscustomobject]@{Index=$Index;Changed=$changed;Count=$changed.Count}
}
function Optimize-SelectedInstance {
    $idx = Get-TargetInstanceIndex
    if ($idx -lt 0) { Info "LD9 Lite" "Select an instance first."; return }
    try {
        $result = Optimize-Instance $idx
        $message = "Optimization applied to instance $idx." + [Environment]::NewLine +
            "Optional apps disabled: $($result.Count)." + [Environment]::NewLine +
            "Animations disabled; original values backed up." + [Environment]::NewLine + [Environment]::NewLine
        if ($result.Count -gt 0) { $message += ($result.Changed -join [Environment]::NewLine) }
        else { $message += "No apps from the conservative optional-app list were found." }
        $message += [Environment]::NewLine + [Environment]::NewLine +
            "Ads/analytics packages are only flagged for review; unknown packages were left untouched."
        Info "Optimization complete" $message
        Scan-Packages
    } catch {
        Info "Optimization failed" $_.Exception.Message
    }
}
function Optimize-AllRunning {
    $running = @(Get-Instances | Where-Object {$_.State -eq "Running"})
    if ($running.Count -eq 0) { Info "LD9 Lite" "No running instances found."; return }
    $ok = [System.Windows.Forms.MessageBox]::Show(
        ("Apply safe cleanup and animation settings to {0} running instance(s)? Only recognized optional media apps are disabled. Changes can be restored." -f $running.Count),
        "Optimize running instances",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($ok -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $results = @()
    foreach ($instance in $running) {
        try {
            $r = Optimize-Instance ([int]$instance.Index)
            $results += ("Instance {0}: {1} optional apps disabled." -f $r.Index,$r.Count)
        } catch {
            $results += ("Instance {0}: FAILED - {1}" -f $instance.Index,$_.Exception.Message)
        }
    }
    Info "Multi-instance optimization" ($results -join [Environment]::NewLine)
    Refresh-Instances
}
function Restore-OptimizedApps {
    $idx = Get-TargetInstanceIndex
    if ($idx -lt 0) { Info "LD9 Lite" "Select an instance first."; return }
    $file = Join-Path $script:BackupDir ("optimized-{0}.json" -f $idx)
    $restored = 0
    if (Test-Path -LiteralPath $file) {
        $saved = @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json)
        foreach ($pkg in $saved) {
            [void](Android $idx ("shell pm enable " + [string]$pkg))
            $restored++
        }
        Remove-Item -LiteralPath $file -Force
    }
    $animationFile = Join-Path $script:BackupDir ("animations-{0}.json" -f $idx)
    if (Test-Path -LiteralPath $animationFile) {
        $data = Get-Content -LiteralPath $animationFile -Raw | ConvertFrom-Json
        foreach ($key in @("window_animation_scale","transition_animation_scale","animator_duration_scale")) {
            $value = [string](Safe-Property $data $key)
            if (-not $value) { $value = "1.0" }
            [void](Android $idx ("shell settings put global " + $key + " " + $value))
        }
        Remove-Item -LiteralPath $animationFile -Force
    }
    Scan-Packages
    Info "Restore complete" ("Restored {0} optional app(s) and original animation values where a backup existed." -f $restored)
}
function Apply-MultiInstanceProfile {
    $instances = @(Get-Instances)
    if ($instances.Count -eq 0) { Info "LD9 Lite" "No instances found."; return }
    $ok = [System.Windows.Forms.MessageBox]::Show(
        ("Set all {0} instance(s) to 2 CPU cores and 2048 MB RAM? Running instances will be closed and reopened so the new allocation takes effect." -f $instances.Count),
        "Apply multi-instance profile",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($ok -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $results = @()
    foreach ($instance in $instances) {
        $idx = [int]$instance.Index
        $wasRunning = ($instance.State -eq "Running")
        try {
            if ($wasRunning) {
                $q = Run-LD @("quit","--index",[string]$idx)
                if ($q.Code -ne 0) { throw ("Could not close instance: " + $q.Text) }
                Start-Sleep -Seconds 2
            }
            $r = Run-LD @("modify","--index",[string]$idx,"--cpu","2","--memory","2048")
            if ($r.Code -ne 0) { throw ("Modify failed (exit {0}): {1}" -f $r.Code,$r.Text) }
            if ($wasRunning) {
                $launch = Run-LD @("launch","--index",[string]$idx)
                if ($launch.Code -ne 0) { throw ("Configuration sent, but relaunch failed: " + $launch.Text) }
                $results += ("Instance {0}: set to 2 CPU / 2048 MB; relaunched." -f $idx)
            } else {
                $results += ("Instance {0}: set to 2 CPU / 2048 MB; remains closed." -f $idx)
            }
        } catch {
            $results += ("Instance {0}: FAILED - {1}" -f $idx,$_.Exception.Message)
        }
    }
    Info "Profile result" (($results -join [Environment]::NewLine) + [Environment]::NewLine + [Environment]::NewLine + "Check Advanced settings in each instance. Running instances were restarted; closed instances will use the new allocation when next opened.")
    Refresh-Instances
}

$script:Console=Find-Console
$script:Adb=$null
if ($script:Console) {
    $candidate=Join-Path (Split-Path -Parent $script:Console) "adb.exe"
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { $script:Adb=$candidate }
}
$form=New-Object System.Windows.Forms.Form
$form.Text="LD9 Lite - Optimizer"
$form.Size=New-Object System.Drawing.Size(930,690)
$form.MinimumSize=New-Object System.Drawing.Size(850,600)
$form.StartPosition="CenterScreen"
$form.Font=New-Object System.Drawing.Font("Segoe UI",9)
$head=New-Object System.Windows.Forms.Label
$head.Text="LD9 Lite"; $head.Font=New-Object System.Drawing.Font("Segoe UI",20,[System.Drawing.FontStyle]::Bold)
$head.Location=New-Object System.Drawing.Point(18,12); $head.Size=New-Object System.Drawing.Size(250,38); $form.Controls.Add($head)
$path=New-Object System.Windows.Forms.Label
$path.Location=New-Object System.Drawing.Point(22,52); $path.Size=New-Object System.Drawing.Size(870,22)
$path.Text=if ($script:Console -and $script:Adb) {"Engine: $script:Console | ADB: $script:Adb"} elseif ($script:Console) {"Engine: $script:Console | adb.exe not found beside engine"} else {"ldconsole.exe not found - install official LDPlayer 9"}
$form.Controls.Add($path)
$tabs=New-Object System.Windows.Forms.TabControl
$tabs.Location=New-Object System.Drawing.Point(18,82); $tabs.Size=New-Object System.Drawing.Size(880,520); $tabs.Anchor="Top,Bottom,Left,Right"; $form.Controls.Add($tabs)
$t1=New-Object System.Windows.Forms.TabPage; $t1.Text="Instances"; [void]$tabs.TabPages.Add($t1)
$t2=New-Object System.Windows.Forms.TabPage; $t2.Text="Android debloat"; [void]$tabs.TabPages.Add($t2)
$t3=New-Object System.Windows.Forms.TabPage; $t3.Text="Optimization"; [void]$tabs.TabPages.Add($t3)

$script:Instances=New-Object System.Windows.Forms.ListView
$script:Instances.Location=New-Object System.Drawing.Point(12,12); $script:Instances.Size=New-Object System.Drawing.Size(840,350); $script:Instances.Anchor="Top,Bottom,Left,Right"
$script:Instances.View=[System.Windows.Forms.View]::Details; $script:Instances.FullRowSelect=$true; $script:Instances.MultiSelect=$true; $script:Instances.GridLines=$true
[void]$script:Instances.Columns.Add("Index",70); [void]$script:Instances.Columns.Add("Name",360); [void]$script:Instances.Columns.Add("State",130)
$t1.Controls.Add($script:Instances)
$refresh=New-Object System.Windows.Forms.Button; $refresh.Text="Refresh"; $refresh.Location=New-Object System.Drawing.Point(12,374); $refresh.Size=New-Object System.Drawing.Size(100,30); $refresh.Anchor="Bottom,Left"; $refresh.Add_Click({Refresh-Instances}); $t1.Controls.Add($refresh)
$start=New-Object System.Windows.Forms.Button; $start.Text="Start selected"; $start.Location=New-Object System.Drawing.Point(120,374); $start.Size=New-Object System.Drawing.Size(120,30); $start.Anchor="Bottom,Left"
$start.Add_Click({foreach($i in @(Selected-Instances)){[void](Run-LD @("launch","--index",[string]$i.Index))}; Start-Sleep -Milliseconds 700; Refresh-Instances}); $t1.Controls.Add($start)
$stop=New-Object System.Windows.Forms.Button; $stop.Text="Close selected"; $stop.Location=New-Object System.Drawing.Point(248,374); $stop.Size=New-Object System.Drawing.Size(120,30); $stop.Anchor="Bottom,Left"
$stop.Add_Click({$a=@(Selected-Instances); if($a.Count -eq 0){return}; $ok=[System.Windows.Forms.MessageBox]::Show("Close selected instances?","Confirm",[System.Windows.Forms.MessageBoxButtons]::YesNo); if($ok -eq [System.Windows.Forms.DialogResult]::Yes){foreach($i in $a){[void](Run-LD @("quit","--index",[string]$i.Index))}; Refresh-Instances}}); $t1.Controls.Add($stop)
$hint=New-Object System.Windows.Forms.Label; $hint.Text="Lower each instance FPS and enable Memory Optimization in LDMultiplayer for real multi-instance resource savings."; $hint.Location=New-Object System.Drawing.Point(12,425); $hint.Size=New-Object System.Drawing.Size(830,45); $hint.Anchor="Bottom,Left,Right"; $hint.ForeColor=[System.Drawing.Color]::DimGray; $t1.Controls.Add($hint)

$lbl=New-Object System.Windows.Forms.Label; $lbl.Text="Target instance:"; $lbl.Location=New-Object System.Drawing.Point(12,14); $lbl.Size=New-Object System.Drawing.Size(100,22); $t2.Controls.Add($lbl)
$script:Target=New-Object System.Windows.Forms.ComboBox; $script:Target.Location=New-Object System.Drawing.Point(115,10); $script:Target.Size=New-Object System.Drawing.Size(320,26); $script:Target.DropDownStyle=[System.Windows.Forms.ComboBoxStyle]::DropDownList; $t2.Controls.Add($script:Target)
$scan=New-Object System.Windows.Forms.Button; $scan.Text="Scan packages"; $scan.Location=New-Object System.Drawing.Point(445,9); $scan.Size=New-Object System.Drawing.Size(110,28); $scan.Add_Click({Scan-Packages}); $t2.Controls.Add($scan)
$script:Packages=New-Object System.Windows.Forms.ListView; $script:Packages.Location=New-Object System.Drawing.Point(12,48); $script:Packages.Size=New-Object System.Drawing.Size(840,320); $script:Packages.Anchor="Top,Bottom,Left,Right"; $script:Packages.View=[System.Windows.Forms.View]::Details; $script:Packages.FullRowSelect=$true; $script:Packages.MultiSelect=$true; $script:Packages.GridLines=$true
[void]$script:Packages.Columns.Add("Package",390); [void]$script:Packages.Columns.Add("Type",80); [void]$script:Packages.Columns.Add("Status",90); [void]$script:Packages.Columns.Add("Hint",120); $t2.Controls.Add($script:Packages)
$b1=New-Object System.Windows.Forms.Button; $b1.Text="Disable selected system apps"; $b1.Location=New-Object System.Drawing.Point(12,380); $b1.Size=New-Object System.Drawing.Size(205,30); $b1.Anchor="Bottom,Left"; $b1.Add_Click({Disable-Packages}); $t2.Controls.Add($b1)
$b2=New-Object System.Windows.Forms.Button; $b2.Text="Enable selected"; $b2.Location=New-Object System.Drawing.Point(225,380); $b2.Size=New-Object System.Drawing.Size(125,30); $b2.Anchor="Bottom,Left"; $b2.Add_Click({Enable-Packages}); $t2.Controls.Add($b2)
$b3=New-Object System.Windows.Forms.Button; $b3.Text="Disable UI animations"; $b3.Location=New-Object System.Drawing.Point(358,380); $b3.Size=New-Object System.Drawing.Size(155,30); $b3.Anchor="Bottom,Left"; $b3.Add_Click({Disable-Animations}); $t2.Controls.Add($b3)
$b4=New-Object System.Windows.Forms.Button; $b4.Text="Restore animations"; $b4.Location=New-Object System.Drawing.Point(521,380); $b4.Size=New-Object System.Drawing.Size(140,30); $b4.Anchor="Bottom,Left"; $b4.Add_Click({Restore-Animations}); $t2.Controls.Add($b4)
$b5=New-Object System.Windows.Forms.Button; $b5.Text="Trim app cache"; $b5.Location=New-Object System.Drawing.Point(669,380); $b5.Size=New-Object System.Drawing.Size(130,30); $b5.Anchor="Bottom,Left"; $b5.Add_Click({Trim-Cache}); $t2.Controls.Add($b5)
$warning=New-Object System.Windows.Forms.Label; $warning.Text="Manual only: nothing is removed automatically. Disable only packages you recognize. System packages can be restored with Enable selected. Instance must be running to scan."; $warning.Location=New-Object System.Drawing.Point(12,425); $warning.Size=New-Object System.Drawing.Size(830,45); $warning.Anchor="Bottom,Left,Right"; $warning.ForeColor=[System.Drawing.Color]::DimGray; $t2.Controls.Add($warning)

$optTitle=New-Object System.Windows.Forms.Label
$optTitle.Text="Safe performance and cleanup profile"; $optTitle.Font=New-Object System.Drawing.Font("Segoe UI",14,[System.Drawing.FontStyle]::Bold)
$optTitle.Location=New-Object System.Drawing.Point(18,18); $optTitle.Size=New-Object System.Drawing.Size(600,30); $t3.Controls.Add($optTitle)
$optDesc=New-Object System.Windows.Forms.Label
$optDesc.Text="Aggressive gaming cleanup: disables optional system apps and background extras such as contacts/calendar, sync, backup, voice, Play Games, AR, gallery, recorder, wallpapers and LDPlayer store. Core Android, network, Google Play Services, WebView and Dofus remain protected. Changes are reversible."
$optDesc.Location=New-Object System.Drawing.Point(18,58); $optDesc.Size=New-Object System.Drawing.Size(820,55); $t3.Controls.Add($optDesc)
$optOne=New-Object System.Windows.Forms.Button; $optOne.Text="Optimize selected instance"; $optOne.Location=New-Object System.Drawing.Point(18,130); $optOne.Size=New-Object System.Drawing.Size(210,38); $optOne.Add_Click({Optimize-SelectedInstance}); $t3.Controls.Add($optOne)
$optAll=New-Object System.Windows.Forms.Button; $optAll.Text="Optimize all running instances"; $optAll.Location=New-Object System.Drawing.Point(240,130); $optAll.Size=New-Object System.Drawing.Size(230,38); $optAll.Add_Click({Optimize-AllRunning}); $t3.Controls.Add($optAll)
$optRestore=New-Object System.Windows.Forms.Button; $optRestore.Text="Restore selected instance"; $optRestore.Location=New-Object System.Drawing.Point(18,182); $optRestore.Size=New-Object System.Drawing.Size(210,38); $optRestore.Add_Click({Restore-OptimizedApps}); $t3.Controls.Add($optRestore)
$optProfile=New-Object System.Windows.Forms.Button; $optProfile.Text="Set all: 2 CPU / 2048 MB"; $optProfile.Location=New-Object System.Drawing.Point(240,182); $optProfile.Size=New-Object System.Drawing.Size(230,38); $optProfile.Add_Click({Apply-MultiInstanceProfile}); $t3.Controls.Add($optProfile)
$optNote=New-Object System.Windows.Forms.Label
$optNote.Text="The cleanup disables exact package names only; it does not delete APKs. Some secondary Android features may stop working (contacts, calendar, sync, backup, TTS, Play Games, AR and file picker). Restore selected instance re-enables packages changed by the profile and restores saved animation values. Core framework, System UI, Google Play Services/Store, WebView, networking, input, storage providers and Dofus are deliberately protected. This does not remove in-game ads or Windows-side telemetry. CPU/RAM changes require restart; 5 instances × 2 GB can reserve up to 10 GB."
$optNote.Location=New-Object System.Drawing.Point(18,245); $optNote.Size=New-Object System.Drawing.Size(820,110); $optNote.ForeColor=[System.Drawing.Color]::DimGray; $t3.Controls.Add($optNote)

$script:Status=New-Object System.Windows.Forms.Label; $script:Status.Location=New-Object System.Drawing.Point(22,612); $script:Status.Size=New-Object System.Drawing.Size(870,24); $script:Status.Anchor="Bottom,Left,Right"; $script:Status.ForeColor=[System.Drawing.Color]::DimGray; $form.Controls.Add($script:Status)
if($script:Console){Refresh-Instances}else{$script:Status.Text="Could not locate LDPlayer installation."}
[void]$form.ShowDialog()
