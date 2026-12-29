Describe 'Get-SystemNotes' {
    BeforeAll {
        . "$PSScriptRoot\..\TestHelpers.ps1"
        . (Join-Path $script:ProjectRoot 'src\core\rules\Get-SystemNotes.ps1')
    }

    It 'stays silent on a fully readable physical PC' {
        @(Get-SystemNotes -HostProfile (Get-HostFixture -Name 'host-high-end') -HypervisorProfile (New-HypervisorProfile) -IsAdmin $true).Count | Should -Be 0
    }

    It 'says that Windows did not answer instead of leaving only invented hardware faults' {
        $hostProfile = Get-HostFixture -Name 'host-high-end'
        $hostProfile.memory.total_gb = 0
        $hostProfile.cpu.threads = 0
        $hostProfile.storage.system_drive_total_gb = 0

        $notes = @(Get-SystemNotes -HostProfile $hostProfile -HypervisorProfile (New-HypervisorProfile) -IsAdmin $true)

        $notes.Count | Should -Be 1
        $notes[0] | Should -Match 'processor, memory, drives'
    }

    It 'explains a run inside a virtual machine' {
        $notes = @(Get-SystemNotes -HostProfile (Get-HostFixture -Name 'host-high-end') -HypervisorProfile (New-HypervisorProfile) -IsAdmin $true -InsideVirtualMachine $true)

        $notes -join ' ' | Should -Match 'inside a virtual machine'
    }

    It 'mentions missing elevation and an unknown Hyper-V state' {
        $notes = @(Get-SystemNotes -HostProfile (Get-HostFixture -Name 'host-high-end') -HypervisorProfile (New-HypervisorProfile -HyperVStateVerified $false) -IsAdmin $false)

        $notes.Count | Should -Be 2
    }
}
