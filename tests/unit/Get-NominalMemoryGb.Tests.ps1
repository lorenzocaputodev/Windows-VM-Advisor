Describe 'Get-NominalMemoryGb' {
    BeforeAll {
        $projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
        . (Join-Path $projectRoot 'src\core\util\Get-NominalMemoryGb.ps1')
    }

    It 'maps <Reported> GB reported by Windows to <Expected> GB installed' -ForEach @(
        @{ Reported = 3.5; Expected = 4 }
        @{ Reported = 5.6; Expected = 6 }
        @{ Reported = 7.6; Expected = 8 }
        @{ Reported = 8.0; Expected = 8 }
        @{ Reported = 15.9; Expected = 16 }
        @{ Reported = 31.8; Expected = 32 }
    ) {
        Get-NominalMemoryGb -Memory ([pscustomobject]@{ total_gb = $Reported }) | Should -Be $Expected
    }

    It 'returns zero when no memory was detected' {
        Get-NominalMemoryGb -Memory ([pscustomobject]@{ total_gb = 0 }) | Should -Be 0
    }

    It 'uses the installed modules when integrated graphics reserve <Reserved> GB of <Installed>' -ForEach @(
        @{ Installed = 8; Reserved = 2.1 }
        @{ Installed = 16; Reserved = 2.4 }
    ) {
        $memory = [pscustomobject]@{ total_gb = $Installed - $Reserved; installed_gb = $Installed }
        Get-NominalMemoryGb -Memory $memory | Should -Be $Installed
    }

    It 'ignores an installed size that is missing or smaller than the reported one' {
        Get-NominalMemoryGb -Memory ([pscustomobject]@{ total_gb = 7.6; installed_gb = 0 }) | Should -Be 8
        Get-NominalMemoryGb -Memory ([pscustomobject]@{ total_gb = 15.9; installed_gb = 8 }) | Should -Be 16
    }
}
