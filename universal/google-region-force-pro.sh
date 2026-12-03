#!/usr/bin/env bash
# Google Region Force PRO v4.1 — regional alignment and honest diagnostics.
# This script cannot change browser/device geolocation or Google's IP reputation.
set -Eeuo pipefail
SCRIPT_VERSION="4.1"
STATE_DIR="/var/lib/google-region-force"
BACKUP_DIR="/var/backups/google-region-force"
LOG_FILE="/var/log/google-region-force.log"
COUNTRY_OVERRIDE=""
TIMEZONE_OVERRIDE=""
LOCALE_OVERRIDE=""
CHECK_ONLY=0

usage() {
  cat <<'USAGE'
Google Region Force PRO v4.1
Usage: sudo google-region-force-pro [--auto] [--country CODE] [--timezone TZ] [--locale LOCALE] [--check]
  --auto                 Detect country from GeoIP providers (default)
  --country CODE         Explicit ISO country code, e.g. SE, NL, DE
  --timezone TZ          Explicit IANA timezone, e.g. Europe/Stockholm
  --locale LOCALE        Optional system locale, e.g. en_US.UTF-8
  --check                Diagnostics only; do not change system settings
  -h, --help             Show this help
USAGE
}
log() {
  local line="[$(date -Is 2>/dev/null || true)] $*"
  if [[ "$CHECK_ONLY" == 1 ]]; then printf '%s\n' "$line"; else printf '%s\n' "$line" | tee -a "$LOG_FILE"; fi
}
die() { log "ERROR: $*"; exit 1; }

