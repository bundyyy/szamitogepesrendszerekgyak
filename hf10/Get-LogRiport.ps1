<#
.SYNOPSIS
Access logból riportot készít IP-címenként.
.DESCRIPTION
Beolvassa az access logot, és IP-nként objektumot ad vissza
(Ip, Keresek, Bajt), kérés szerint csökkenő sorrendben.
.PARAMETER Path
A log fájl útvonala.
.PARAMETER Top
Hány sort adjon vissza (alapból 10).
.PARAMETER Status
Csak az ilyen HTTP státuszú sorokat számolja.
.PARAMETER Csendes
Elnyomja az értelmezhetetlen sorokról szóló figyelmeztetést.
.EXAMPLE
.\Get-LogRiport.ps1 -Path access.log | Format-Table
.EXAMPLE
.\Get-LogRiport.ps1 -Path access.log -Status 404 -Top 3
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Path,
    [int]$Top = 10,
    [int]$Status,
    [switch]$Csendes
)

$minta = '^(?<ip>\S+) \S+ \S+ \[[^\]]+\] "[^"]*" (?<status>\d{3}) (?<bytes>\d+|-)'

try {
    $sorok = Get-Content -Path $Path -ErrorAction Stop
}
catch {
    Write-Error "Nem olvasható a fájl: $Path ($($_.Exception.Message))"
    return
}

$talalatok = foreach ($sor in $sorok) {
    if ($sor -match $minta) {
        $st = [int]$Matches.status
        if ($PSBoundParameters.ContainsKey('Status') -and $st -ne $Status) { continue }
        [pscustomobject]@{
            Ip   = $Matches.ip
            Bajt = if ($Matches.bytes -eq '-') { 0 } else { [int64]$Matches.bytes }
        }
    }
    elseif (-not $Csendes) {
        Write-Warning "Értelmezhetetlen sor: $sor"
    }
}

$talalatok | Group-Object Ip | ForEach-Object {
    [pscustomobject]@{
        Ip      = $_.Name
        Keresek = $_.Count
        Bajt    = ($_.Group | Measure-Object Bajt -Sum).Sum
    }
} | Sort-Object Keresek -Descending | Select-Object -First $Top