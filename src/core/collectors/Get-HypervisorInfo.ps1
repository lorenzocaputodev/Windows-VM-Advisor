function Get-HypervisorInfo {
    $vmwareInstalled = $false
    $virtualBoxInstalled = $false
    $hyperVEnabled = $false
    $memoryIntegrityEnabled = $false
    $deviceGuardAvailable = $false

    $uninstallRoots = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $apps = foreach ($root in $uninstallRoots) {
        foreach ($item in @(Get-SafeRegistryItemProperties -Path $root)) {
            $item
        }
    }

    foreach ($app in @($apps)) {
        if (-not $app) {
            continue
        }

        $displayNameProperty = $app.PSObject.Properties['DisplayName']
        if (-not $displayNameProperty) {
            continue
        }

        $name = [string]$displayNameProperty.Value
        if (-not $name) {
            continue
        }
        if ($name -match 'VMware Workstation') {
            $vmwareInstalled = $true
        }
        if ($name -match 'VirtualBox') {
            $virtualBoxInstalled = $true
        }
    }

    $programRoots = @(
        $env:ProgramFiles,
        ${env:ProgramFiles(x86)},
        $env:ProgramW6432,
        'C:\Program Files',
        'C:\Program Files (x86)'
    ) | Where-Object { $_ } | Select-Object -Unique
    $vmwarePathCandidates = @($programRoots | ForEach-Object { [System.IO.Path]::Combine($_, 'VMware\VMware Workstation\vmware.exe') })
    $virtualBoxPathCandidates = @($programRoots | ForEach-Object { [System.IO.Path]::Combine($_, 'Oracle\VirtualBox\VirtualBox.exe') })

    if (-not $vmwareInstalled) {
        $vmwareInstalled = [bool](@($vmwarePathCandidates | Where-Object { Test-Path $_ }).Count -gt 0)
    }

    if (-not $virtualBoxInstalled) {
        $virtualBoxInstalled = [bool](@($virtualBoxPathCandidates | Where-Object { Test-Path $_ }).Count -gt 0)
    }


    try {
        $dg = Get-SafeCimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -First
        if ($dg) {
            $deviceGuardAvailable = $true
            $servicesRunning = @($dg.SecurityServicesRunning)
            if ($servicesRunning.Count -eq 0) {
                $servicesRunning = @($dg.SecurityServicesConfigured)
            }
            if ($servicesRunning -contains 2) {
                $memoryIntegrityEnabled = $true
            }
        }
    }
    catch {
        $deviceGuardAvailable = $false
        $memoryIntegrityEnabled = $false
    }

    if (-not $memoryIntegrityEnabled) {
        $memoryIntegrityRegistry = Get-SafeRegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -Name 'Enabled'
        if ($memoryIntegrityRegistry -eq 1) {
            $memoryIntegrityEnabled = $true
            $deviceGuardAvailable = $true
        }
    }

    $hyperVState = Get-SafeWindowsOptionalFeatureState -FeatureName 'Microsoft-Hyper-V-All'
    $hyperVEnabled = ($hyperVState -eq 'Enabled') -or
        ((Get-SafeWindowsOptionalFeatureState -FeatureName 'VirtualMachinePlatform') -eq 'Enabled')
    if (-not $hyperVEnabled -and -not $memoryIntegrityEnabled) {
        $computerSystem = Get-SafeCimInstance -ClassName 'Win32_ComputerSystem' -First
        if ($computerSystem -and -not (Test-VirtualMachineHost -ComputerSystem $computerSystem)) {
            $hypervisorPresent = $computerSystem.PSObject.Properties['HypervisorPresent']
            $hyperVEnabled = [bool]($hypervisorPresent -and $hypervisorPresent.Value -eq $true)
        }
    }
    $hyperVStateVerified = $hyperVEnabled -or ($hyperVState -ne 'Unknown')

    [pscustomobject]@{
        vmware_workstation_installed = $vmwareInstalled
        virtualbox_installed         = $virtualBoxInstalled
        hyperv_enabled               = $hyperVEnabled
        hyperv_state_verified        = $hyperVStateVerified
        memory_integrity_enabled     = $memoryIntegrityEnabled
        device_guard_available       = $deviceGuardAvailable
    }
}
