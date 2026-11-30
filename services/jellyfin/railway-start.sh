#!/bin/bash
# Jellyfin start (Railway).
#  1. Starts Jellyfin privately and finishes its setup wizard through the API
#     (admin user + password, Movies/Shows/Music libraries) before anything is
#     public: Caddy, which serves the public port and the healthcheck, starts
#     only afterwards (STANDARD 8.37/8.41).
#  2. Starts File Browser (uploads into /data/media) on loopback under /files.
# No deploy-form value stops the deploy; bad values fall back or lock the login.
set -u

log() { echo "[railway-start] $*"; }
warn() { echo "[railway-start] WARNING: $*" >&2; }
rnd() { head -c 48 /dev/urandom | base64 | tr -dc A-Za-z0-9 | head -c 40; }
jesc() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

case "${PORT:-}" in
'' | *[!0-9]*) warn "PORT='${PORT:-}' is not a port number; using 8080"; PORT=8080 ;;
esac
if [ "$PORT" = 8096 ] || [ "$PORT" = 8081 ]; then warn "PORT=$PORT is used internally; using 8080"; PORT=8080; fi
export PORT

user=${JELLYFIN_ADMIN_USER:-}
case "$user" in
'' | *[!A-Za-z0-9._@-]*) warn "JELLYFIN_ADMIN_USER='$user' is empty or has characters other than A-Z a-z 0-9 . _ @ -; using 'admin'"; user=admin ;;
esac
[ "${#user}" -le 64 ] || { warn "JELLYFIN_ADMIN_USER is longer than 64 characters; using 'admin'"; user=admin; }

password=${JELLYFIN_ADMIN_PASSWORD:-}
locked=0
if [ "${#password}" -lt 12 ] || [ "${#password}" -gt 128 ]; then
	warn "JELLYFIN_ADMIN_PASSWORD is empty, shorter than 12 or longer than 128 characters."
	warn "A random password nobody knows is used instead (the admin login is LOCKED on a new install)."
	warn "Fix: set JELLYFIN_ADMIN_PASSWORD (12-128 characters) and redeploy."
	password=$(rnd)
	locked=1
fi
unset JELLYFIN_ADMIN_PASSWORD

