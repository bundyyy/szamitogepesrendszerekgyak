## Json formátum
```
bundy@WIN-MDLU3IMS43G:~/elte2026/szamrend/szamitogepesrendszerekgyak/hf09$ ./napijelentes.sh --formatum json | jq .
{
  "keszult": "2026-11-22 18:25:17 +0100",
  "ma": "2026-11-22",
  "arfolyam": {
    "datum": "2026-11-20",
    "eur_huf": 373.55,
    "eur_usd": 1.099,
    "friss": false,
    "megjegyzes": "hétvége: a pénzpiac zárva, ez az utolsó munkanapi (2026-11-20) árfolyam",
    "forras": "gyorsitotar"
  },
  "idojaras": {
    "egyseg": "°C",
    "ma": {
      "datum": "2026-11-22",
      "max": 8.2,
      "min": 3.2
    },
    "holnap": {
      "datum": "2026-11-23",
      "max": 4.8,
      "min": 1.0
    },
    "forras": "gyorsitotar"
  },
  "kovetkezo_unnep": {
    "datum": "2026-12-25",
    "nev": "Karácsony",
    "hany_nap_mulva": 33,
    "forras": "gyorsitotar"
  }
}
```

## szöveg formátum
```
bundy@WIN-MDLU3IMS43G:~/elte2026/szamrend/szamitogepesrendszerekgyak/hf09$ ./napijelentes.sh --formatum szoveg
Napi jelentés, 2026-11-22 (készült: 2026-11-22 18:27:10 +0100)

Árfolyam (2026-11-20 napi adat) [gyorsítótárból]
        EUR/HUF:        373.55
        EUR/USD:        1.099
        Megjegyzés: hétvége: a pénzpiac zárva, ez az utolsó munkanapi (2026-11-20) árfolyam

Időjárás, Budapest [gyorsítótárból]
        2026-11-22:     max 8.2 °C,     min 3.2 °C
        2026-11-23:     max 4.8 °C,     min 1.0 °C

Következő ünnepnap [gyorsítótárból]
        Karácsony (2026-12-25): 33 nap múlva
```

## Ha nincs net

A script előbb a gyorsítótárat nézi: egy órán belül lekért adatot hálózat nélkül is onnan ad.
Ahol nincs friss cache-adat, ott a `curl` hibával tér vissza (DNS-hiba, kapcsolódási hiba, vagy
`--connect-timeout 5` / `--max-time 10` utáni időtúllépés), így egy lógó kérés sem fagyasztja be.
A választ csak sikeres, 200-as HTTP-státuszú, érvényes JSON esetén dolgozza fel, ezért `jq: error`
nem fordul elő.

- Forrásonként egy figyelmeztetés megy a stderr-re a hiba okával.
- Ha mindhárom forrás elérhetetlen: nincs jelentés, csak hibaüzenet, kilépési kód 3.
- Ha csak egy-kettő: a jelentés elkészül, a hiányzó résznél „nem elérhető” áll, kilépési kód 1.

```
$ https_proxy=http://127.0.0.1:9 ./napijelentes.sh --frissits; echo "kilépési kód: $?"
Figyelmeztetés: arfolyam: nem sikerült letölteni (nem sikerült kapcsolódni) (https://api.frankfurter.dev/v1/latest?base=EUR&symbols=HUF,USD)
Figyelmeztetés: idojaras: nem sikerült letölteni (nem sikerült kapcsolódni) (https://api.open-meteo.com/v1/forecast?...)
Figyelmeztetés: unnep: nem sikerült letölteni (nem sikerült kapcsolódni) (https://date.nager.at/api/v3/PublicHolidays/2026/HU)
Hiba: egyik adatforrás sem érhető el (nincs hálózat?), nincs miből jelentést készíteni.
kilépési kód: 3
```