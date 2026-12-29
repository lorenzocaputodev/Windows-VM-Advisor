BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'TestHelpers.ps1')
    foreach ($rulePath in Get-AdvisorRulePaths) {
        . (Join-Path $script:ProjectRoot $rulePath)
    }

    function New-TestDrive {
        param([string]$Letter, [double]$FreeGb, [string]$Type, [string]$FileSystem = 'NTFS')

        [pscustomobject]@{
            drive_letter      = $Letter
            is_system_drive   = ($Letter -eq 'C:')
            filesystem        = $FileSystem
            total_gb          = 4000
            free_gb           = $FreeGb
            storage_type_hint = $Type
        }
    }

    function Get-StorageAssessment {
        param([object[]]$Drives)

        $hostProfile = Get-HostFixture -Name 'host-high-end'
        $system = $Drives[0]
        $hostProfile.storage = Get-StorageProfile -Storage ([pscustomobject]@{
                system_drive          = 'C:'
                system_drive_fs       = $system.filesystem
                system_drive_total_gb = $system.total_gb
                system_drive_free_gb  = $system.free_gb
                physical_media_hint   = $system.storage_type_hint
                drives                = $Drives
            })
        return Get-Recommendation -HostProfile $hostProfile -HypervisorProfile (New-HypervisorProfile -VmwareInstalled $true) -UserGoal (New-UserGoal)
    }

    function Get-Entry {
        param($Assessment, [string]$Id)

        return @($Assessment.recommendations | Where-Object { $_.id -eq $Id })[0]
    }
}

Describe 'VM storage selection' {
    It 'reports not_ready instead of failing when <FreeGb> GB are free' -TestCases @(@{ FreeGb = 40 }, @{ FreeGb = 45 }, @{ FreeGb = 51.9 }) {
        $assessment = Get-StorageAssessment -Drives @(New-TestDrive 'C:' $FreeGb 'SSD')
        $assessment.vm_readiness.state | Should -Be 'not_ready'
        , $assessment.vm_readiness.blockers | Should -BeOfType [System.Array]
        @($assessment.vm_readiness.blockers).Count | Should -Be 1
    }
}
