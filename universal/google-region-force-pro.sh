#!/usr/bin/env bash
# Google Region Force PRO v4.0 — universal, conservative regional alignment.
# Does not spoof IP geolocation or guarantee Google's country decision.
set -Eeuo pipefail

VERSION="4.0"
STATE_DIR="/var/lib/google-region-force"
BACKUP_DIR="/var/backups/google-region-force"
LOG_FILE="/var/log/google-region-force.log"
COUNTRY_OVERRIDE=""
TIMEZONE_OVERRIDE=""
LOCALE_OVERRIDE=""
CHECK_ONLY=0

usage() {
  cat <<'EOF'
Google Region Force PRO v4.0
Usage: sudo google-region-force-pro [--auto] [--country CODE] [--timezone TZ] [--locale LOCALE] [--check]
Examples:
  sudo google-region-force-pro
  sudo google-region-force-pro --country SE --timezone Europe/Stockholm
  sudo google-region-force-pro --country NL --timezone Europe/Amsterdam
  sudo google-region-force-pro --check
EOF
}
log() {
  local line
  line="[$(date -Is 2>/dev/null || true)] $*"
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
if [[ "$CHECK_ONLY" == 0 ]]; then
  mkdir -p "$STATE_DIR" "$BACKUP_DIR"
  touch "$LOG_FILE"; chmod 600 "$LOG_FILE"
fi
. /etc/os-release
[[ "${ID:-}" == ubuntu ]] || log "Warning: tested primarily on Ubuntu; detected ${PRETTY_NAME:-unknown}."

if [[ "$CHECK_ONLY" == 0 && "${GRF_SKIP_DEPS:-0}" != 1 ]]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y --no-install-recommends curl ca-certificates jq locales tzdata
fi
for cmd in curl jq timedatectl; do command -v "$cmd" >/dev/null 2>&1 || die "Missing command: $cmd"; done

# Three independent GeoIP lookups; country values are best-effort estimates.
WHO="$(curl -fsS --max-time 8 https://ipwho.is/ 2>/dev/null || true)"
API="$(curl -fsS --max-time 8 https://ipapi.co/json/ 2>/dev/null || true)"
INFO="$(curl -fsS --max-time 8 https://ipinfo.io/json 2>/dev/null || true)"
WHO_CC="$(jq -r '.country_code // empty' <<<"$WHO" 2>/dev/null || true)"
WHO_TZ="$(jq -r '.timezone.id // empty' <<<"$WHO" 2>/dev/null || true)"
API_CC="$(jq -r '.country_code // empty' <<<"$API" 2>/dev/null || true)"
API_TZ="$(jq -r '.timezone // empty' <<<"$API" 2>/dev/null || true)"
INFO_CC="$(jq -r '.country // empty' <<<"$INFO" 2>/dev/null || true)"
PUBLIC_IP="$(jq -r '.ip // empty' <<<"$WHO" 2>/dev/null || true)"
[[ -n "$PUBLIC_IP" ]] || PUBLIC_IP="$(jq -r '.ip // empty' <<<"$API" 2>/dev/null || true)"
[[ -n "$PUBLIC_IP" ]] || PUBLIC_IP="$(jq -r '.ip // empty' <<<"$INFO" 2>/dev/null || true)"

log "Public IP: ${PUBLIC_IP:-unknown}"
log "GeoIP ipwho.is: ${WHO_CC:-unavailable} / ${WHO_TZ:-no timezone}"
log "GeoIP ipapi.co: ${API_CC:-unavailable} / ${API_TZ:-no timezone}"
log "GeoIP ipinfo.io: ${INFO_CC:-unavailable}"

if [[ -n "$COUNTRY_OVERRIDE" ]]; then
  TARGET_COUNTRY="$COUNTRY_OVERRIDE"
else
  if [[ -n "$WHO_CC" && "$WHO_CC" == "$API_CC" ]]; then TARGET_COUNTRY="$WHO_CC"
  elif [[ -n "$WHO_CC" ]]; then TARGET_COUNTRY="$WHO_CC"; log "GeoIP sources disagree; using ipwho.is as primary."
  elif [[ -n "$API_CC" ]]; then TARGET_COUNTRY="$API_CC"
  else TARGET_COUNTRY="$INFO_CC"
  fi
fi
[[ "$TARGET_COUNTRY" =~ ^[A-Z]{2}$ ]] || die "Could not determine a valid country. Use --country XX."

TARGET_TZ="$TIMEZONE_OVERRIDE"
if [[ -z "$TARGET_TZ" && -z "$COUNTRY_OVERRIDE" ]]; then
  TARGET_TZ="$WHO_TZ"
  [[ -n "$TARGET_TZ" ]] || TARGET_TZ="$API_TZ"
fi
if [[ -z "$TARGET_TZ" ]]; then
  case "$TARGET_COUNTRY" in
    SE) TARGET_TZ=Europe/Stockholm ;; NO) TARGET_TZ=Europe/Oslo ;;
    DK) TARGET_TZ=Europe/Copenhagen ;; NL) TARGET_TZ=Europe/Amsterdam ;;
    BE) TARGET_TZ=Europe/Brussels ;; DE) TARGET_TZ=Europe/Berlin ;;
    FR) TARGET_TZ=Europe/Paris ;; IT) TARGET_TZ=Europe/Rome ;;
    ES) TARGET_TZ=Europe/Madrid ;; PL) TARGET_TZ=Europe/Warsaw ;;
    AT) TARGET_TZ=Europe/Vienna ;; CH) TARGET_TZ=Europe/Zurich ;;
    GB) TARGET_TZ=Europe/London ;; IE) TARGET_TZ=Europe/Dublin ;;
    FI) TARGET_TZ=Europe/Helsinki ;; TR) TARGET_TZ=Europe/Istanbul ;;
    JP) TARGET_TZ=Asia/Tokyo ;; SG) TARGET_TZ=Asia/Singapore ;;
    AU) TARGET_TZ=Australia/Sydney ;; US) TARGET_TZ=America/New_York ;;
    CA) TARGET_TZ=America/Toronto ;; *) TARGET_TZ="" ;;
  esac
