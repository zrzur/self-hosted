#!/usr/bin/env bash

set -e
SECRETS_FOUND=0
IS_OVERWRITING=0
IS_REPAIRING=0
DOMAIN=
VIDEO_ENABLED=
# Set by ./zrzur: domain, proxy, local (this computer only) or network (a .test
# name on your own network). Empty: this script is run by hand and asks.
MODE=${ZRZUR_MODE:-}

usage() {
    echo "Usage: ./generate_config.sh [--overwrite | --repair] DOMAIN"
    echo "  --overwrite  write the configuration again (secrets.env is kept)"
    echo "  --repair     add only the secrets that are missing, change nothing else"
    exit 1
}

# Files that hold secrets are created private from the start (mode 600), so no
# other account on the machine can read them between creation and a later chmod.
private_file() {
    (umask 077 && : > "$1") && chmod 600 "$1"
}

# Write KEY=VALUE into .env and keep every other line (pinned versions, your own settings)
set_env() {
    touch .env
    { grep -v "^$1=" .env || true; } > .env.new
    printf '%s=%s\n' "$1" "$2" >> .env.new
    mv .env.new .env
}

loadSecrets() {
    SECRETS_FOUND=1
    chmod 600 secrets.env
    set -a && source secrets.env && set +a
}

# Check args to ensure correct usage
# No args is not valid
if [[ $# -eq 1 ]]; then
    if [[ $1 = --* ]]; then
        usage
    fi
    DOMAIN=$1
elif [[ $# -eq 2 ]]; then
    if [[ $1 != --overwrite && $1 != --repair ]]; then
        usage
    fi
    if [[ $2 = --* ]]; then
        usage
    fi
    DOMAIN=$2
    if [[ $1 = --repair ]]; then IS_REPAIRING=1; else IS_OVERWRITING=1; fi
else
    usage
fi

if test -f "secrets.env"; then
    loadSecrets
fi

if [[ $IS_REPAIRING -eq 1 ]] && { ! test -f Revolt.toml || ! test -f secrets.env; }; then
    echo "Nothing to repair: Revolt.toml or secrets.env is missing. Restore them from a backup, or run this script without --repair."
    exit 1
fi

if test -f "Revolt.toml" && [[ $IS_REPAIRING -eq 0 ]]; then
    if [[ $IS_OVERWRITING -eq 1 ]]; then
        if [ "$SECRETS_FOUND" -eq "0" ]; then
            echo "Overwrite flag passed, but secrets.env not found. This script will refuse to execute an overwrite without secrets.env."
            echo "If you are absolutely sure you want to overwrite your secrets with new secrets, copy the secrets.env.example file without modifying it's contents using command 'cp secrets.env.example secrets.env'."
            echo "If you do not copy your existing secrets into secrets.env you WILL lose access to ALL of your files store in your Zrzur instance."
            exit 1
        fi
        echo "Overwriting existing config."
        echo "Renaming Revolt.toml to Revolt.toml.old"
        mv Revolt.toml Revolt.toml.old || true
        echo "Renaming livekit.yml to livekit.yml.old"
        mv livekit.yml livekit.yml.old || true
        if [ -z "$MODE" ]; then
            echo "Renaming compose.override.yml to compose.override.yml.old"
            mv compose.override.yml compose.override.yml.old || true
        fi
        echo "Renaming .env.web to .env.web.old"
        mv .env.web .env.web.old || true
    else
        echo "Existing config found, in caution, this script will refuse to execute if you have existing config."
        if [ "$SECRETS_FOUND" -eq "0" ]; then
            echo "Please configure secrets.env with your existing secrets to prevent losing access to your saved files in your Zrzur instance. You can see instructions on how to configure it by reading the file secrets.env.example. You can do this by running the command 'cat secrets.env.example'."
            echo "Overwriting your existing config will result in you losing access to all current files stored on your Zrzur instance unless you copy your old secrets into secrets.env."
        else
            echo "secrets.env found, please ensure it matches what is currently in your Revolt.toml."
        fi
        echo "This script will back up your old config if you choose to overwrite."
        echo "To overwrite the existing config, run the script again with the --overwrite flag"
        usage
    fi
fi

if [ "$SECRETS_FOUND" -eq "0" ]; then
    (umask 077 && cp secrets.env.example secrets.env)
    loadSecrets
else
    echo "Checking if secrets file needs to be updated..."
    if [ "$PUSHD_VAPID_PRIVATEKEY" != "" ] || [ "$PUSHD_VAPID_PUBLICKEY" != "" ] || [ "$FILES_ENCRYPTION_KEY" != "" ] || [ "$LIVEKIT_WORLDWIDE_SECRET" != "" ] || [ "$LIVEKIT_WORLDWIDE_KEY" != "" ]; then
        echo "Old secrets found. Your secrets will be rewritten in the new format. If you have any custom secrets not managed by this file, you will need to convert them to the new format."
        echo "See https://github.com/stoatchat/stoatchat/pull/576"
        echo "Renaming secrets.env to secrets.env.old"
        mv secrets.env secrets.env.old
        echo "Copying old secrets to new format..."
        (umask 077 && cp secrets.env.example secrets.env)
        chmod 600 secrets.env
        printf "REVOLT__PUSHD__VAPID__PRIVATE_KEY='%s'\n" $PUSHD_VAPID_PRIVATEKEY >> secrets.env
        printf "REVOLT__PUSHD__VAPID__PUBLIC_KEY='%s'\n" $PUSHD_VAPID_PUBLICKEY >> secrets.env
        echo "" >> secrets.env
        printf "REVOLT__FILES__ENCRYPTION_KEY='%s'\n" $FILES_ENCRYPTION_KEY >> secrets.env
        echo "" >> secrets.env
        printf "REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET='%s'\n" $LIVEKIT_WORLDWIDE_SECRET >> secrets.env
        printf "REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY='%s'\n" $LIVEKIT_WORLDWIDE_KEY >> secrets.env
        loadSecrets
    fi
fi

# A random login for MinIO and the uploads service, unique to this install
random_token() { head -c 512 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9' | head -c "$1"; }

if [ "${REVOLT__FILES__S3__ACCESS_KEY_ID:-}" = "" ] || [ "${REVOLT__FILES__S3__SECRET_ACCESS_KEY:-}" = "" ]; then
    echo "Generating MinIO credentials..."
    MINIO_USER="zrzur$(random_token 12)"
    MINIO_SECRET="$(random_token 48)"
    printf "MINIO_ROOT_USER='%s'\n" "$MINIO_USER" >> secrets.env
    printf "MINIO_ROOT_PASSWORD='%s'\n" "$MINIO_SECRET" >> secrets.env
    printf "REVOLT__FILES__S3__ACCESS_KEY_ID='%s'\n" "$MINIO_USER" >> secrets.env
    printf "REVOLT__FILES__S3__SECRET_ACCESS_KEY='%s'\n" "$MINIO_SECRET" >> secrets.env
    loadSecrets
fi

# Passwords for MongoDB, Valkey (Redis) and RabbitMQ, unique to this install.
# A release server refuses to start with a database URL that has no password,
# or with the example RabbitMQ password. Letters and digits only, so they go
# into the connection URLs as they are.
if [ "${MONGO_INITDB_ROOT_PASSWORD:-}" = "" ]; then
    echo "Generating the MongoDB password..."
    MONGO_SECRET="$(random_token 40)"
    printf "MONGO_INITDB_ROOT_USERNAME='zrzur'\n" >> secrets.env
    printf "MONGO_INITDB_ROOT_PASSWORD='%s'\n" "$MONGO_SECRET" >> secrets.env
    printf "REVOLT__DATABASE__MONGODB='mongodb://zrzur:%s@database/'\n" "$MONGO_SECRET" >> secrets.env
    loadSecrets
fi
if [ "${VALKEY_PASSWORD:-}" = "" ]; then
    echo "Generating the Valkey (Redis) password..."
    VALKEY_SECRET="$(random_token 40)"
    printf "VALKEY_PASSWORD='%s'\n" "$VALKEY_SECRET" >> secrets.env
    printf "REVOLT__DATABASE__REDIS='redis://:%s@redis/'\n" "$VALKEY_SECRET" >> secrets.env
    loadSecrets
fi
if [ "${RABBITMQ_DEFAULT_PASS:-}" = "" ]; then
    echo "Generating the RabbitMQ password..."
    RABBIT_SECRET="$(random_token 40)"
    printf "RABBITMQ_DEFAULT_USER='zrzur'\n" >> secrets.env
    printf "RABBITMQ_DEFAULT_PASS='%s'\n" "$RABBIT_SECRET" >> secrets.env
    printf "REVOLT__RABBIT__USERNAME='zrzur'\n" >> secrets.env
    printf "REVOLT__RABBIT__PASSWORD='%s'\n" "$RABBIT_SECRET" >> secrets.env
    loadSecrets
fi

# The link proxy refuses to sign tickets without this key; an empty key stays off
if [ "${REVOLT__JANUARY__PROXY_KEY:-}" = "" ]; then
    echo "Generating the link proxy key..."
    printf "REVOLT__JANUARY__PROXY_KEY='%s'\n" "$(random_token 64)" >> secrets.env
    loadSecrets
fi

# The link preview service answers our own API only, with this key (required)
if [ "${REVOLT__JANUARY__EMBED_KEY:-}" = "" ]; then
    echo "Generating the link preview key..."
    printf "REVOLT__JANUARY__EMBED_KEY='%s'\n" "$(random_token 64)" >> secrets.env
    loadSecrets
fi

# Sign-up captcha: Cloudflare Turnstile. The secret is typed hidden and stored
# only in secrets.env (git-ignored). On a public address Zrzur refuses to start
# without it, except where every new account needs an invitation code.
if [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SECRET:-}" = "" ] || [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SITEKEY:-}" = "" ]; then
    if [ "$MODE" = "local" ] || [ "$MODE" = "network" ]; then
        # Without a public address there is nothing for the captcha to protect.
        # The backend accepts this for localhost and .test names only; it
        # ignores the line for every other address.
        if [ "${ZRZUR_ALLOW_EXAMPLE_SECRETS:-}" = "" ]; then
            printf "ZRZUR_ALLOW_EXAMPLE_SECRETS='local'\n" >> secrets.env
            loadSecrets
        fi
    elif [ -n "$MODE" ]; then
        : # ./zrzur asks for the keys itself, and only where sign-up is open
    elif [ -t 0 ]; then
        echo "Cloudflare Turnstile keys are required (create a widget in the Cloudflare dashboard)."
        if [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SITEKEY:-}" = "" ]; then
            read -rp "Turnstile site key (public): " turnstile_sitekey
            printf "REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SITEKEY='%s'\n" "$turnstile_sitekey" >> secrets.env
        fi
        if [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SECRET:-}" = "" ]; then
            read -rsp "Turnstile secret key (hidden): " turnstile_secret; echo
            printf "REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SECRET='%s'\n" "$turnstile_secret" >> secrets.env
            unset turnstile_secret
        fi
        loadSecrets
    else
        echo "WARNING: Turnstile keys are missing from secrets.env. Zrzur will not start in production until they are set."
    fi
fi

# Encryption at rest (Zrzur 26.5): e-mail addresses and two-factor secrets are
# stored sealed and passwords are peppered. A release server refuses to start
# with the example keys. Made once and kept in secrets.env, never replaced:
# a lost or changed index key or pepper stops every login. Back up secrets.env.
if [ "${REVOLT__CRYPTO__INDEX_KEY:-}" = "" ] || [ "${REVOLT__CRYPTO__PEPPER:-}" = "" ] || [ "${ZRZUR_CRYPTO_SEAL_KEY:-}" = "" ]; then
    if [ "${REVOLT__CRYPTO__INDEX_KEY:-}${REVOLT__CRYPTO__PEPPER:-}${ZRZUR_CRYPTO_SEAL_KEY:-}" != "" ]; then
        echo "secrets.env has only some of the encryption-at-rest keys (REVOLT__CRYPTO__INDEX_KEY, REVOLT__CRYPTO__PEPPER, ZRZUR_CRYPTO_SEAL_KEY)."
        echo "Refusing to make new ones over them: restore the missing ones from your backup."
        exit 1
    fi
    echo "Generating the encryption-at-rest keys (back up secrets.env: without them nobody can sign in)..."
    random_key() { head -c 32 /dev/urandom | base64 | tr -d '\n'; }
    printf "REVOLT__CRYPTO__INDEX_KEY='%s'\n" "$(random_key)" >> secrets.env
    printf "REVOLT__CRYPTO__PEPPER='%s'\n" "$(random_key)" >> secrets.env
    printf "ZRZUR_CRYPTO_SEAL_KEY='%s'\n" "$(random_key)" >> secrets.env
    loadSecrets
fi

if [[ $IS_REPAIRING -eq 1 ]]; then
    echo "Every secret is in place."
    exit 0
fi

echo "Configuring Zrzur with hostname $DOMAIN"

STOAT_HOSTNAME="https://$DOMAIN"
WEB_BASE="https://$DOMAIN"
WS_BASE="wss://$DOMAIN"
HTTP_PORT=${ZRZUR_HTTP_PORT:-8880}

# What Docker publishes, written by ./zrzur into its own file, so that
# compose.override.yml stays yours
generated_ports() {
    echo "# Written by ./zrzur. Your own changes go into compose.override.yml."
    echo "services:"
    echo "  caddy:"
    echo "    ports: !override"
    echo "      - \"127.0.0.1:$HTTP_PORT:80\""
    if [ "$MODE" = "local" ]; then
        echo "  livekit:"
        echo "    ports: !override"
        echo "      - \"127.0.0.1:$VOICE_TCP:$VOICE_TCP\""
        echo "      - \"127.0.0.1:$VOICE_UDP:$VOICE_UDP/udp\""
    fi
}

# Voice: one TCP and one UDP port. An installation from before that uses the
# range 50000-50100 keeps it: its firewall is open for that range.
VOICE_TCP=${ZRZUR_VOICE_TCP_PORT:-7881}
VOICE_UDP=${ZRZUR_VOICE_UDP_PORTS:-7882}
if [[ $IS_OVERWRITING -eq 1 ]] && [ -z "${ZRZUR_VOICE_UDP_PORTS:-}" ] && grep -q "port_range_start" livekit.yml.old 2>/dev/null; then
    VOICE_UDP="$(sed -n 's/^ *port_range_start: *//p' livekit.yml.old)-$(sed -n 's/^ *port_range_end: *//p' livekit.yml.old)"
fi

case "$MODE" in
    "")
        if [ -n "${ZRZUR_BEHIND_PROXY:-}" ]; then REPLY=$ZRZUR_BEHIND_PROXY; else read -rp "Would you like to place Zrzur behind another reverse proxy? [y/N]: "; fi
        if [ "$REPLY" = "y" ] || [ "$REPLY" = "Y" ]; then
            echo "Yes received. Configuring for reverse proxy."
            STOAT_HOSTNAME=':80'
            echo "Writing compose.override.yml..."
            printf 'services:\n  caddy:\n    ports: !override\n     - "127.0.0.1:8880:80"\n' > compose.override.yml
            echo "caddy is configured to host on 127.0.0.1:8880. If your proxy is on another machine or you need a different port, modify the compose.override.yml."
            TRUSTED_PROXIES="private_ranges"
            set_env STOAT_DOMAIN ""
        else
            echo "No received. Configuring with built in caddy as primary reverse proxy."
            set_env STOAT_DOMAIN "$DOMAIN"
        fi
        ;;
    proxy)
        STOAT_HOSTNAME=':80'
        TRUSTED_PROXIES="private_ranges"
        set_env STOAT_DOMAIN ""
        generated_ports > compose.generated.yml
        ;;
    local)
        STOAT_HOSTNAME=':80'
        WEB_BASE="http://localhost:$HTTP_PORT"
        WS_BASE="ws://localhost:$HTTP_PORT"
        set_env STOAT_DOMAIN ""
        generated_ports > compose.generated.yml
        ;;
    domain|network)
        set_env STOAT_DOMAIN "$DOMAIN"
        echo "services: {}" > compose.generated.yml
        ;;
    *)
        echo "ZRZUR_MODE is domain, proxy, local or network, not '$MODE'."
        exit 1
        ;;
