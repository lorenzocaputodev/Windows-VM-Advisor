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

    It 'ignores a faster drive that is too small for the guest' {
        $assessment = Get-StorageAssessment -Drives @((New-TestDrive 'C:' 500 'SSD'), (New-TestDrive 'D:' 45 'NVMe'))
        $assessment.vm_readiness.state | Should -Be 'ok'
        (Get-Entry $assessment 'linux-mint').vm_profile.storage_location | Should -Be 'C:'
        (Get-Entry $assessment 'windows-11').compatibility_label | Should -Be 'recommended'
    }

    It 'uses a large hard disk when the fast drives are too small for Windows' {
        $assessment = Get-StorageAssessment -Drives @((New-TestDrive 'C:' 60 'NVMe'), (New-TestDrive 'D:' 50 'NVMe'), (New-TestDrive 'E:' 2000 'HDD'))
        $windows11 = Get-Entry $assessment 'windows-11'
        $windows11.compatibility_label | Should -Not -Be 'not_recommended'
        $windows11.vm_profile.storage_location | Should -Be 'E:'
    }

    It 'prefers the drive that holds the whole planned disk' {
        $assessment = Get-StorageAssessment -Drives @((New-TestDrive 'C:' 82 'NVMe'), (New-TestDrive 'D:' 1500 'SSD'))
        $windows11 = Get-Entry $assessment 'windows-11'
        $windows11.vm_profile.storage_location | Should -Be 'D:'
        $windows11.vm_profile.disk_gb | Should -Be 100
    }

    It 'keeps VM files on the system SSD when the other drive cannot hold a guest' {
        $assessment = Get-StorageAssessment -Drives @((New-TestDrive 'C:' 60 'SSD'), (New-TestDrive 'D:' 45 'HDD'))
        (Get-Entry $assessment 'debian-stable').vm_profile.storage_location | Should -Be 'C:'
    }

    It 'prefers an internal hard disk to an external USB drive' {
        $assessment = Get-StorageAssessment -Drives @((New-TestDrive 'C:' 300 'HDD'), (New-TestDrive 'E:' 900 'USB'))
        (Get-Entry $assessment 'linux-mint').vm_profile.storage_location | Should -Be 'C:'
    }

    It 'never proposes a FAT32 drive' {
        $storage = Get-StorageProfile -Storage ([pscustomobject]@{ drives = @((New-TestDrive 'C:' 20 'SSD'), (New-TestDrive 'E:' 900 'SSD' 'FAT32')) })
        $storage.preferred_vm_storage | Should -BeNullOrEmpty
        $storage.drives[1].vm_storage_suitable | Should -BeFalse
    }
}
