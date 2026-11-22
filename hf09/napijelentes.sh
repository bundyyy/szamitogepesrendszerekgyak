#!/usr/bin/env bash
#
# napijelentes.sh - napi jelentés három nyilvános API-ból: árfolyam, időjárás, ünnepnap
#
# Használat: ./napijelentes.sh [--formatum szoveg|json] [--frissits]   (részletek: --help)
# Kilépési kód: a EX_* konstansok és a súgó listázza őket.

set -euo pipefail

readonly EX_OK=0 EX_PARTIAL=1 EX_USAGE=2 EX_NODATA=3 EX_ENV=4

readonly URL_ARFOLYAM="${URL_ARFOLYAM:-https://api.frankfurter.dev/v1/latest?base=EUR&symbols=HUF,USD}"
readonly URL_IDOJARAS="${URL_IDOJARAS:-https://api.open-meteo.com/v1/forecast?latitude=47.5&longitude=19.05&daily=temperature_2m_max,temperature_2m_min&timezone=Europe%2FBudapest}"
readonly URL_UNNEP="${URL_UNNEP:-https://date.nager.at/api/v3/PublicHolidays}" # + /ÉV/HU
readonly MAX_TIME="${MAX_TIME:-10}"
readonly CACHE_DIR="${CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/napijelentes}"
readonly CACHE_KOR=3600 

export TZ=Europe/Budapest

FORMATUM=szoveg
FRISSITS=0
MA="" HOLNAP="" WORK=""
FAJL="" HONNAN="" HIBA_OK="" SZAKASZ=""
HIBAS=0

usage() {
	local prog="${0##*/}"
	cat <<EOF
Használat: $prog [--formatum szoveg|json] [--frissits]

Napi jelentés: EUR/HUF és EUR/USD árfolyam (a válasz dátumával), budapesti mai és holnapi
maximum/minimum hőmérséklet, a következő magyar ünnepnap és hogy hány nap múlva lesz.

Kapcsolók:
	-h, --help                 ez a súgó, kilépés 0-val
	--formatum szoveg|json     kimenet emberi olvasásra (alapértelmezés) vagy gépi feldolgozásra
	--frissits                 a gyorsítótár (1 óra) figyelmen kívül hagyása, új lekérés

Gyorsítótár: $CACHE_DIR
Kilépési kód: 0 minden adat megvan; 1 valamelyik forrás nem elérhető (a többit kiírja);
              2 hibás használat; 3 egyik forrás sem elérhető; 4 hiányzik a curl vagy a jq.

Példák:
	$prog
	$prog --formatum json | jq .
	$prog --frissits --formatum szoveg
EOF
}

hiba_usage() {
	echo "Hiba: $1" >&2
	usage >&2
	exit "$EX_USAGE"
}

parse_args() {
	while [ "$#" -gt 0 ]; do
		case "$1" in
			-h | --help) usage; exit "$EX_OK" ;;
			--formatum) [ "$#" -ge 2 ] || hiba_usage "a --formatum értéket vár (szoveg vagy json)"; FORMATUM=$2; shift 2 ;;
			--formatum=*) FORMATUM=${1#*=}; shift ;;
			--frissits) FRISSITS=1; shift ;;
			*) hiba_usage "ismeretlen kapcsoló: $1" ;;
		esac
	done
	case "$FORMATUM" in
		szoveg | json) ;;
		*) hiba_usage "a --formatum értéke szoveg vagy json lehet, nem: $FORMATUM" ;;
	esac
}

ellenoriz_kornyezet() {
	local eszkoz
	for eszkoz in curl jq; do
		if ! command -v "$eszkoz" > /dev/null; then
			echo "Hiba: hiányzik a(z) $eszkoz parancs" >&2
			exit "$EX_ENV"
		fi
	done
	mkdir -p -- "$CACHE_DIR" 2> /dev/null || echo "Figyelmeztetés: a gyorsítótár nem hozható létre: $CACHE_DIR" >&2
}

