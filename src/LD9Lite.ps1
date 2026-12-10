# LD9 Lite - diagnóstico inicial de solo lectura
# Compatible con Windows PowerShell 5.1+
[CmdletBinding()]
param([switch]$NoPause)

Set-StrictMode -Version Latest
$ErrorActionPreference = "SilentlyContinue"

function Write-Section {
    param([string]$Title)
    Write-Host ""
    Write-Host ("=" * 58) -ForegroundColor DarkCyan
    Write-Host " $Title" -ForegroundColor Cyan
    Write-Host ("=" * 58) -ForegroundColor DarkCyan
}

function Get-LDPlayerInstallations {
    $roots = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    $found = @()
    foreach ($root in $roots) {
        foreach ($item in (Get-ItemProperty -Path $root)) {
            if ($item.DisplayName -match "LDPlayer|LD Player|雷电") {
                $found += [pscustomobject]@{
                    Name = $item.DisplayName
                    Version = $item.DisplayVersion
                    InstallLocation = $item.InstallLocation
                    Publisher = $item.Publisher
                }
            }
        }
    }
    $paths = @(
        "$env:ProgramFiles\LDPlayer",
        "$env:ProgramFiles\LDPlayer9",
        "${env:ProgramFiles(x86)}\LDPlayer",
        "${env:ProgramFiles(x86)}\LDPlayer9"
    )
    foreach ($path in $paths) {
        if (Test-Path -LiteralPath $path) {
            $found += [pscustomobject]@{
                Name = "LDPlayer (carpeta detectada)"
                Version = "No determinada"
                InstallLocation = $path
                Publisher = "No determinado"
            }
        }
    }
    return $found | Sort-Object InstallLocation, Name -Unique
}

Write-Host ""
Write-Host "LD9 Lite" -ForegroundColor Cyan
Write-Host "Diagnostico inicial - no se realizan cambios." -ForegroundColor Gray

Write-Section "Sistema"
$os = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$computer = Get-CimInstance Win32_ComputerSystem
[pscustomobject]@{
    Windows = $os.Caption
    Version = $os.Version
    Arquitectura = $os.OSArchitecture
    CPU = $cpu.Name
    NucleosFisicos = $cpu.NumberOfCores
    Hilos = $cpu.NumberOfLogicalProcessors
    RAM_Total_GB = [math]::Round($computer.TotalPhysicalMemory / 1GB, 2)
    RAM_Libre_GB = [math]::Round($os.FreePhysicalMemory * 1KB / 1GB, 2)
} | Format-List

Write-Section "LDPlayer detectado"
$installations = @(Get-LDPlayerInstallations)
if ($installations.Count -gt 0) {
    $installations | Format-Table -AutoSize
} else {
    Write-Host "No se encontro una instalacion en las ubicaciones habituales." -ForegroundColor Yellow
    Write-Host "Puede existir una instalacion en una ruta personalizada." -ForegroundColor Gray
}

Write-Section "Procesos relacionados activos"
$processes = @(Get-Process | Where-Object {
    $_.ProcessName -match "dnplayer|ldplayer|ldconsole|ldVBox|Ld9Box"
} | Select-Object ProcessName, Id, CPU, WorkingSet64)
if ($processes.Count -gt 0) {
    $processes | Format-Table -AutoSize
} else {
    Write-Host "No se detectaron procesos de LDPlayer activos." -ForegroundColor Gray
}

Write-Section "Seguridad"
Write-Host "Este modulo solo recopila informacion. No mata procesos,"
Write-Host "no desactiva servicios, no borra archivos y no cambia ajustes."
if (-not $NoPause) {
    Write-Host ""
    [void](Read-Host "Pulsa Enter para salir")
}
