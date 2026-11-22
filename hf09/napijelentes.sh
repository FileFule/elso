#!/usr/bin/env bash
set -euo pipefail

FORMATUM="szoveg"
FRISSITS=0
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/napijelentes"
CACHE_TTL=3600

URL_ARFOLYAM="${URL_ARFOLYAM:-https://api.frankfurter.dev/v1/latest?base=EUR&symbols=HUF,USD}"
URL_IDOJARAS="${URL_IDOJARAS:-https://api.open-meteo.com/v1/forecast?latitude=47.5&longitude=19.05&daily=temperature_2m_max,temperature_2m_min&timezone=Europe%2FBudapest}"
URL_UNNEPNAPOK="${URL_UNNEPNAPOK:-https://date.nager.at/api/v3/PublicHolidays/$(date +%Y)/HU}"

usage() {
    cat <<EOF
Használat: $0 [--formatum szoveg|json] [--frissits]

Opciók:
  --formatum <szoveg|json>  Kimeneti formátum (alapértelmezett: szoveg)
  --frissits                Gyorsítótár figyelmen kívül hagyása és adatok frissítése
  -h, --help                Súgó megjelenítése
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --formatum)
            if [[ $# -lt 2 ]] || [[ "$2" != "szoveg" && "$2" != "json" ]]; then
                echo "Hiba: A --formatum értéke csak 'szoveg' vagy 'json' lehet." >&2
                exit 1
            fi
            FORMATUM="$2"
            shift 2
            ;;
        --frissits)
            FRISSITS=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Ismeretlen kapcsoló: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

mkdir -p "$CACHE_DIR"

for cmd in curl jq date; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Hiba: Hiányzó parancs: $cmd" >&2
        exit 1
    fi
done

fetch_api() {
    local name="$1"
    local url="$2"
    local cache_file="$CACHE_DIR/${name}.json"
    local now mtime age tmp_file

    if [[ "$FRISSITS" -eq 0 && -f "$cache_file" ]]; then
        now=$(date +%s)
        mtime=$(date -r "$cache_file" +%s 2>/dev/null || stat -c %Y "$cache_file" 2>/dev/null || echo 0)
        age=$((now - mtime))
        if (( age < CACHE_TTL )); then
            if jq -e . "$cache_file" >/dev/null 2>&1; then
                cat "$cache_file"
                return 0
            fi
        fi
    fi

    tmp_file=$(mktemp)
    if ! curl -sSf --max-time 10 "$url" -o "$tmp_file" 2>/dev/null; then
        rm -f "$tmp_file"
        return 1
    fi

    if ! jq -e . "$tmp_file" >/dev/null 2>&1; then
        rm -f "$tmp_file"
        return 1
    fi

    mv "$tmp_file" "$cache_file"
    cat "$cache_file"
    return 0
}

ARFOLYAM_OK=0
EUR_HUF="nem elérhető"
EUR_USD="nem elérhető"
ARFOLYAM_DATUM="nem elérhető"

if ARFOLYAM_JSON=$(fetch_api "arfolyam" "$URL_ARFOLYAM"); then
    ARFOLYAM_OK=1
    EUR_HUF=$(jq -r '.rates.HUF // "nem elérhető"' <<< "$ARFOLYAM_JSON")
    EUR_USD=$(jq -r '.rates.USD // "nem elérhető"' <<< "$ARFOLYAM_JSON")
    ARFOLYAM_DATUM=$(jq -r '.date // "nem elérhető"' <<< "$ARFOLYAM_JSON")
fi

IDOJARAS_OK=0
MA_DATUM="nem elérhető"
MA_MIN="nem elérhető"
MA_MAX="nem elérhető"
HOLNAP_DATUM="nem elérhető"
HOLNAP_MIN="nem elérhető"
HOLNAP_MAX="nem elérhető"

if IDOJARAS_JSON=$(fetch_api "idojaras" "$URL_IDOJARAS"); then
    IDOJARAS_OK=1
    MA_DATUM=$(jq -r '.daily.time[0] // "nem elérhető"' <<< "$IDOJARAS_JSON")
    MA_MIN=$(jq -r '.daily.temperature_2m_min[0] // "nem elérhető"' <<< "$IDOJARAS_JSON")
    MA_MAX=$(jq -r '.daily.temperature_2m_max[0] // "nem elérhető"' <<< "$IDOJARAS_JSON")
    HOLNAP_DATUM=$(jq -r '.daily.time[1] // "nem elérhető"' <<< "$IDOJARAS_JSON")
    HOLNAP_MIN=$(jq -r '.daily.temperature_2m_min[1] // "nem elérhető"' <<< "$IDOJARAS_JSON")
    HOLNAP_MAX=$(jq -r '.daily.temperature_2m_max[1] // "nem elérhető"' <<< "$IDOJARAS_JSON")
fi

UNNEP_OK=0
UNNEP_NEV="nem elérhető"
UNNEP_DATUM="nem elérhető"
UNNEP_NAPOK_MULVA="nem elérhető"

if UNNEP_JSON=$(fetch_api "unnepnapok" "$URL_UNNEPNAPOK"); then
    UNNEP_OK=1
    MA_ISO=$(date +%Y-%m-%d)
    KOVETKEZO_UNNEP=$(jq -c --arg ma "$MA_ISO" '
        [ .[] | select(.date != null and .date >= $ma) ]
        | sort_by(.date)
        | .[0] // empty
    ' <<< "$UNNEP_JSON")

    if [[ -n "$KOVETKEZO_UNNEP" ]]; then
        UNNEP_NEV=$(jq -r '.localName // .name // "nem elérhető"' <<< "$KOVETKEZO_UNNEP")
        UNNEP_DATUM=$(jq -r '.date // "nem elérhető"' <<< "$KOVETKEZO_UNNEP")
        if [[ "$UNNEP_DATUM" != "nem elérhető" ]]; then
            ma_sec=$(date -d "$MA_ISO" +%s 2>/dev/null || echo 0)
            unnep_sec=$(date -d "$UNNEP_DATUM" +%s 2>/dev/null || echo 0)
            if (( ma_sec > 0 && unnep_sec >= ma_sec )); then
                UNNEP_NAPOK_MULVA=$(( (unnep_sec - ma_sec) / 86400 ))
            fi
        fi
    fi
fi

if [[ "$ARFOLYAM_OK" -eq 0 && "$IDOJARAS_OK" -eq 0 && "$UNNEP_OK" -eq 0 ]]; then
    echo "Hiba: Egyetlen adatforrás sem érhető el (nincs hálózati kapcsolat vagy az API-k nem válaszolnak, és nincs érvényes gyorsítótár)." >&2
    exit 1
fi

if [[ "$FORMATUM" == "json" ]]; then
    jq -n \
        --arg keszult "$(date -Iseconds)" \
        --arg eur_huf "$EUR_HUF" \
        --arg eur_usd "$EUR_USD" \
        --arg arfolyam_datum "$ARFOLYAM_DATUM" \
        --arg ma_datum "$MA_DATUM" \
        --arg ma_min "$MA_MIN" \
        --arg ma_max "$MA_MAX" \
        --arg holnap_datum "$HOLNAP_DATUM" \
        --arg holnap_min "$HOLNAP_MIN" \
        --arg holnap_max "$HOLNAP_MAX" \
        --arg unnep_nev "$UNNEP_NEV" \
        --arg unnep_datum "$UNNEP_DATUM" \
        --arg unnep_napok "$UNNEP_NAPOK_MULVA" \
        '{
            keszult: $keszult,
            arfolyam: {
                datum: $arfolyam_datum,
                EUR_HUF: (if $eur_huf == "nem elérhető" then $eur_huf else ($eur_huf | tonumber? // $eur_huf) end),
                EUR_USD: (if $eur_usd == "nem elérhető" then $eur_usd else ($eur_usd | tonumber? // $eur_usd) end)
            },
            idojaras_budapest: {
                ma: {
                    datum: $ma_datum,
                    min_c: (if $ma_min == "nem elérhető" then $ma_min else ($ma_min | tonumber? // $ma_min) end),
                    max_c: (if $ma_max == "nem elérhető" then $ma_max else ($ma_max | tonumber? // $ma_max) end)
                },
                holnap: {
                    datum: $holnap_datum,
                    min_c: (if $holnap_min == "nem elérhető" then $holnap_min else ($holnap_min | tonumber? // $holnap_min) end),
                    max_c: (if $holnap_max == "nem elérhető" then $holnap_max else ($holnap_max | tonumber? // $holnap_max) end)
                }
            },
            kovetkezo_unnepnap: {
                nev: $unnep_nev,
                datum: $unnep_datum,
                napok_mulva: (if $unnep_napok == "nem elérhető" then $unnep_napok else ($unnep_napok | tonumber? // $unnep_napok) end)
            }
        }'
else
    cat <<EOF
=== Napi jelentés ($(date +%Y-%m-%d)) ===

Árfolyamok (adat dátuma: ${ARFOLYAM_DATUM}):
  - EUR/HUF: ${EUR_HUF}
  - EUR/USD: ${EUR_USD}

Időjárás – Budapest:
  - Ma (${MA_DATUM}): min ${MA_MIN} °C, max ${MA_MAX} °C
  - Holnap (${HOLNAP_DATUM}): min ${HOLNAP_MIN} °C, max ${HOLNAP_MAX} °C

Következő magyar ünnepnap:
  - ${UNNEP_NEV} (${UNNEP_DATUM}) — ${UNNEP_NAPOK_MULVA} nap múlva
EOF
fi