[CmdletBinding()]
param(
    [string]$ReportPath
)

$ErrorActionPreference = 'Stop'

$projectRoot = Join-Path $PSScriptRoot '..'
$schemaPath = Join-Path $projectRoot 'schemas\advisor-report.schema.json'
$detailsPath = if ($ReportPath) { $ReportPath } else { Join-Path $projectRoot 'examples\Details.json' }
$requiredTextFiles = @(
    'System-Info.txt',
    'VM-Readiness.txt',
    'ISO-Recommendations.txt',
    'VM-Profiles.txt'
)

if (-not (Test-Path $schemaPath)) {
    throw 'Schema file not found.'
}

if (-not (Test-Path $detailsPath)) {
    throw 'Sample details report not found.'
}

foreach ($fileName in $requiredTextFiles) {
    $path = Join-Path $projectRoot ('examples\{0}' -f $fileName)
    if (-not (Test-Path $path)) {
        throw ('Expected example file was not found: {0}' -f $fileName)
    }
}

$content = Get-Content -Raw -Encoding UTF8 -LiteralPath $detailsPath | ConvertFrom-Json

function Test-SchemaType {
    param(
        $Value,

        [Parameter(Mandatory = $true)]
        [string]$Type
    )

    switch ($Type) {
        'null' { return $null -eq $Value }
        'object' { return $Value -is [System.Management.Automation.PSCustomObject] }
        'array' { return $Value -is [System.Array] }
        'string' { return $Value -is [string] }
        'boolean' { return $Value -is [bool] }
        'integer' { return ($Value -is [int] -or $Value -is [long]) }
        'number' { return ($Value -is [int] -or $Value -is [long] -or $Value -is [decimal] -or $Value -is [double]) }
        default { throw ('Unsupported schema type: {0}' -f $Type) }
    }
}

function Get-SchemaViolation {
    param(
        $Value,

        [Parameter(Mandatory = $true)]
        [psobject]$Schema,

        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $supportedKeywords = @('$schema', 'title', 'format', 'type', 'enum', 'oneOf', 'required', 'properties', 'items')
    $keywords = @($Schema.PSObject.Properties.Name)
    foreach ($keyword in $keywords) {
        if ($supportedKeywords -notcontains $keyword) {
            throw ('Unsupported schema keyword at {0}: {1}' -f $Path, $keyword)
        }
    }

    if ($keywords -contains 'oneOf') {
        $matching = @($Schema.oneOf | Where-Object { @(Get-SchemaViolation -Value $Value -Schema $_ -Path $Path).Count -eq 0 })
        if ($matching.Count -ne 1) {
            '{0} matches {1} of the allowed alternatives instead of one' -f $Path, $matching.Count
        }
        return
    }

    if ($keywords -contains 'enum' -and @($Schema.enum) -cnotcontains $Value) {
        '{0} has the value "{1}", which is not allowed' -f $Path, $Value
    }

    if ($keywords -contains 'type' -and -not (Test-SchemaType -Value $Value -Type $Schema.type)) {
        '{0} is not of type {1}' -f $Path, $Schema.type
        return
    }

    if ($Value -is [System.Array]) {
        if ($keywords -contains 'items') {
            for ($index = 0; $index -lt $Value.Count; $index++) {
                Get-SchemaViolation -Value $Value[$index] -Schema $Schema.items -Path ('{0}[{1}]' -f $Path, $index)
            }
        }
        return
    }

    if ($Value -isnot [System.Management.Automation.PSCustomObject]) {
        return
    }

    $available = @($Value.PSObject.Properties.Name)
    if ($keywords -contains 'required') {
        foreach ($name in @($Schema.required)) {
            if ($available -cnotcontains $name) {
                '{0}.{1} is missing' -f $Path, $name
            }
        }
    }

    if ($keywords -contains 'properties') {
        foreach ($property in @($Schema.properties.PSObject.Properties)) {
            if ($available -ccontains $property.Name) {
                Get-SchemaViolation -Value $Value.($property.Name) -Schema $property.Value -Path ('{0}.{1}' -f $Path, $property.Name)
            }
        }
    }
}

$schema = Get-Content -Raw -Encoding UTF8 -LiteralPath $schemaPath | ConvertFrom-Json
$violations = @(Get-SchemaViolation -Value $content -Schema $schema -Path 'report')
if ($violations.Count -gt 0) {
    throw ("{0} does not match the schema:`n- {1}" -f $detailsPath, ($violations -join "`n- "))
}

foreach ($recommendation in @($content.recommendations)) {
    if (@($recommendation.PSObject.Properties.Name) -contains 'score') {
        throw 'Public recommendation entries must not expose raw score values.'
    }

    if ($recommendation.compatibility_label -ne 'not_recommended' -and $null -eq $recommendation.vm_profile) {
        throw ('Expected a VM profile for recommendation {0}' -f $recommendation.display_name)
    }
}

Write-Host 'Example Details.json and text outputs match the documented product contract.'
