<#
.SYNOPSIS
    Logfajl feldolgozasa es legaktivabb IP-k listazasa.
.DESCRIPTION
    Beolvassa a megadott access.log fajlt es megszamolja melyik IP hanyszor keresett.
.EXAMPLE
    .\Get-LogRiport.ps1 -Path access.log | Format-Table
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Path,
    [int]$Top = 10,
    [int]$Status,
    [switch]$Csendes
)
try {
    $sorok = Get-Content -Path $Path -ErrorAction Stop
}
catch {
    Write-Error "Hiba: nem talalhato a fajl."
    return
}
$lista = @()
foreach ($sor in $sorok) {
    $mezok = $sor -split " "
    $ip = $mezok[0]
    $kod = [int]$mezok[8]
    $ido = [double]$mezok[10]
    if ($Status -and $kod -ne $Status) {
        continue
    }
    $lista += [PSCustomObject]@{
        IP = $ip
        Status = $kod
        Valaszido = $ido
    }
}
$osszes = $lista.Count
$lista | Group-Object IP | ForEach-Object {
    $atlag = ($_.Group | Measure-Object Valaszido -Average).Average
    $szazalek = ($_.Count / $osszes) * 100
    [PSCustomObject]@{
        IP = $_.Name
        Keresek = [int]$_.Count
        Arany = [math]::Round($szazalek, 2)
        AtlagIdo = [math]::Round($atlag, 3)
    }
} | Sort-Object Keresek -Descending | Select-Object -First $Top