esac
if [ -n "$MODE" ] && [ -n "${ZRZUR_SUBNET:-}" ]; then
    printf 'networks:\n  default:\n    ipam:\n      config:\n        - subnet: %s\n' "$ZRZUR_SUBNET" >> compose.generated.yml
fi
set_env ZRZUR_VOICE_TCP_PORT "$VOICE_TCP"
set_env ZRZUR_VOICE_UDP_PORTS "$VOICE_UDP"

if [ -n "${ZRZUR_VIDEO:-}" ]; then REPLY=$ZRZUR_VIDEO; else read -rp "Would you like to enable camera and screen sharing? [Y/n]: "; fi
if [ "$REPLY" = "n" ] || [ "$REPLY" = "N" ]; then
    echo "No received. Not configuring video."
else
    echo "Yes received. Configuring video."
    VIDEO_ENABLED=true
fi

# Generate secrets
echo "Generating secrets..."
if [ "$REVOLT__PUSHD__VAPID__PRIVATE_KEY" = "" ]; then 
    if [ "$REVOLT__PUSHD__VAPID__PUBLIC_KEY" != "" ]; then
        echo "VAPID public key is defined when private key isn't?"
        echo "Did you forget to copy the REVOLT__PUSHD__VAPID__PRIVATE_KEY secret?"
        echo "Try removing REVOLT__PUSHD__VAPID__PUBLIC_KEY if you do not have a private key."
        exit 1
    fi
    echo "Generating Pushd VAPID secrets..."
    private_file vapid_private.pem
    openssl ecparam -name prime256v1 -genkey -noout -out vapid_private.pem
    REVOLT__PUSHD__VAPID__PRIVATE_KEY=$(base64 -i vapid_private.pem | tr -d '\n' | tr -d '=')
    REVOLT__PUSHD__VAPID__PUBLIC_KEY=$(openssl ec -in vapid_private.pem -outform DER|tail --bytes 65|base64|tr '/+' '_-'|tr -d '\n'|tr -d '=')
    rm vapid_private.pem
    echo "" >> secrets.env
    printf "REVOLT__PUSHD__VAPID__PRIVATE_KEY='%s'\n" $REVOLT__PUSHD__VAPID__PRIVATE_KEY >> secrets.env
    printf "REVOLT__PUSHD__VAPID__PUBLIC_KEY='%s'\n" $REVOLT__PUSHD__VAPID__PUBLIC_KEY >> secrets.env
