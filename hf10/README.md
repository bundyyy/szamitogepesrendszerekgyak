# mi lepett meg a legjobban a Bashhez képest
- Az, hogy mennyi mindenben hasonlóak
# 1. rész
1.
```
PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> (Get-Command Get-* -CommandType Cmdlet).Count
155
```

2.
```
PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> (Get-Process | Get-Member -MemberType Property).Count
52
```

3.
``` 
a Get-Command Csv az Import-Csv-t adja, a Get-Command Json pedig a ConvertFrom-Json-t (a ConvertTo-Json az ellenkező irány)
```

4.
```
Csak a második működik, mert a Format-Table nem az eredeti folyamat objektumokat adja tovább, hanem formázó objektumokat, amelyekben nincs Id property. Az első sorban a Where-Object így $null -gt 1000-et vizsgál, ami mindig hamis, tehát nem kapsz találatot. 
```
5.
```
A "9" -lt "65" szövegként, karakterenként hasonlít. A "9" a "6" után jön, ezért az eredmény False. Az [int]"9" -lt 65 számként hasonlít, ezért True.
```
# 2. rész
```
PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> .\Get-LogRiport.ps1 access.log

Ip             Keresek        Bajt
--             -------        ----
193.224.41.77      717 32595304,00
10.100.174.15        1    76782,00
36.142.27.250        1    90002,00
36.147.82.5          1    71370,00
36.148.4.165         1    65095,00
36.151.119.164       1    72606,00
36.155.144.151       1    25415,00
36.155.93.219        1    44880,00
36.156.104.104       1    88030,00
36.160.7.250         1    28672,00


PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> Get-Help .\Get-LogRiport.ps1 -Examples

NAME
    E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10\Get-LogRiport.ps1

SYNOPSIS
    Access logból riportot készít IP-címenként.


    -------------------------- EXAMPLE 1 --------------------------

    PS > .\Get-LogRiport.ps1 -Path access.log | Format-Table






    -------------------------- EXAMPLE 2 --------------------------

    PS > .\Get-LogRiport.ps1 -Path access.log -Status 404 -Top 3








PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> .\Get-LogRiport.ps1 -Path access.log | Format-Table

Ip             Keresek        Bajt
--             -------        ----
193.224.41.77      717 32595304,00
10.100.174.15        1    76782,00
36.142.27.250        1    90002,00
36.147.82.5          1    71370,00
36.148.4.165         1    65095,00
36.151.119.164       1    72606,00
36.155.144.151       1    25415,00
36.155.93.219        1    44880,00
36.156.104.104       1    88030,00
36.160.7.250         1    28672,00

PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> .\Get-LogRiport.ps1 -Path access.log | Sort-Object Keresek -Descending | Select -First 3

Ip            Keresek        Bajt
--            -------        ----
193.224.41.77     717 32595304,00
10.100.174.15       1    76782,00
36.142.27.250       1    90002,00

PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> .\Get-LogRiport.ps1 -Path access.log | Export-Csv riport.csv -NoTypeInformation
WARNING: Parameter 'NoTypeInformation' is obsolete. This parameter is obsolete and has no effect. The default behavior is to not include type information. Use -IncludeTypeInformation to include type information.
PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> .\Get-LogRiport.ps1 -Path access.log | ConvertTo-Json -Depth 4
[
  {
    "Ip": "193.224.41.77",
    "Keresek": 717,
    "Bajt": 32595304.0
  },
  {
    "Ip": "10.100.174.15",
    "Keresek": 1,
    "Bajt": 76782.0
  },
  {
    "Ip": "36.142.27.250",
    "Keresek": 1,
    "Bajt": 90002.0
  },
  {
    "Ip": "36.147.82.5",
    "Keresek": 1,
    "Bajt": 71370.0
  },
  {
    "Ip": "36.148.4.165",
    "Keresek": 1,
    "Bajt": 65095.0
  },
  {
    "Ip": "36.151.119.164",
    "Keresek": 1,
    "Bajt": 72606.0
  },
  {
    "Ip": "36.155.144.151",
    "Keresek": 1,
    "Bajt": 25415.0
  },
  {
    "Ip": "36.155.93.219",
    "Keresek": 1,
    "Bajt": 44880.0
  },
  {
    "Ip": "36.156.104.104",
    "Keresek": 1,
    "Bajt": 88030.0
  },
  {
    "Ip": "36.160.7.250",
    "Keresek": 1,
    "Bajt": 28672.0
  }
]
PS E:\local__Elte2026\szamrend\szamitogepesrendszerekgyak\hf10> .\Get-LogRiport.ps1 -Path access.log | Where-Object { $_.Keresek -gt 100 }

Ip            Keresek        Bajt
--            -------        ----
193.224.41.77     717 32595304,00


```