fi

log "Selected country: $TARGET_COUNTRY"
log "Selected timezone: ${TARGET_TZ:-unchanged}"
log "System locale: ${LOCALE_OVERRIDE:-unchanged}"

if [[ "$CHECK_ONLY" == 0 ]]; then
  stamp="$(date +%Y%m%d-%H%M%S)"
  for f in /etc/timezone /etc/localtime /etc/default/locale /etc/locale.gen; do
    [[ -e "$f" ]] && cp -a "$f" "$BACKUP_DIR/$(basename "$f").$stamp.bak"
  done
  if [[ -n "$TARGET_TZ" ]]; then
    [[ -e "/usr/share/zoneinfo/$TARGET_TZ" ]] || die "Timezone not found: $TARGET_TZ"
    timedatectl set-timezone "$TARGET_TZ"
  fi
  if [[ -n "$LOCALE_OVERRIDE" ]]; then
    locale_entry="$LOCALE_OVERRIDE UTF-8"
    locale_pattern="${locale_entry//./\\.}"
    if ! locale -a | tr '[:upper:]' '[:lower:]' | grep -Fqi "${LOCALE_OVERRIDE,,}"; then
      if grep -qE "^[#[:space:]]*${locale_pattern}$" /etc/locale.gen; then
        sed -i -E "s|^[#[:space:]]*(${locale_pattern})$|\\1|" /etc/locale.gen
        locale-gen "$LOCALE_OVERRIDE"
      else
        log "Locale $LOCALE_OVERRIDE is not listed in /etc/locale.gen; not changing locale."
        LOCALE_OVERRIDE=""
      fi
    fi
    [[ -z "$LOCALE_OVERRIDE" ]] || update-locale LANG="$LOCALE_OVERRIDE"
  fi
  {
    printf 'COUNTRY=%s\nTIMEZONE=%s\nLOCALE=%s\nPUBLIC_IP=%s\nUPDATED_AT=%s\n' \
      "$TARGET_COUNTRY" "$TARGET_TZ" "$LOCALE_OVERRIDE" "$PUBLIC_IP" "$(date -Is)"
  } > "$STATE_DIR/last-config"
fi

echo
echo "========== GOOGLE REGION DIAGNOSTICS =========="
echo "Target country: $TARGET_COUNTRY"
echo "Public IP: ${PUBLIC_IP:-unknown}"
echo "System timezone: $(timedatectl show -p Timezone --value 2>/dev/null || true)"
echo "System locale: $(locale 2>/dev/null | sed -n 's/^LANG=//p' | head -n1)"
echo
for url in https://www.google.com/generate_204 https://www.youtube.com/generate_204 https://gemini.google.com/ https://accounts.google.com/; do
  code="$(curl -4 -L -sS -o /dev/null -w '%{http_code}' --max-time 12 "$url" 2>/dev/null || true)"
  printf '%-42s %s\n' "$url" "${code:-failed}"
done
echo "-- DNS --"
for host in google.com youtube.com gemini.google.com; do
  { getent ahostsv4 "$host" 2>/dev/null || true; } | awk -v h="$host" 'NR==1 {print h " -> " $1; found=1} END {if (!found) print h " -> resolution failed"}'
done
echo "-- IPv6 --"
if curl -6 -fsS --max-time 6 https://api64.ipify.org >/dev/null 2>&1; then echo "IPv6 connectivity: available"; else echo "IPv6 connectivity: unavailable/blocked"; fi
echo "-- GeoIP recheck --"
curl -fsS --max-time 8 https://ipwho.is/ 2>/dev/null | jq -r '"Country: \(.country) (\(.country_code)) | Timezone: \(.timezone.id) | IP: \(.ip)"' 2>/dev/null || echo "GeoIP recheck unavailable"
if [[ "$CHECK_ONLY" == 1 ]]; then log "Check-only complete; no settings changed."
else log "Finished. Backups: $BACKUP_DIR"; fi
echo "Note: timezone/locale do not alter IP geolocation. Google may use IP reputation, account history, cookies, browser locale and other signals."