elif [ "$REVOLT__PUSHD__VAPID__PUBLIC_KEY" = "" ]; then
    echo "VAPID private key is defined when public key isn't?"
    echo "Did you forget to copy the REVOLT__PUSHD__VAPID__PUBLIC_KEY secret?"
    echo "Try removing REVOLT__PUSHD__VAPID__PRIVATE_KEY if you do not have a public key."
    exit 1
else
    echo "Using old Pushd VAPID secrets..."
fi

if [ "$REVOLT__FILES__ENCRYPTION_KEY" = "" ]; then
    echo "Generating files encryption secret..."
    REVOLT__FILES__ENCRYPTION_KEY=$(openssl rand -base64 32)
    echo "" >> secrets.env
    printf "REVOLT__FILES__ENCRYPTION_KEY='%s'\n" $REVOLT__FILES__ENCRYPTION_KEY >> secrets.env
else
    echo "Using old files encryption secret..."
fi

if [ "$REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET" = "" ]; then 
    if [ "$REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY" != "" ]; then
        echo "Livekit public key is defined when secret isn't?"
        echo "Did you forget to copy the REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET secret?"
        echo "Try removing REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY if you do not have a secret."
        exit 1
    fi
    echo "Generating Livekit secrets..."
    REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET=$(openssl rand -hex 24)
    REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY=$(openssl rand -hex 6)
    echo "" >> secrets.env
    printf "REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET='%s'\n" $REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET >> secrets.env
    printf "REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY='%s'\n" $REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY >> secrets.env