while (($#)); do
  case "$1" in
    --auto) COUNTRY_OVERRIDE=""; shift ;;
    --country) (($# >= 2)) || die "Missing country code"; COUNTRY_OVERRIDE="$(tr '[:lower:]' '[:upper:]' <<<"$2")"; shift 2 ;;
    --timezone) (($# >= 2)) || die "Missing timezone"; TIMEZONE_OVERRIDE="$2"; shift 2 ;;
    --locale) (($# >= 2)) || die "Missing locale"; LOCALE_OVERRIDE="$2"; shift 2 ;;
    --check) CHECK_ONLY=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "Unknown option: $1" ;;
  esac
done
[[ $EUID -eq 0 ]] || die "Run as root."
if [[ -n "$COUNTRY_OVERRIDE" && ! "$COUNTRY_OVERRIDE" =~ ^[A-Z]{2}$ ]]; then die "Country must be a two-letter ISO code."; fi
if [[ -n "$LOCALE_OVERRIDE" && ! "$LOCALE_OVERRIDE" =~ ^[A-Za-z]{2,3}_[A-Za-z]{2}([.@][A-Za-z0-9_-]+)?$ ]]; then die "Invalid locale format: $LOCALE_OVERRIDE"; fi
if [[ -n "$TIMEZONE_OVERRIDE" && "$TIMEZONE_OVERRIDE" == *..* ]]; then die "Invalid timezone path."; fi

if [[ "$CHECK_ONLY" == 0 ]]; then
  mkdir -p "$STATE_DIR" "$BACKUP_DIR"
  touch "$LOG_FILE"; chmod 600 "$LOG_FILE"
fi
[[ -r /etc/os-release ]] && . /etc/os-release || true
[[ "${ID:-}" == ubuntu ]] || log "Warning: tested primarily on Ubuntu; detected ${PRETTY_NAME:-unknown}."

if [[ "$CHECK_ONLY" == 0 && "${GRF_SKIP_DEPS:-0}" != 1 ]]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y --no-install-recommends curl ca-certificates jq locales tzdata
fi
for cmd in curl jq timedatectl getent awk grep sed; do command -v "$cmd" >/dev/null 2>&1 || die "Missing command: $cmd"; done

WHO="$(curl -fsS --connect-timeout 4 --max-time 10 https://ipwho.is/ 2>/dev/null || true)"
API="$(curl -fsS --connect-timeout 4 --max-time 10 https://ipapi.co/json/ 2>/dev/null || true)"
INFO="$(curl -fsS --connect-timeout 4 --max-time 10 https://ipinfo.io/json 2>/dev/null || true)"
WHO_CC="$(jq -r '.country_code // empty' <<<"$WHO" 2>/dev/null || true)"
WHO_TZ="$(jq -r '.timezone.id // empty' <<<"$WHO" 2>/dev/null || true)"
WHO_CITY="$(jq -r '.city // empty' <<<"$WHO" 2>/dev/null || true)"
WHO_REGION="$(jq -r '.region // empty' <<<"$WHO" 2>/dev/null || true)"
API_CC="$(jq -r '.country_code // empty' <<<"$API" 2>/dev/null || true)"
API_TZ="$(jq -r '.timezone // empty' <<<"$API" 2>/dev/null || true)"
INFO_CC="$(jq -r '.country // empty' <<<"$INFO" 2>/dev/null || true)"
INFO_CITY="$(jq -r '.city // empty' <<<"$INFO" 2>/dev/null || true)"
INFO_REGION="$(jq -r '.region // empty' <<<"$INFO" 2>/dev/null || true)"
INFO_ORG="$(jq -r '.org // empty' <<<"$INFO" 2>/dev/null || true)"
PUBLIC_IP="$(jq -r '.ip // empty' <<<"$WHO" 2>/dev/null || true)"
[[ -n "$PUBLIC_IP" ]] || PUBLIC_IP="$(jq -r '.ip // empty' <<<"$INFO" 2>/dev/null || true)"
[[ -n "$PUBLIC_IP" ]] || PUBLIC_IP="$(jq -r '.ip // empty' <<<"$API" 2>/dev/null || true)"

log "Google Region Force PRO v$SCRIPT_VERSION"
log "Public IPv4: ${PUBLIC_IP:-unavailable}"
log "ipwho.is: ${WHO_CC:-unavailable}; ${WHO_REGION:-unknown}; ${WHO_CITY:-unknown}; timezone ${WHO_TZ:-unknown}"
log "ipapi.co: ${API_CC:-unavailable}; timezone ${API_TZ:-unknown}"
log "ipinfo.io: ${INFO_CC:-unavailable}; ${INFO_REGION:-unknown}; ${INFO_CITY:-unknown}; org ${INFO_ORG:-unknown}"

if [[ -n "$COUNTRY_OVERRIDE" ]]; then TARGET_COUNTRY="$COUNTRY_OVERRIDE"
elif [[ -n "$WHO_CC" ]]; then TARGET_COUNTRY="$WHO_CC"
elif [[ -n "$API_CC" ]]; then TARGET_COUNTRY="$API_CC"
else TARGET_COUNTRY="$INFO_CC"; fi
[[ "$TARGET_COUNTRY" =~ ^[A-Z]{2}$ ]] || die "Could not determine country. Specify --country CODE."
if [[ -n "$WHO_CC" && -n "$INFO_CC" && "$WHO_CC" != "$INFO_CC" ]]; then
  log "WARNING: GeoIP providers disagree: ipwho.is=$WHO_CC, ipinfo.io=$INFO_CC."
fi

TARGET_TZ="$TIMEZONE_OVERRIDE"
if [[ -z "$TARGET_TZ" && -z "$COUNTRY_OVERRIDE" ]]; then TARGET_TZ="$WHO_TZ"; [[ -n "$TARGET_TZ" ]] || TARGET_TZ="$API_TZ"; fi
if [[ -z "$TARGET_TZ" ]]; then
  case "$TARGET_COUNTRY" in
    SE) TARGET_TZ=Europe/Stockholm ;; NO) TARGET_TZ=Europe/Oslo ;; DK) TARGET_TZ=Europe/Copenhagen ;; NL) TARGET_TZ=Europe/Amsterdam ;;
    BE) TARGET_TZ=Europe/Brussels ;; DE) TARGET_TZ=Europe/Berlin ;; FR) TARGET_TZ=Europe/Paris ;; IT) TARGET_TZ=Europe/Rome ;;
    ES) TARGET_TZ=Europe/Madrid ;; PL) TARGET_TZ=Europe/Warsaw ;; AT) TARGET_TZ=Europe/Vienna ;; CH) TARGET_TZ=Europe/Zurich ;;
    GB) TARGET_TZ=Europe/London ;; IE) TARGET_TZ=Europe/Dublin ;; FI) TARGET_TZ=Europe/Helsinki ;; TR) TARGET_TZ=Europe/Istanbul ;;
    JP) TARGET_TZ=Asia/Tokyo ;; SG) TARGET_TZ=Asia/Singapore ;; AU) TARGET_TZ=Australia/Sydney ;; US) TARGET_TZ=America/New_York ;;
    CA) TARGET_TZ=America/Toronto ;; *) TARGET_TZ="";;
  esac
fi
[[ -z "$TARGET_TZ" || -e "/usr/share/zoneinfo/$TARGET_TZ" ]] || die "Unknown timezone: $TARGET_TZ"
log "Selected country: $TARGET_COUNTRY"
log "Selected timezone: ${TARGET_TZ:-unchanged}"
log "Requested locale: ${LOCALE_OVERRIDE:-unchanged}"

