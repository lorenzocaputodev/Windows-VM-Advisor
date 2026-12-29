function Test-VirtualMachineHost {
    param(
        $ComputerSystem
    )

    if (-not $ComputerSystem) {
        return $false
    }

    $identity = foreach ($name in @('Manufacturer', 'Model')) {
        $property = $ComputerSystem.PSObject.Properties[$name]
        if ($property) { [string]$property.Value }
    }

    return [bool]((@($identity) -join ' ') -match '(?i)VMware|VirtualBox|\bVirtual Machine\b|\bKVM\b|QEMU|HVM domU|Bochs|Parallels|Google Compute Engine|Amazon EC2|OpenStack|\bCloud PC\b')
}