elif [ "$REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY" = "" ]; then
    echo "Livekit secret is defined when public key isn't?"
    echo "Did you forget to copy the REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY secret?"
    echo "Try removing REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET if you do not have a public key."
    exit 1
else
    echo "Using old Livekit secrets..."
fi

# set hostname for Caddy and vite variables
echo "HOSTNAME=$STOAT_HOSTNAME" > .env.web
if [ -n "${TRUSTED_PROXIES:-}" ]; then
    # behind another proxy: the client address comes from its X-Forwarded-For
    echo "TRUSTED_PROXIES=$TRUSTED_PROXIES" >> .env.web
fi
if [ "$MODE" = "network" ]; then
    # no public certificate exists for a .test name: Caddy makes its own
    echo "CADDY_TLS=tls internal" >> .env.web
fi
echo "VITE_HOST=${WEB_BASE#*://}" >> .env.web
echo "VITE_API_URL=$WEB_BASE/api" >> .env.web
echo "VITE_DEV_GIFBOX_URL=$WEB_BASE/gifbox" >> .env.web

# client config
echo -n "{\"api\":\"$WEB_BASE/api\"}" > stoat.json

# hostnames
echo "# All secrets are stored in secrets.env" > Revolt.toml
echo "# Any configuration added to this file will be overwritten by generate_config on run; however," >> Revolt.toml
echo "# the script will back up your old configuration so you can copy over your old configuration" >> Revolt.toml
echo "# values if needed." >> Revolt.toml
echo "[hosts]" >> Revolt.toml
echo "app = \"$WEB_BASE\"" >> Revolt.toml
echo "api = \"$WEB_BASE/api\"" >> Revolt.toml
echo "events = \"$WS_BASE/ws\"" >> Revolt.toml
echo "autumn = \"$WEB_BASE/autumn\"" >> Revolt.toml
# The API calls January inside the stack; browsers use the public path.
echo "january = \"http://january:14705\"" >> Revolt.toml
echo "january_public = \"$WEB_BASE/january\"" >> Revolt.toml
echo "gifbox = \"$WEB_BASE/gifbox\"" >> Revolt.toml