if [[ "$CHECK_ONLY" == 0 ]]; then
  stamp="$(date +%Y%m%d-%H%M%S)"
  for f in /etc/timezone /etc/localtime /etc/default/locale /etc/locale.gen; do [[ -e "$f" ]] && cp -a "$f" "$BACKUP_DIR/$(basename "$f").$stamp.bak"; done
  [[ -z "$TARGET_TZ" ]] || timedatectl set-timezone "$TARGET_TZ"
  if [[ -n "$LOCALE_OVERRIDE" ]]; then
    wanted="$(tr '[:upper:]' '[:lower:]' <<<"${LOCALE_OVERRIDE%%.*}" | tr '-' '_')"
    installed=0
    while IFS= read -r item; do
      candidate="$(tr '[:upper:]' '[:lower:]' <<<"${item%%.*}" | tr '-' '_')"
      [[ "$candidate" == "$wanted" ]] && installed=1
    done < <(locale -a 2>/dev/null || true)
    if [[ "$installed" != 1 ]]; then
      locale_line="$LOCALE_OVERRIDE UTF-8"
      locale_pattern="${LOCALE_OVERRIDE//./\\.}"
      if grep -Eq "^[#[:space:]]*${locale_pattern}[[:space:]]+UTF-8[[:space:]]*$" /etc/locale.gen 2>/dev/null; then
        sed -i -E "s|^[#[:space:]]*(${locale_pattern}[[:space:]]+UTF-8)[[:space:]]*$|\\1|" /etc/locale.gen
        locale-gen "$LOCALE_OVERRIDE"
      else
        die "Locale $LOCALE_OVERRIDE is not listed in /etc/locale.gen; no locale change made."
      fi
    fi
    update-locale LANG="$LOCALE_OVERRIDE"
  fi
  printf 'COUNTRY=%s\nTIMEZONE=%s\nLOCALE=%s\nPUBLIC_IP=%s\nUPDATED_AT=%s\n' "$TARGET_COUNTRY" "$TARGET_TZ" "$LOCALE_OVERRIDE" "$PUBLIC_IP" "$(date -Is)" > "$STATE_DIR/last-config"
fi

echo
echo "========== GOOGLE REGION DIAGNOSTICS v$SCRIPT_VERSION =========="
echo "Public IP: ${PUBLIC_IP:-unknown}"
echo "GeoIP target: $TARGET_COUNTRY"
echo "System timezone: $(timedatectl show -p Timezone --value 2>/dev/null || true)"
echo "System locale: $(locale 2>/dev/null | sed -n 's/^LANG=//p' | head -n1)"
echo "GeoIP organization: ${INFO_ORG:-unknown}"
echo "-- Service reachability (HTTP status only; not account eligibility) --"
for url in https://www.google.com/generate_204 https://www.youtube.com/generate_204 https://gemini.google.com/ https://accounts.google.com/; do
  code="$(curl -4 -L -sS -o /dev/null -w '%{http_code}' --connect-timeout 5 --max-time 15 "$url" 2>/dev/null || true)"
  printf '%-42s %s\n' "$url" "${code:-failed}"
done
echo "-- Google Search automated-request check --"
SEARCH_BODY="$(curl -4 -L -sS --connect-timeout 5 --max-time 15 'https://www.google.com/search?q=test&hl=en&gl=se' 2>/dev/null || true)"
if grep -q 'SG_REL' <<<"$SEARCH_BODY"; then
  echo "Google Search returned SG_REL / a service response; country cannot be inferred from this result."
elif grep -Eqi 'unusual traffic|automated queries|recaptcha' <<<"$SEARCH_BODY"; then
  echo "Google Search returned an automated-traffic challenge."
elif [[ -n "$SEARCH_BODY" ]]; then
  echo "Google Search returned HTML; this does not prove Google's detected country."
else
  echo "Google Search request failed or returned an empty response."
fi
echo "-- DNS --"
for host in google.com youtube.com gemini.google.com; do
  { getent ahostsv4 "$host" 2>/dev/null || true; } | awk -v h="$host" 'NR==1 {print h " -> " $1; found=1} END {if (!found) print h " -> resolution failed"}'
done
echo "-- IPv6 --"
if curl -6 -fsS --connect-timeout 4 --max-time 8 https://api64.ipify.org >/dev/null 2>&1; then echo "IPv6 connectivity: available"; else echo "IPv6 connectivity: unavailable/blocked"; fi
echo "-- IMPORTANT LIMITATION --"
echo "This VPS script cannot read or override Chrome/Windows/device GPS or Google Maps browser geolocation."
echo "Timezone and locale do not change IP geolocation, IP reputation, Google account country, or device location."
echo "If Maps still shows an old home location, inspect browser location permission and the device's location provider separately."
if [[ "$CHECK_ONLY" == 1 ]]; then log "Check-only complete; no settings changed."; else log "Finished. Backups: $BACKUP_DIR"; fi