friss() {
	[ -f "$1" ] && [ "$(($(date +%s) - $(stat -c %Y "$1")))" -lt "$CACHE_KOR" ]
}

curl_hiba() {
	case "$1" in
		6) echo "a név nem oldható fel, nincs hálózat?" ;;
		7) echo "nem sikerült kapcsolódni" ;;
		28) echo "időtúllépés, $MAX_TIME mp" ;;
		35 | 60) echo "TLS-hiba" ;;
		56) echo "a kapcsolat megszakadt vagy a proxy elutasította" ;;
		*) echo "curl hiba, kód: $1" ;;
	esac
}


beszerez() {
	local cache tmp http kod=0
	cache="$CACHE_DIR/$1-$(printf '%s' "$2" | sha256sum | cut -c1-12).json"
	FAJL="" HONNAN="" HIBA_OK=""
	if [ "$FRISSITS" -eq 0 ] && friss "$cache"; then
		FAJL=$cache HONNAN=gyorsitotar
		return 0
	fi
	tmp="$WORK/$1.json"
	http=$(curl -sS --max-time "$MAX_TIME" --connect-timeout 5 -o "$tmp" -w '%{http_code}' "$2" 2> /dev/null) || kod=$?
	if [ "$kod" -ne 0 ]; then
		HIBA_OK="nem sikerült letölteni ($(curl_hiba "$kod"))"
	elif [ "$http" != 200 ]; then
		HIBA_OK="a szerver HTTP $http hibát adott"
	elif ! jq -e . "$tmp" > /dev/null 2>&1; then
		HIBA_OK="a válasz nem érvényes JSON (csonka vagy hibaoldal)"
	fi
	[ -z "$HIBA_OK" ] || return 0
	FAJL=$tmp HONNAN=halozat
	if mv -f -- "$tmp" "$cache" 2> /dev/null; then FAJL=$cache; fi
}