# livekit hostname
echo "" >> Revolt.toml
echo "[hosts.livekit]" >> Revolt.toml
echo "worldwide = \"$WS_BASE/livekit\"" >> Revolt.toml

# livekit yml (created private first: it receives the LiveKit and Valkey secrets)
private_file livekit.yml
echo "rtc:" > livekit.yml
if [ -n "${ZRZUR_VOICE_IP:-}" ]; then
    # this computer or your own network: no public address to look up
    echo "  use_external_ip: false" >> livekit.yml
    echo "  node_ip: $ZRZUR_VOICE_IP" >> livekit.yml
else
    echo "  use_external_ip: true" >> livekit.yml
fi
case "$VOICE_UDP" in
    *-*)
        echo "  port_range_start: ${VOICE_UDP%-*}" >> livekit.yml
        echo "  port_range_end: ${VOICE_UDP#*-}" >> livekit.yml
        ;;
    *) echo "  udp_port: $VOICE_UDP" >> livekit.yml ;;
esac
echo "  tcp_port: $VOICE_TCP" >> livekit.yml
echo "" >> livekit.yml
echo "redis:" >> livekit.yml
echo "  address: redis:6379" >> livekit.yml
echo "  password: $VALKEY_PASSWORD" >> livekit.yml
echo "" >> livekit.yml
echo "turn:" >> livekit.yml
if [ "${ZRZUR_RELAY:-off}" = "on" ]; then
    echo "  enabled: true" >> livekit.yml
    echo "  udp_port: 3478" >> livekit.yml
