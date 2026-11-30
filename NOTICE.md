# NOTICE: Jellyfin template

## Software deployed

| Component | Licence | Source |
|---|---|---|
| Jellyfin 12.4 (server, web client, jellyfin-ffmpeg) | GPL-2.0 (© Jellyfin contributors) | official image `jellyfin/jellyfin:12.4`, used unmodified as the base |
| File Browser v2.63.23 | Apache-2.0 (© File Browser contributors) | binary copied from `filebrowser/filebrowser:v2.63.23` |
| Caddy 2.11.9 | Apache-2.0 (© Matthew Holt and the Caddy authors) | binary copied from `caddy:2.11.9-alpine` |

## Written for this template

`services/jellyfin/Dockerfile`, `Caddyfile`, `railway-start.sh`, `template.json`, `README.md`, `TEMPLATE.md`, this file. MIT, © 2026 the template author.

## Upstream sources checked (2026-11-30, read only; nothing was executed locally)

- `jellyfin/jellyfin` v12.4: `Jellyfin.Api/Controllers/StartupController.cs` (wizard API, password required, only while no password is set), `StartupUserDto`.
- `jellyfin/jellyfin-packaging`: `docker/Dockerfile` (env defaults, entrypoint, `/health`).
- `filebrowser/filebrowser` v2.63.23: `Dockerfile`, `cmd/users_add.go`.
- Docker Hub index digests of all three images.

## Market templates reviewed

`jellyfin-media-server`, `jellyfin-server`, `jellyfin` (Railway marketplace): topology only. Nothing was copied.

## Names and affiliation

Jellyfin is a trademark of the Jellyfin project. Community template, not affiliated with or endorsed by it. Icon from homarr-labs/dashboard-icons (Apache-2.0). Use it only for media you have the right to store and stream.
