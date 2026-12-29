function Get-NominalMemoryGb {
    <#
    .SYNOPSIS
        Returns the installed (marketing) memory size of the host.

    .DESCRIPTION
        Windows reports less RAM than is installed because firmware and integrated graphics
        reserve a share of it (for example 5.9 GB on an 8 GB laptop). The size of the memory
        modules is used when Windows reports it, otherwise the reported value is rounded up.
        Threshold checks use this nominal value so that 8 GB and 16 GB hosts are not treated as smaller machines.
        Resource caps that protect the host must keep using the reported value.
    #>
    param(
        [Parameter(Mandatory = $true)]
        [pscustomobject]$Memory
    )

    $reportedGb = [double]$Memory.total_gb
    $installedProperty = $Memory.PSObject.Properties['installed_gb']
    $installedGb = if ($installedProperty) { [double]$installedProperty.Value } else { 0 }

    if ($reportedGb -le 0) {
        return [double]0
    }

    if ($installedGb -ge $reportedGb) {
        return $installedGb
    }

    return [double][math]::Ceiling([math]::Round($reportedGb, 1))
}
