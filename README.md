# Google Region Force

## Universal version: Google Region Force PRO v4.0

For Ubuntu 22.04/24.04 VPS in Sweden, the Netherlands, Germany and other countries, use the universal installer:

```bash
curl -fsSL https://raw.githubusercontent.com/sokolovalex025-cmd/Google-Region-Force-NL/main/universal/install.sh | sudo bash
```

Choose a country explicitly when needed:

```bash
curl -fsSL https://raw.githubusercontent.com/sokolovalex025-cmd/Google-Region-Force-NL/main/universal/install.sh | sudo bash -s -- --country SE --timezone Europe/Stockholm
```

Diagnostics only:

```bash
sudo google-region-force-pro --check
```

See [universal/README.md](universal/README.md) for all options and limitations.

## Legacy

The original Netherlands-specific v2.x/v3.x files remain in the repository for existing installations. New installations should use the universal v4.0 directory.

**Important:** this tool aligns server timezone and optionally locale, and runs connectivity/GeoIP diagnostics. It does not change public IP geolocation or guarantee Google's region decision.