arfolyam_json() {
	local hetvege=false
	[ "$(date +%u)" -lt 6 ] || hetvege=true
	jq --arg ma "$MA" --argjson hetvege "$hetvege" '
		{datum: (.date? // null), eur_huf: (.rates?.HUF? // null), eur_usd: (.rates?.USD? // null)}
		| .friss = (.datum == $ma)
		| .megjegyzes = (if .datum == null or .friss then null
			elif $hetvege then "hétvége: a pénzpiac zárva, ez az utolsó munkanapi (\(.datum)) árfolyam"
			else "a mai árfolyam még nem jelent meg, ez a(z) \(.datum) napi" end)' "$1"
}

idojaras_json() {
	jq --arg ma "$MA" --arg holnap "$HOLNAP" '
		def nap($d): (.daily?.time? // []) as $t
			| (if ($t | type) == "array" then ($t | index($d)) else null end) as $i
			| {datum: $d,
				max: (if $i == null then null else (.daily.temperature_2m_max[$i]? // null) end),
				min: (if $i == null then null else (.daily.temperature_2m_min[$i]? // null) end)};
		{egyseg: (.daily_units?.temperature_2m_max? // "°C"), ma: nap($ma), holnap: nap($holnap)}' "$1"
}


unnep_json() {
	jq --arg ma "$MA" '
		[(if type == "array" then .[] else empty end)
			| select((.date? | type) == "string" and .date >= $ma)]
		| sort_by(.date) | first
		| if . == null then null else
			{datum: .date, nev: (.localName // .name // null),
			 hany_nap_mulva: ((((.date + "T00:00:00Z") | fromdate) - (($ma + "T00:00:00Z") | fromdate)) / 86400 | floor)}
		end' "$1"
}


szakasz() { 
	local obj=""
	beszerez "$1" "$2"
	if [ -z "$HIBA_OK" ] && ! obj=$("$3" "$FAJL" 2> /dev/null); then
		HIBA_OK="a válasz szerkezete váratlan"
	fi
	if [ -n "$HIBA_OK" ]; then
		echo "Figyelmeztetés: $1: $HIBA_OK ($2)" >&2
		HIBAS=$((HIBAS + 1))
		SZAKASZ=$(jq -n --arg hiba "$HIBA_OK" '{hiba: $hiba}')
		return 0
	fi
	SZAKASZ=$(jq --arg f "$HONNAN" '(. // {}) + {forras: $f}' <<< "$obj")
}

unnep_szakasz() {
	local ev
	ev=$(date +%Y)
	szakasz unnep "$URL_UNNEP/$ev/HU" unnep_json
	if [ "$(jq -r 'has("datum") or has("hiba")' <<< "$SZAKASZ")" = false ]; then
		szakasz unnep "$URL_UNNEP/$((ev + 1))/HU" unnep_json
	fi
}

jelentes_json() { 
	jq -n --arg keszult "$(date '+%F %T %z')" --arg ma "$MA" \
		--argjson arfolyam "$1" --argjson idojaras "$2" --argjson unnep "$3" \
		'{keszult: $keszult, ma: $ma, arfolyam: $arfolyam, idojaras: $idojaras, kovetkezo_unnep: $unnep}'
}

szoveg_kiir() {
	jq -r '
		def ne(x): if x == null then "nem elérhető" else (x | tostring) end;
		def fok(x; e): if x == null then "nem elérhető" else "\(x) \(e)" end;
		def cache(s): if s.forras == "gyorsitotar" then " [gyorsítótárból]" else "" end;
		"Napi jelentés, \(.ma) (készült: \(.keszult))", "",
		(.arfolyam as $a | "Árfolyam\(if $a.datum then " (\($a.datum) napi adat)" else "" end)\(cache($a))",
			if $a.hiba then "\tnem elérhető: \($a.hiba)" else
				"\tEUR/HUF:\t\(ne($a.eur_huf))", "\tEUR/USD:\t\(ne($a.eur_usd))",
				($a.megjegyzes // empty | "\tMegjegyzés: \(.)") end), "",
		(.idojaras as $i | "Időjárás, Budapest\(cache($i))",
			if $i.hiba then "\tnem elérhető: \($i.hiba)" else
				($i.ma, $i.holnap) as $n | "\t\($n.datum):\tmax \(fok($n.max; $i.egyseg)),\tmin \(fok($n.min; $i.egyseg))"
			end), "",
		(.kovetkezo_unnep as $u | "Következő ünnepnap\(cache($u))",
			if $u.hiba then "\tnem elérhető: \($u.hiba)"
			elif $u.datum == null then "\tnem elérhető"
			elif $u.hany_nap_mulva == 0 then "\t\(ne($u.nev)) (\($u.datum)): ma van"
			else "\t\(ne($u.nev)) (\($u.datum)): \($u.hany_nap_mulva) nap múlva" end)'
}

main() {
	local arfolyam idojaras jelentes
	trap '[ -z "$WORK" ] || rm -rf -- "$WORK"' EXIT
	parse_args "$@"
	ellenoriz_kornyezet
	MA=$(date +%F)
	HOLNAP=$(date -d tomorrow +%F)
	WORK=$(mktemp -d)
	szakasz arfolyam "$URL_ARFOLYAM" arfolyam_json
	arfolyam=$SZAKASZ
	szakasz idojaras "$URL_IDOJARAS" idojaras_json
	idojaras=$SZAKASZ
	unnep_szakasz
	if [ "$HIBAS" -ge 3 ]; then
		echo "Hiba: egyik adatforrás sem érhető el (nincs hálózat?), nincs miből jelentést készíteni." >&2
		return "$EX_NODATA"
	fi
	jelentes=$(jelentes_json "$arfolyam" "$idojaras" "$SZAKASZ")
	if [ "$FORMATUM" = json ]; then
		printf '%s\n' "$jelentes"
	else
		szoveg_kiir <<< "$jelentes"
	fi
	[ "$HIBAS" -eq 0 ] || return "$EX_PARTIAL"
	return "$EX_OK"
}

main "$@"