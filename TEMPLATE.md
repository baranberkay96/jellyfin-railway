# Jellyfin 12.4 Media Server: Railway template spec

## Listing

| Field | Value |
|---|---|
| Name | **Jellyfin 12.4 Media Server** |
| Description | Stream your own movies, shows and music, with web uploads and login. (68 chars) |
| Category | Other |
| Icon | `https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/svg/jellyfin.svg` |
| Repo | `baranberkay96/jellyfin-railway` |

## Base market templates (checked 2026-11-30)

| Code | Deploys | Stack | Problems |
|---|---|---|---|
| `jellyfin` | 87 | third-party repo build | unpinned; setup wizard open to the first visitor; no way to add media |
| `jellyfin-media-server` | 35 | `jellyfin/jellyfin:latest` | floating tag, open setup wizard, no upload path |
| `jellyfin-server` | 8 | third-party repo build | same |

## Improvements over market templates

1. **Setup wizard completed privately** through Jellyfin's Startup API (admin + password, Movies/Shows/Music libraries, remote access) before Caddy, the public port and the healthcheck start (STANDARD 8.37/8.41). The wizard endpoints return 401 publicly.
2. **Uploads**: File Browser at `/files` (same credentials, own login) writes into the library folders; market templates had no way to get media onto the volume.
3. Pinned Jellyfin 12.4, File Browser 2.63.23 and Caddy 2.11.9 by digest; one volume `/data` for config, cache and media.
4. `KnownProxies` set to loopback so Jellyfin sees real client IPs through Caddy.
5. Bad passwords lock instead of failing the deploy (8.29); crash dumps removed at start.

## Pinned versions

| Component | Source | Version |
|---|---|---|
| Jellyfin | `jellyfin/jellyfin:12.4@sha256:fea863d0…b771` | 12.4.0 (2026-10-26) |
| File Browser | `filebrowser/filebrowser:v2.63.23@sha256:a469ea07…9a` | 2.63.23 |
| Caddy | `caddy:2.11.9-alpine@sha256:003a9780…6f0` | 2.11.9 |

## Services

### Jellyfin (repo build)
- `railway-start.sh`: Jellyfin on :8096 → waits until `/System/Info/Public` answers (its `/health` is 200 before migrations finish) → wizard via API if `StartupWizardCompleted=false` → File Browser on 127.0.0.1:8081 (`--baseurl /files`) → Caddy on `PORT` 8080. `wait -n` stops the container if any process exits.
- Public domain `targetPort` 8080, healthcheck `/health` (proxied to Jellyfin), timeout 900 s, restart `ON_FAILURE` ×10, volume `/data`.

## Resource estimate

Measured on the test deploy (2026-11-30): 0.36 GB after setup, 0.64 GB after a redeploy with libraries (graph includes page cache); CPU ~0 idle.

| Service | Idle RAM | Typical RAM | CPU |
|---|---|---|---|
| Jellyfin (+File Browser, Caddy) | 0.35-0.65 GB | 0.6-1.5 GB while scanning/transcoding | ~0 idle; ~2 vCPU per 1080p transcode |

Estimated cost: idle ≈ $5-7/month + volume (media size). Minimum plan: Trial for direct play; Hobby/Pro for transcoding and real libraries.

## Verification checklist

- [x] SUCCESS; `/System/Info/Public` → `StartupWizardCompleted: true`, version 12.4.0.
- [x] `/Startup/User` GET/POST publicly → 401.
- [x] Wrong password → 401; generated admin → 200; libraries Movies/Shows/Music exist; KnownProxies set.
- [x] File Browser: wrong password 403, login 200, upload into `Music/` 200 and listed; anonymous API 401.
- [x] `JELLYFIN_ADMIN_PASSWORD=abc` (8.29): redeploy SUCCESS, existing setup kept (persistence across redeploy confirmed).
- [ ] Post-publish deploy: not run (publishing blocked by the workspace live-template limit).

## Open questions

- Transcoding throughput on Railway's shared vCPUs was not benchmarked with real media.
- A failed first-start wizard (e.g. Jellyfin crash mid-setup) leaves the service unhealthy and restarting, by design (never public before setup).
