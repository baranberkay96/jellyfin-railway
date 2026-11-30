# Deploy and Host Jellyfin with Railway

Jellyfin is a free, open-source media server for your own movies, TV shows and music, streamed to the browser, phones, TVs and Kodi. This template runs Jellyfin 12.4 on Railway with the admin account created for you, ready-made Movies/Shows/Music libraries, a web uploader at `/files` and a persistent volume.

## About Hosting Jellyfin

Jellyfin is a .NET server with a web client. It scans media folders, fetches artwork and metadata, and streams files directly or transcodes them with FFmpeg. Self-hosting it usually means a server, a reverse proxy, a first-run wizard that anyone could claim, and a way to copy media onto the server. This template handles all of that: Jellyfin starts privately, the setup wizard is completed through Jellyfin's own API with a generated password before the public port opens, and File Browser (behind its own login, same credentials) uploads files into the library folders. Everything lives on one Railway volume at `/data`.

## Common Use Cases

- A private Netflix-style library for your own ripped movies and shows
- A music server for your collection, usable from Jellyfin and Finamp apps
- Sharing home videos with family through individual Jellyfin accounts
- A replacement for Plex without accounts, subscriptions or tracking

## Dependencies for Jellyfin Hosting

- One Railway service built from this repo (official `jellyfin/jellyfin:12.4` image + Caddy + File Browser, all pinned by digest)
- One Railway volume at `/data` (database, metadata cache and your media)

### Deployment Dependencies

- Jellyfin documentation: https://jellyfin.org/docs/
- Jellyfin source: https://github.com/jellyfin/jellyfin
- File Browser: https://filebrowser.org
- Jellyfin client apps: https://jellyfin.org/downloads/clients

### Implementation Details

| Path on the domain | Process | Purpose |
|---|---|---|
| `/` | Jellyfin 12.4 (loopback :8096) | Web client, API, streaming |
| `/files` | File Browser (loopback :8081) | Upload, rename and delete media files |
| `/health` | Jellyfin | Railway healthcheck |

| Volume path | Content |
|---|---|
| `/data/config` | Jellyfin database, settings, logs |
| `/data/cache` | Transcoding and image cache |
| `/data/media/Movies`, `/Shows`, `/Music` | Your media (libraries are created on first start) |

**First sign-in**

1. Open the public domain. Sign in with `JELLYFIN_ADMIN_USER` (default `admin`) and the password in the `JELLYFIN_ADMIN_PASSWORD` variable.
2. Open `https://{your-domain}/files`, sign in with the same credentials and upload media into `Movies`, `Shows` or `Music` (one folder per movie/show is best).
3. In Jellyfin: Dashboard, Libraries, Scan All Libraries (or wait for the scheduled scan).

**Password changes.** The admin password variable is applied to Jellyfin only on the very first start; afterwards change it in Jellyfin's dashboard. File Browser follows the variable on every redeploy. An empty, shorter-than-12 or longer-than-128-character value never opens the server: a random password is used and the deploy log explains how to fix it.

**Transcoding is CPU only.** Railway has no GPUs, so Jellyfin transcodes with the CPU. Direct play (the client supports the file's codecs) costs almost nothing; transcoding a 1080p H.264 stream needs about 2 vCPU, 4K HEVC is not practical. Prefer files your clients play directly, and set a remote bitrate limit in Dashboard, Playback.

**Storage.** Media counts against the volume (Hobby 5 GB, Pro up to 250 GB per volume after resizing). This template is for media you own.

**Plans.** Jellyfin idles around 250-350 MB RAM, so Trial and Hobby work; transcoding needs Hobby or Pro.

**Scaling.** Run one replica (the volume and database are local).

**Upgrading.** Image tags are pinned in `services/jellyfin/Dockerfile` of this repo. Change the `jellyfin/jellyfin` tag/digest to a newer release and redeploy; the volume keeps your data. Do not downgrade across major versions.

### Why Deploy Jellyfin on Railway?

Railway gives Jellyfin HTTPS, a persistent volume and a public URL in one click, with the first-run wizard already completed so nobody else can claim your server. You get a private media server without maintaining hardware. This is a community template, not affiliated with the Jellyfin project.
