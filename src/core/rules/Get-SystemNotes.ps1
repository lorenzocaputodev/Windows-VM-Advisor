function Get-SystemNotes {
    param(
        [Parameter(Mandatory = $true)]
        [pscustomobject]$HostProfile,

        [Parameter(Mandatory = $true)]
        [pscustomobject]$HypervisorProfile,

        [bool]$IsAdmin,

        [bool]$InsideVirtualMachine
    )

    $unreadable = @(
        if ([int]$HostProfile.cpu.threads -le 0) { 'processor' }
        if ([double]$HostProfile.memory.total_gb -le 0) { 'memory' }
        if ([double]$HostProfile.storage.system_drive_total_gb -le 0) { 'drives' }
    )
    if ($unreadable.Count -gt 0) {
        'Windows did not return any data for: {0}. The result below is not reliable. Check that the Windows Management Instrumentation (WMI) service is running, then run the tool again.' -f ($unreadable -join ', ')
    }

    if ($InsideVirtualMachine) {
        'The tool is running inside a virtual machine. Run it on the physical PC, or enable nested virtualization in the outer hypervisor.'
    }

    if (-not $IsAdmin) {
        'This run was not elevated, so some Windows feature checks may be incomplete.'
    }

    if (-not $HypervisorProfile.hyperv_state_verified) {
        'The Hyper-V state could not be verified. Run the tool as administrator to check it.'
    }
}
