# Napi jelentés (`napijelentes.sh`)

Három nyilvános API-ból (Frankfurter árfolyamok, Open-Meteo Budapest időjárás, Nager.Date magyar ünnepnapok) állít össze napi jelentést emberi (`szoveg`) vagy gépi (`json`) formátumban, 1 órás helyi gyorsítótárazással (`~/.cache/napijelentes/`).

## Használat

```bash
./napijelentes.sh [--formatum szoveg|json] [--frissits]
```

## Példakimenetek

### 1. Szöveges formátum (`./napijelentes.sh --formatum szoveg`)

```text
=== Napi jelentés (2026-11-22) ===

Árfolyamok (adat dátuma: 2026-11-20):
  - EUR/HUF: 408.45
  - EUR/USD: 1.0542

Időjárás – Budapest:
  - Ma (2026-11-22): min 2.1 °C, max 7.8 °C
  - Holnap (2026-11-23): min 1.4 °C, max 6.9 °C

Következő magyar ünnepnap:
  - Karácsony (2026-12-25) — 33 nap múlva
```
*(Megjegyzés: hétvégén a devizapiac zárva tart, így az árfolyamoknál a legutóbbi kereskedési nap – péntek – dátuma jelenik meg.)*

### 2. JSON formátum (`./napijelentes.sh --formatum json | jq .`)

```json
{
  "keszult": "2026-11-22T18:54:00+01:00",
  "arfolyam": {
    "datum": "2026-11-20",
    "EUR_HUF": 408.45,
    "EUR_USD": 1.0542
  },
  "idojaras_budapest": {
    "ma": {
      "datum": "2026-11-22",
      "min_c": 2.1,
      "max_c": 7.8
    },
    "holnap": {
      "datum": "2026-11-23",
      "min_c": 1.4,
      "max_c": 6.9
    }
  },
  "kovetkezo_unnepnap": {
    "nev": "Karácsony",
    "datum": "2026-12-25",
    "napok_mulva": 33
  }
}
```

## Mi történik, amikor nincs internetkapcsolat?

**Ha van 1 óránál frissebb gyorsítótár (`~/.cache/napijelentes/`):** A szkript nem próbál hálózati hívást indítani, hanem azonnal a helyi cache-fájlokból olvassa ki és jeleníti meg az adatokat.
**Ha nincs friss cache (vagy a `--frissits` kapcsolóval futtatjuk):** A `curl` hálózati/időtúllépési hibával (`--max-time 10`) leáll, még mielőtt a `jq` feldolgozná a választ. Mivel egyik adatforrás sem érhető el, a szkript egyértelmű, emberi hibaüzenettel (`Hiba: Egyetlen adatforrás sem érhető el...`) az `stderr`-re írva, `1`-es kilépési kóddal áll le (nem dob `jq: parse error` hibát).
**Ha csak az egyik API elérhetetlen:** A hibás végponthoz tartozó mezők `"nem elérhető"` értéket kapnak, miközben a másik két szolgáltatás adatai hibátlanul megjelennek.