mkdir -p /data/config /data/cache /data/media/Movies /data/media/Shows /data/media/Music /data/filebrowser
rm -f /data/config/*.dmp 2>/dev/null

# --- Jellyfin, private until set up -----------------------------------------
/jellyfin/jellyfin &
jf_pid=$!
J=http://127.0.0.1:8096
log "waiting for Jellyfin (first start can take a minute)"
# /health answers before the database migrations finish (then the API is 503),
# so wait until the public system info shows the setup state.
completed=
for _ in $(seq 1 900); do
	kill -0 "$jf_pid" 2>/dev/null || { warn "Jellyfin exited during startup"; exit 1; }
	completed=$(curl -fsS --max-time 3 "$J/System/Info/Public" 2>/dev/null | grep -o '"StartupWizardCompleted":[a-z]*' | cut -d: -f2)
	[ -n "$completed" ] && break
	sleep 1
done

AUTH='MediaBrowser Client="Railway", Device="railway-start", DeviceId="railway-start", Version="1.0"'
if [ "$completed" = "false" ]; then
	log "first start: creating admin '$user' and the default libraries"
	post() { curl -fsS --max-time 30 -o /dev/null -X POST -H 'Content-Type: application/json' -H "Authorization: $AUTH" "$@"; }
	post "$J/Startup/Configuration" -d '{"UICulture":"en-US","MetadataCountryCode":"US","PreferredMetadataLanguage":"en"}' || warn "startup configuration failed"
	curl -fsS --max-time 30 -o /dev/null "$J/Startup/User" || true
	body=$(printf '{"Name":"%s","Password":"%s"}' "$user" "$(jesc "$password")")
	if post "$J/Startup/User" -d "$body"; then
		post "$J/Startup/RemoteAccess" -d '{"EnableRemoteAccess":true}' || warn "remote access setting failed"
		post "$J/Startup/Complete" || warn "completing the wizard failed"
		token=$(curl -fsS --max-time 30 -X POST -H 'Content-Type: application/json' -H "Authorization: $AUTH" \
			"$J/Users/AuthenticateByName" -d "$(printf '{"Username":"%s","Pw":"%s"}' "$user" "$(jesc "$password")")" |
			grep -o '"AccessToken":"[^"]*"' | cut -d'"' -f4)
		if [ -n "$token" ]; then
			# Caddy forwards from loopback: trust it for X-Forwarded-For so Jellyfin sees real client IPs.
			net=$(curl -fsS --max-time 10 -H "Authorization: $AUTH, Token=\"$token\"" "$J/System/Configuration/network" |
				sed 's/"KnownProxies":\[[^]]*\]/"KnownProxies":["127.0.0.1","::1"]/')
			[ -n "$net" ] && { curl -fsS --max-time 10 -o /dev/null -X POST -H 'Content-Type: application/json' \
				-H "Authorization: $AUTH, Token=\"$token\"" "$J/System/Configuration/network" -d "$net" || warn "setting KnownProxies failed"; }
			for lib in "Movies movies" "Shows tvshows" "Music music"; do
				set -- $lib
				curl -fsS --max-time 60 -o /dev/null -X POST -H 'Content-Type: application/json' \
					-H "Authorization: $AUTH, Token=\"$token\"" \
					"$J/Library/VirtualFolders?name=$1&collectionType=$2&paths=%2Fdata%2Fmedia%2F$1&refreshLibrary=false" \
					-d '{"LibraryOptions":{}}' || warn "creating library $1 failed"
			done
			curl -fsS --max-time 10 -o /dev/null -X POST -H "Authorization: $AUTH, Token=\"$token\"" "$J/Sessions/Logout" || true
		else
			warn "could not sign in as '$user' to create the libraries; add them in the dashboard"
		fi
		log "setup finished; sign in as '$user'"
	else
		warn "creating the admin failed; Jellyfin stays private (no healthcheck) and restarts"
		kill "$jf_pid"
		exit 1
	fi
elif [ "$completed" = "true" ]; then
	log "Jellyfin is already set up; change passwords in Jellyfin's dashboard (JELLYFIN_ADMIN_PASSWORD is only used on the first start and for File Browser)"
else
	warn "could not read Jellyfin's setup state; staying private and restarting"
	kill "$jf_pid"
	exit 1
fi
unset body token

# --- File Browser (uploads) ---------------------------------------------------
FB_DB=/data/filebrowser/filebrowser.db
fb() { filebrowser -d "$FB_DB" "$@" >/dev/null; }
if [ ! -f "$FB_DB" ]; then
	fb config init --address 127.0.0.1 --port 8081 --baseurl /files --root /data/media --minimum-password-length 12 \
		--branding.name "Jellyfin media" || warn "File Browser init failed"
	fb users add "$user" "$password" --perm.admin || warn "File Browser user creation failed"
elif [ "$locked" = 0 ]; then
	fb users update "$user" --password "$password" 2>/dev/null || fb users add "$user" "$password" --perm.admin || warn "File Browser password update failed"
fi
unset password
filebrowser -d "$FB_DB" &
fb_pid=$!

# --- Public front door ---------------------------------------------------------
caddy run --config /etc/railway/Caddyfile --adapter caddyfile &
caddy_pid=$!
log "serving on port $PORT (Jellyfin at /, uploads at /files)"

trap 'kill -TERM "$jf_pid" "$fb_pid" "$caddy_pid" 2>/dev/null; wait' TERM INT
wait -n "$jf_pid" "$fb_pid" "$caddy_pid"
warn "a process exited; stopping so Railway restarts the service"
kill -TERM "$jf_pid" "$fb_pid" "$caddy_pid" 2>/dev/null
wait
exit 1
