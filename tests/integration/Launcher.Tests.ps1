Describe 'Windows-VM-Advisor launcher in unusual folders' {
    BeforeAll {
        $projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
        $script:workRoot = Join-Path $env:TEMP ('vmadv-launcher-' + [guid]::NewGuid().ToString('N'))
        $script:toolRoot = Join-Path $script:workRoot ('tool [1] ! ' + [char]0xE8)
        New-Item -ItemType Directory -Path $script:toolRoot -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $projectRoot 'src') -Destination $script:toolRoot -Recurse
        Copy-Item -LiteralPath (Join-Path $projectRoot 'Windows-VM-Advisor.bat') -Destination $script:toolRoot
        $script:resultsRoot = Join-Path $script:toolRoot 'Results'
        $script:latest = Join-Path $script:resultsRoot 'latest'

        $batPath = Join-Path $script:toolRoot 'Windows-VM-Advisor.bat'
        $script:batOutput = & cmd.exe /c ('(echo N& echo.) | "{0}"' -f $batPath) | Out-String
        $script:batExitCode = $LASTEXITCODE
    }

    AfterAll {
        Remove-Item -LiteralPath $script:workRoot -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'completes and writes the results next to the tool' {
        $script:batOutput | Should -Match '\[SUCCESS\]'
        $script:batExitCode | Should -Be 0
        @(Get-ChildItem -LiteralPath $script:latest -File).Count | Should -Be 5
    }

    It 'writes Details.json without a byte order mark' {
        [System.IO.File]::ReadAllBytes((Join-Path $script:latest 'Details.json'))[0] | Should -Be ([byte][char]'{')
    }

    It 'shows the same best-fit guests in the window and in ISO-Recommendations.txt' {
        $isoText = Get-Content -Raw -LiteralPath (Join-Path $script:latest 'ISO-Recommendations.txt')
        $pattern = '(?m)Best (?:Windows|lightweight) option: [^\r\n]+'
        $expected = @([regex]::Matches($isoText, $pattern) | ForEach-Object { $_.Value.Trim() } | Sort-Object)
        $actual = @([regex]::Matches($script:batOutput, $pattern) | ForEach-Object { $_.Value.Trim() } | Sort-Object)
        ($actual -join '|') | Should -Be ($expected -join '|')
    }

    It 'falls back to the archive folder when latest is in use, keeping the path readable for cmd' {
        $pathFile = Join-Path $script:workRoot 'path.txt'
        $lock = [System.IO.File]::Open((Join-Path $script:latest 'Details.json'), 'Open', 'Read', 'Read')
        try {
            $output = & (Join-Path $script:toolRoot 'src\entrypoints\Start-Windows-VM-Advisor.ps1') -ResultsPathFile $pathFile 3>&1 | Out-String
        }
        finally {
            $lock.Dispose()
        }

        $output | Should -Match 'latest'
        $oem = [System.Text.Encoding]::GetEncoding([System.Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
        $reported = [System.IO.File]::ReadAllText($pathFile, $oem).Trim()
        $reported | Should -BeLike '*Results\archive\*'
        $reported.Contains([string][char]0xE8) | Should -BeTrue
        (Test-Path -LiteralPath (Join-Path $reported 'Details.json')) | Should -BeTrue
        (Test-Path -LiteralPath (Join-Path $script:latest 'Details.json')) | Should -BeTrue
    }
}
