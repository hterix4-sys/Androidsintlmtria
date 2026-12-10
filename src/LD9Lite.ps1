#requires -Version 5.1
# LD9 Lite - administrador de instancias LDPlayer 9
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
} catch {
    Write-Error "No se pudo cargar Windows Forms. Ejecuta este programa en Windows."
    exit 1
}
function Get-SafePropertyValue {
    param(
        [Parameter(Mandatory=$true)]$Object,
        [Parameter(Mandatory=$true)][string]$Name
    )
    $property = $Object.PSObject.Properties | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
    if ($null -ne $property) { return $property.Value }
    return $null
}
function Find-LDConsole {
    $candidates = New-Object System.Collections.Generic.List[string]
    $registryPaths = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($key in $registryPaths) {
        $entries = @(Get-ItemProperty -Path $key -ErrorAction SilentlyContinue)
        foreach ($entry in $entries) {
            $displayName = [string](Get-SafePropertyValue -Object $entry -Name "DisplayName")
            if ($displayName -match "LDPlayer|LD Player") {
                $installLocation = [string](Get-SafePropertyValue -Object $entry -Name "InstallLocation")
                if ($installLocation) {
                    $candidates.Add((Join-Path $installLocation "ldconsole.exe"))
                    $candidates.Add((Join-Path $installLocation "dnconsole.exe"))
                }
                $displayIcon = [string](Get-SafePropertyValue -Object $entry -Name "DisplayIcon")
                if ($displayIcon) {
                    $iconPath = ($displayIcon -replace ',\d+$','').Trim('"')
                    if (Test-Path -LiteralPath $iconPath) {
                        $folder = Split-Path $iconPath
                        $candidates.Add((Join-Path $folder "ldconsole.exe"))
                        $candidates.Add((Join-Path $folder "dnconsole.exe"))
                    }
                }
            }
        }
    }
    $pf86 = [Environment]::GetFolderPath("ProgramFilesX86")
    $common = @(
        "$env:ProgramFiles\LDPlayer\ldconsole.exe",
        "$env:ProgramFiles\LDPlayer9\ldconsole.exe",
        "$pf86\LDPlayer\ldconsole.exe",
        "$pf86\LDPlayer9\ldconsole.exe",
        "$env:ProgramFiles\LDPlayer\dnconsole.exe",
        "$env:ProgramFiles\LDPlayer9\dnconsole.exe",
        "$pf86\LDPlayer\dnconsole.exe",
        "$pf86\LDPlayer9\dnconsole.exe"
    )
    foreach ($p in $common) { $candidates.Add($p) }
    foreach ($p in $candidates) {
        if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) { return $p }
    }
    return $null
}
function Invoke-LDConsole {
    param([Parameter(Mandatory=$true)][string[]]$Arguments)
    if (-not $script:ConsolePath) { throw "No se encontro ldconsole.exe." }
    $output = @(& $script:ConsolePath @Arguments 2>&1)
    $exitCode = $LASTEXITCODE
    return [pscustomobject]@{ ExitCode = $exitCode; Output = ($output -join [Environment]::NewLine) }
}
function Get-LDInstances {
    $result = Invoke-LDConsole -Arguments @("list2")
    if ($result.ExitCode -ne 0) { throw "ldconsole list2 fallo (codigo $($result.ExitCode)). $($result.Output)" }
    $items = @()
    foreach ($line in ($result.Output -split "\r?\n")) {
        if ($line -match '^\s*(\d+),([^,]*),') {
            $parts = $line.Trim() -split ","
            $started = if ($parts.Count -gt 4) { $parts[4] } else { "?" }
            $pidValue = if ($parts.Count -gt 5) { $parts[5] } else { "" }
            $items += [pscustomobject]@{
                Index = [int]$parts[0]
                Name = $parts[1]
                State = if ($started -eq "1") { "Iniciada" } else { "Apagada" }
                PID = $pidValue
            }
        }
    }
    return $items
}
function Update-InstanceList {
    $script:InstanceList.Items.Clear()
    try {
        $instances = @(Get-LDInstances)
        foreach ($instance in $instances) {
            $item = New-Object System.Windows.Forms.ListViewItem([string]$instance.Index)
            [void]$item.SubItems.Add([string]$instance.Name)
            [void]$item.SubItems.Add([string]$instance.State)
            [void]$item.SubItems.Add([string]$instance.PID)
            $item.Tag = $instance
            [void]$script:InstanceList.Items.Add($item)
        }
        $script:StatusLabel.Text = "$($instances.Count) instancia(s) detectada(s)."
    } catch {
        $script:StatusLabel.Text = "Error: $($_.Exception.Message)"
    }
}
function Get-SelectedInstances {
    $selected = @()
    foreach ($item in $script:InstanceList.SelectedItems) { $selected += $item.Tag }
    return $selected
}
function Show-ActionResult {
    param([string]$Title, [string]$Message)
    [System.Windows.Forms.MessageBox]::Show(
        $Message, $Title,
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information
    ) | Out-Null
}
$script:ConsolePath = Find-LDConsole
$form = New-Object System.Windows.Forms.Form
$form.Text = "LD9 Lite - Administrador de instancias"
$form.Size = New-Object System.Drawing.Size(820, 570)
$form.MinimumSize = New-Object System.Drawing.Size(760, 520)
$form.StartPosition = "CenterScreen"
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$form.BackColor = [System.Drawing.Color]::FromArgb(248, 249, 251)
$header = New-Object System.Windows.Forms.Label
$header.Text = "LD9 Lite"
$header.Font = New-Object System.Drawing.Font("Segoe UI", 20, [System.Drawing.FontStyle]::Bold)
$header.Location = New-Object System.Drawing.Point(20, 15)
$header.Size = New-Object System.Drawing.Size(300, 38)
$form.Controls.Add($header)
$sub = New-Object System.Windows.Forms.Label
$sub.Text = "Gestion ligera y configuracion de instancias LDPlayer 9"
$sub.Location = New-Object System.Drawing.Point(23, 55)
$sub.Size = New-Object System.Drawing.Size(700, 22)
$sub.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($sub)
$pathLabel = New-Object System.Windows.Forms.Label
$pathLabel.Location = New-Object System.Drawing.Point(23, 82)
$pathLabel.Size = New-Object System.Drawing.Size(760, 20)
$pathLabel.ForeColor = [System.Drawing.Color]::DimGray
if ($script:ConsolePath) { $pathLabel.Text = "Motor detectado: $script:ConsolePath" } else { $pathLabel.Text = "No se encontro ldconsole.exe. Instala LDPlayer 9 o revisa su ruta." }
$form.Controls.Add($pathLabel)
$script:InstanceList = New-Object System.Windows.Forms.ListView
$script:InstanceList.Location = New-Object System.Drawing.Point(22, 115)
$script:InstanceList.Size = New-Object System.Drawing.Size(760, 245)
$script:InstanceList.Anchor = "Top,Bottom,Left,Right"
$script:InstanceList.View = [System.Windows.Forms.View]::Details
$script:InstanceList.FullRowSelect = $true
$script:InstanceList.MultiSelect = $true
$script:InstanceList.GridLines = $true
[void]$script:InstanceList.Columns.Add("Indice", 65)
[void]$script:InstanceList.Columns.Add("Nombre", 300)
[void]$script:InstanceList.Columns.Add("Estado", 120)
[void]$script:InstanceList.Columns.Add("PID", 100)
$form.Controls.Add($script:InstanceList)
$refresh = New-Object System.Windows.Forms.Button
$refresh.Text = "Actualizar lista"
$refresh.Location = New-Object System.Drawing.Point(22, 372)
$refresh.Size = New-Object System.Drawing.Size(130, 34)
$refresh.Anchor = "Bottom,Left"
$refresh.Add_Click({ Update-InstanceList })
$form.Controls.Add($refresh)
$launch = New-Object System.Windows.Forms.Button
$launch.Text = "Iniciar seleccionadas"
$launch.Location = New-Object System.Drawing.Point(160, 372)
$launch.Size = New-Object System.Drawing.Size(155, 34)
$launch.Anchor = "Bottom,Left"
$launch.Add_Click({
    $selected = @(Get-SelectedInstances)
    if ($selected.Count -eq 0) { Show-ActionResult "LD9 Lite" "Selecciona al menos una instancia."; return }
    foreach ($instance in $selected) {
        try { [void](Invoke-LDConsole -Arguments @("launch","--index",[string]$instance.Index)) }
        catch { $script:StatusLabel.Text = $_.Exception.Message }
    }
    Start-Sleep -Milliseconds 700
    Update-InstanceList
})
$form.Controls.Add($launch)
$quit = New-Object System.Windows.Forms.Button
$quit.Text = "Cerrar seleccionadas"
$quit.Location = New-Object System.Drawing.Point(323, 372)
$quit.Size = New-Object System.Drawing.Size(155, 34)
$quit.Anchor = "Bottom,Left"
$quit.Add_Click({
    $selected = @(Get-SelectedInstances)
    if ($selected.Count -eq 0) { Show-ActionResult "LD9 Lite" "Selecciona al menos una instancia."; return }
    $answer = [System.Windows.Forms.MessageBox]::Show(
        "Se enviara la orden de cierre a $($selected.Count) instancia(s). Continuar?",
        "Confirmar cierre",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )
    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    foreach ($instance in $selected) {
        try { [void](Invoke-LDConsole -Arguments @("quit","--index",[string]$instance.Index)) }
        catch { $script:StatusLabel.Text = $_.Exception.Message }
    }
    Start-Sleep -Milliseconds 700
    Update-InstanceList
})
$form.Controls.Add($quit)
$settingsGroup = New-Object System.Windows.Forms.GroupBox
$settingsGroup.Text = "Perfil de rendimiento para instancias seleccionadas"
$settingsGroup.Location = New-Object System.Drawing.Point(22, 420)
$settingsGroup.Size = New-Object System.Drawing.Size(760, 75)
$settingsGroup.Anchor = "Bottom,Left,Right"
$form.Controls.Add($settingsGroup)
$cpuLabel = New-Object System.Windows.Forms.Label
$cpuLabel.Text = "CPU:"
$cpuLabel.Location = New-Object System.Drawing.Point(15, 32)
$cpuLabel.Size = New-Object System.Drawing.Size(40, 20)
$settingsGroup.Controls.Add($cpuLabel)
$cpuValue = New-Object System.Windows.Forms.Label
$cpuValue.Text = "2 nucleos"
$cpuValue.Location = New-Object System.Drawing.Point(55, 32)
$cpuValue.Size = New-Object System.Drawing.Size(75, 20)
$settingsGroup.Controls.Add($cpuValue)
$ramLabel = New-Object System.Windows.Forms.Label
$ramLabel.Text = "RAM:"
$ramLabel.Location = New-Object System.Drawing.Point(145, 32)
$ramLabel.Size = New-Object System.Drawing.Size(42, 20)
$settingsGroup.Controls.Add($ramLabel)
$ramChoice = New-Object System.Windows.Forms.ComboBox
$ramChoice.Location = New-Object System.Drawing.Point(190, 27)
$ramChoice.Size = New-Object System.Drawing.Size(125, 25)
$ramChoice.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
[void]$ramChoice.Items.Add("2048 MB (2 GB)")
[void]$ramChoice.Items.Add("3072 MB (3 GB) - experimental")
[void]$ramChoice.Items.Add("4096 MB (4 GB)")
$ramChoice.SelectedIndex = 1
$settingsGroup.Controls.Add($ramChoice)
$apply = New-Object System.Windows.Forms.Button
$apply.Text = "Aplicar a seleccionadas"
$apply.Location = New-Object System.Drawing.Point(335, 25)
$apply.Size = New-Object System.Drawing.Size(180, 32)
$apply.Add_Click({
    $selected = @(Get-SelectedInstances)
    if ($selected.Count -eq 0) { Show-ActionResult "LD9 Lite" "Selecciona una o varias instancias."; return }
    $memory = switch ($ramChoice.SelectedIndex) { 0 { "2048" } 1 { "3072" } 2 { "4096" } }
    $warning = "Se aplicara CPU=2 y RAM=$memory MB a $($selected.Count) instancia(s)." + [Environment]::NewLine + [Environment]::NewLine
    if ($memory -eq "3072") {
        $warning += "AVISO: la documentacion publica de ldconsole no incluye 3072 MB entre sus valores admitidos. Esta opcion es experimental; la version instalada podria rechazarla o ignorarla." + [Environment]::NewLine + [Environment]::NewLine
    }
    $warning += "Los cambios pueden requerir cerrar y volver a iniciar cada instancia. Continuar?"
    $answer = [System.Windows.Forms.MessageBox]::Show(
        $warning, "Confirmar configuracion",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )
    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $report = New-Object System.Collections.Generic.List[string]
    foreach ($instance in $selected) {
        try {
            $result = Invoke-LDConsole -Arguments @("modify","--index",[string]$instance.Index,"--cpu","2","--memory",$memory)
            if ($result.ExitCode -eq 0) {
                $report.Add("$($instance.Name): comando enviado (codigo 0). Verifica el valor en la configuracion de LDPlayer.")
            } else {
                $report.Add("$($instance.Name): ERROR codigo $($result.ExitCode). $($result.Output)")
            }
        } catch {
            $report.Add("$($instance.Name): ERROR $($_.Exception.Message)")
        }
    }
    Show-ActionResult "Resultado de configuracion" ($report -join ([Environment]::NewLine + [Environment]::NewLine))
})
$settingsGroup.Controls.Add($apply)
$script:StatusLabel = New-Object System.Windows.Forms.Label
$script:StatusLabel.Location = New-Object System.Drawing.Point(23, 505)
$script:StatusLabel.Size = New-Object System.Drawing.Size(750, 22)
$script:StatusLabel.Anchor = "Bottom,Left,Right"
$script:StatusLabel.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($script:StatusLabel)
$footer = New-Object System.Windows.Forms.Label
$footer.Text = "No elimina servicios, no borra archivos y no modifica componentes internos de Android."
$footer.Location = New-Object System.Drawing.Point(23, 528)
$footer.Size = New-Object System.Drawing.Size(760, 20)
$footer.Anchor = "Bottom,Left,Right"
$footer.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($footer)
if (-not $script:ConsolePath) {
    $script:StatusLabel.Text = "No se detecto LDPlayer. Cierra esta ventana e instala la version oficial."
} else {
    Update-InstanceList
}
[void]$form.ShowDialog()