else
    echo "  enabled: false" >> livekit.yml
fi
echo "" >> livekit.yml
echo "keys:" >> livekit.yml
echo "  $REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY: $REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET" >> livekit.yml
echo "" >> livekit.yml
echo "webhook:" >> livekit.yml
echo "  api_key: $REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY" >> livekit.yml
echo "  urls:" >> livekit.yml
echo "  - \"http://voice-ingress:8500/worldwide\"" >> livekit.yml
# livekit.yml holds the LiveKit secret
chmod 600 livekit.yml

# livekit config
echo "" >> Revolt.toml
echo "[api.livekit.nodes.worldwide]" >> Revolt.toml
echo "url = \"http://livekit:7880\"" >> Revolt.toml
echo "lat = 0.0" >> Revolt.toml
echo "lon = 0.0" >> Revolt.toml

# Encryption at rest: the sealing key list lives here (a list cannot come from
# an environment variable); its value comes from secrets.env. index_key and
# pepper come from secrets.env directly.
echo "" >> Revolt.toml
echo "[crypto]" >> Revolt.toml
echo "keys = [{ id = \"k1\", key = \"$ZRZUR_CRYPTO_SEAL_KEY\" }]" >> Revolt.toml

# The admin page (/admin on your address) works from your own address only
echo "" >> Revolt.toml
echo "[api.security]" >> Revolt.toml
echo "staff_origins = [\"$WEB_BASE\"]" >> Revolt.toml
if [ "$MODE" = "local" ] || [ "$MODE" = "network" ]; then
    # Everybody at home comes from one address (always so in Docker Desktop):
    # the usual three new accounts a day per address would stop the fourth friend
    echo "" >> Revolt.toml
    echo "[api.security.captcha]" >> Revolt.toml
    echo "signups_per_source_per_day = 100" >> Revolt.toml
