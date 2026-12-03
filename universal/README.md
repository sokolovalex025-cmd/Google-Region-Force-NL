# Google Region Force PRO v4.0 — Universal

Универсальная версия для VPS на Ubuntu 22.04/24.04. Поддерживает автоматическое определение страны и ручной выбор целевого региона.

## Установка одной командой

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

Проверка без изменений:
```bash
sudo google-region-force-pro --check
```

Другие параметры:
```bash
sudo google-region-force-pro --help
sudo google-region-force-pro --country SE
sudo google-region-force-pro --country NL --timezone Europe/Amsterdam --locale nl_NL.UTF-8
```

## Возможности

- Определение публичного IP и страны по нескольким GeoIP-источникам.
- Автоматический регион или ручной `--country CODE`.
- Настройка часового пояса; локаль меняется только по явному `--locale`.
- Проверка DNS, IPv6 и доступности Google Search, YouTube, Gemini и Google Accounts.
- Резервные копии системных файлов и журнал выполнения.
- Не меняет DNS-серверы, маршруты, firewall, Netplan, cloud-init, Docker, Xray, OpenVPN, WireGuard или AntiZapret.

## Ограничения

Скрипт не подменяет публичный IP и не меняет его регистрацию в GeoIP-базах. Он не гарантирует, какую страну определит Google: сервис может учитывать IP-репутацию, данные аккаунта, cookies, язык браузера и другие сигналы. HTTP-проверка Gemini показывает доступность сайта, а не доступность Gemini для конкретного аккаунта.

Таргет: Ubuntu 22.04/24.04. Установщик выполняет `bash -n` перед установкой.
