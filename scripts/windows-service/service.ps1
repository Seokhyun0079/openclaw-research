param (
    [ValidateSet("Install", "Uninstall")]
    [string]$Action = "Install"
)

$ErrorActionPreference = "Stop"

# Service settings
$serviceName = "CameraCaptureService"
$installDir = "$env:ProgramFiles\$serviceName"
$sourceDir = Join-Path $PSScriptRoot "app"
$exeName = "$serviceName.exe"
$exePath = Join-Path $installDir $exeName
$binaryPath = "`"$exePath`""

try {
    # Request administrator privileges
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)

    if (-not $principal.IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )) {
        $process = Start-Process powershell.exe `
            -Verb RunAs `
            -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Action $Action" `
            -Wait -PassThru

        exit $process.ExitCode
    }

    $service = Get-Service -Name $serviceName `
        -ErrorAction SilentlyContinue

    if ($Action -eq "Install") {

        # Check deployment files
        if (-not (Test-Path (Join-Path $sourceDir $exeName))) {
            throw "Application executable not found."
        }

        # Stop existing service for update
        if ($service) {
            $registered = Get-CimInstance Win32_Service `
                -Filter "Name='$serviceName'"

            if ($registered.PathName -ne $binaryPath) {
                throw "Service path mismatch. Uninstall the old service first."
            }

            Stop-Service -Name $serviceName
            $service.WaitForStatus("Stopped", [TimeSpan]::FromSeconds(30))
        }

        # Copy application files
        New-Item -ItemType Directory `
            -Path $installDir -Force | Out-Null

        Copy-Item -Path "$sourceDir\*" `
            -Destination $installDir -Recurse -Force

        # Register or update service
        if (-not $service) {
            New-Service `
                -Name $serviceName `
                -BinaryPathName $binaryPath `
                -DisplayName $serviceName `
                -StartupType Automatic | Out-Null
        } else {
            Set-Service -Name $serviceName `
                -StartupType Automatic
        }

        # Start service
        Start-Service -Name $serviceName

        (Get-Service $serviceName).WaitForStatus(
            "Running", [TimeSpan]::FromSeconds(30)
        )

        Write-Host "Installation completed." -ForegroundColor Green

    } elseif ($Action -eq "Uninstall") {

        # Stop and unregister service
        if ($service) {
            Stop-Service -Name $serviceName
            $service.WaitForStatus("Stopped", [TimeSpan]::FromSeconds(30))

            sc.exe delete $serviceName

            if ($LASTEXITCODE -ne 0) {
                throw "Failed to delete service."
            }
        }

        # Remove application files
        if (Test-Path $installDir) {
            Remove-Item $installDir -Recurse -Force
        }

        Write-Host "Uninstallation completed." -ForegroundColor Green
    }

    exit 0

} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Read-Host "Press Enter to close"
    exit 1
}
