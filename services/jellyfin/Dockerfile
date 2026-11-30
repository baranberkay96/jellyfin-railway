# Jellyfin for Railway: the official image plus a small front door.
# Caddy (public port) routes /files to File Browser (uploads into the media
# folders) and everything else to Jellyfin. All binaries are pinned by digest.
FROM caddy:2.11.9-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0 AS caddy
FROM filebrowser/filebrowser:v2.63.23@sha256:a469ea076d4a1b4b1d86a41d130f2f536cd9da996a2b1fb39c0d7635f9d89b9a AS filebrowser

FROM jellyfin/jellyfin:12.4@sha256:fea863d0cd9ec445985d9c75fc6ed64e38a1d2766cf0c250a33d553f4fc1b771

COPY --from=caddy /usr/bin/caddy /usr/local/bin/caddy
COPY --from=filebrowser /bin/filebrowser /usr/local/bin/filebrowser
COPY --chmod=0644 Caddyfile /etc/railway/Caddyfile
COPY --chmod=0755 railway-start.sh /usr/local/bin/railway-start.sh

RUN bash -n /usr/local/bin/railway-start.sh \
 && caddy version && filebrowser version \
 && PORT=8080 caddy validate --config /etc/railway/Caddyfile --adapter caddyfile

ENV JELLYFIN_DATA_DIR=/data/config \
    JELLYFIN_CACHE_DIR=/data/cache \
    JELLYFIN_CONFIG_DIR=/data/config/config \
    JELLYFIN_LOG_DIR=/data/config/log \
    XDG_CACHE_HOME=/data/cache

EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/railway-start.sh"]
CMD []
