# Google Region Force PRO v4.1 — Universal

Универсальный скрипт для Ubuntu 22.04/24.04: проверяет публичный IP и несколько GeoIP-баз, при необходимости настраивает часовой пояс и системную локаль, диагностирует доступность Google/YouTube/Gemini, DNS и IPv6.

> Важно: скрипт не подменяет публичный IP, не меняет его репутацию и не может изменить геолокацию Chrome, Windows, GPS, Google Maps или страну Google-аккаунта. HTTP 200 от Gemini означает только доступность страницы, а SG_REL в ответе Google Search не является доказательством страны.

## Установка

```bash
curl -fsSL https://raw.githubusercontent.com/sokolovalex025-cmd/Google-Region-Force-NL/main/universal/install.sh | sudo bash
```

Швеция:
```bash
curl -fsSL https://raw.githubusercontent.com/sokolovalex025-cmd/Google-Region-Force-NL/main/universal/install.sh | sudo bash -s -- --country SE --timezone Europe/Stockholm
```

Нидерланды:
```bash
curl -fsSL https://raw.githubusercontent.com/sokolovalex025-cmd/Google-Region-Force-NL/main/universal/install.sh | sudo bash -s -- --country NL --timezone Europe/Amsterdam
```

Германия:
```bash
curl -fsSL https://raw.githubusercontent.com/sokolovalex025-cmd/Google-Region-Force-NL/main/universal/install.sh | sudo bash -s -- --country DE --timezone Europe/Berlin
```

## Проверка без изменений

```bash
sudo google-region-force-pro --check
```

Другие параметры:
```bash
sudo google-region-force-pro --help
sudo google-region-force-pro --country SE
sudo google-region-force-pro --country NL --timezone Europe/Amsterdam --locale nl_NL.UTF-8
```

## Что проверяется

- Публичный IPv4 и сведения ipwho.is, ipapi.co, ipinfo.io.
- Расхождения между GeoIP-провайдерами и организация IP.
- Системные часовой пояс и локаль.
- HTTP-доступность Google, YouTube, Gemini и Google Accounts.
- Ответ Google Search на автоматический запрос (включая диагностический маркер SG_REL).
- DNS и доступность IPv6.
- Резервные копии системных файлов и журнал выполнения.

Скрипт не меняет DNS-серверы, маршруты, firewall, Netplan, cloud-init, Docker, Xray, OpenVPN, WireGuard или AntiZapret. При обычном запуске меняет только часовой пояс и явно указанную локаль.

## Ограничения

Google может учитывать IP-репутацию, собственные GeoIP-данные, cookies, аккаунт, язык браузера и другие сигналы. Геолокация браузера может поступать от Windows, Wi-Fi или служб геолокации устройства. Эти источники недоступны VPS-скрипту. Для них нужна отдельная проверка на клиентском компьютере.