fi

# What is finished is on, as on zrzur.com. Off stay: plugins, voice clips and
# recorded rooms (not finished), the picture filter (its model is not published)
# and the shop. Set any of these to false to switch it off.
cat >> Revolt.toml <<'EOF'

[features]
webhooks_enabled = true
message_forwarding_enabled = true
polls_enabled = true
server_events_enabled = true
join_by_link_enabled = true
bot_dms_enabled = true
voice_weak_network_enabled = true
gateway_compression_enabled = true

[features.e2ee]
enabled = true
calls = true

[features.saved_reminders]
enabled = true

[features.rich_presence]
enabled = true

[features.dm_spam]
enabled = true

[features.community]
effects_enabled = true
frames_enabled = true
EOF

# Video config
# We'll enable 1080p video by default, that should be high enough for most users.
if [[ -n "$VIDEO_ENABLED" ]]; then
    echo "" >> Revolt.toml
    echo "[features.limits.new_user]" >> Revolt.toml
    echo "video_resolution = [1920, 1080]" >> Revolt.toml
    echo "video_aspect_ratio = [0.3, 10]" >> Revolt.toml
    echo "" >> Revolt.toml
    echo "[features.limits.default]" >> Revolt.toml
    echo "video_resolution = [1920, 1080]" >> Revolt.toml
    echo "video_aspect_ratio = [0.3, 10]" >> Revolt.toml
fi

echo "The GIF picker needs a Tenor key: see Optional settings in docs/self-hosting.md"

if [[ $IS_OVERWRITING -eq 1 ]]; then
    echo "Overwrote existing config. If any custom configuration was present in old Revolt.toml, you may now copy it over from Revolt.toml.old."
fi