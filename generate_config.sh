#!/usr/bin/env bash

set -e
SECRETS_FOUND=0
IS_OVERWRITING=0
DOMAIN=
VIDEO_ENABLED=

usage() {
    echo "Usage: ./generate_config.sh [--overwrite] DOMAIN"
    exit 1
}

# Files that hold secrets are created private from the start (mode 600), so no
# other account on the machine can read them between creation and a later chmod.
private_file() {
    (umask 077 && : > "$1") && chmod 600 "$1"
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
    if [[ $1 != --overwrite ]]; then
        usage
    fi
    if [[ $2 = --* ]]; then
        usage
    fi
    DOMAIN=$2
    IS_OVERWRITING=1
else
    usage
fi

if test -f "secrets.env"; then
    loadSecrets
fi

if test -f "Revolt.toml"; then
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
        echo "Renaming compose.override.yml to compose.override.yml.old"
        mv compose.override.yml compose.override.yml.old || true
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
    printf "MINIO_ROOT_USER='%s'
" "$MINIO_USER" >> secrets.env
    printf "MINIO_ROOT_PASSWORD='%s'
" "$MINIO_SECRET" >> secrets.env
    printf "REVOLT__FILES__S3__ACCESS_KEY_ID='%s'
" "$MINIO_USER" >> secrets.env
    printf "REVOLT__FILES__S3__SECRET_ACCESS_KEY='%s'
" "$MINIO_SECRET" >> secrets.env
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
    printf "REVOLT__JANUARY__PROXY_KEY='%s'
" "$(random_token 64)" >> secrets.env
    loadSecrets
fi

# The link preview service answers our own API only, with this key (required)
if [ "${REVOLT__JANUARY__EMBED_KEY:-}" = "" ]; then
    echo "Generating the link preview key..."
    printf "REVOLT__JANUARY__EMBED_KEY='%s'
" "$(random_token 64)" >> secrets.env
    loadSecrets
fi

# Sign-up captcha (required): Cloudflare Turnstile. The secret is typed hidden
# and stored only in secrets.env (git-ignored). Zrzur refuses to start without it.
if [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SECRET:-}" = "" ] || [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SITEKEY:-}" = "" ]; then
    if [ -t 0 ]; then
        echo "Cloudflare Turnstile keys are required (create a widget in the Cloudflare dashboard)."
        if [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SITEKEY:-}" = "" ]; then
            read -rp "Turnstile site key (public): " turnstile_sitekey
            printf "REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SITEKEY='%s'
" "$turnstile_sitekey" >> secrets.env
        fi
        if [ "${REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SECRET:-}" = "" ]; then
            read -rsp "Turnstile secret key (hidden): " turnstile_secret; echo
            printf "REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SECRET='%s'
" "$turnstile_secret" >> secrets.env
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

echo "Configuring Zrzur with hostname $DOMAIN"

STOAT_HOSTNAME="https://$DOMAIN"

if [ -n "${ZRZUR_BEHIND_PROXY:-}" ]; then REPLY=$ZRZUR_BEHIND_PROXY; else read -rp "Would you like to place Zrzur behind another reverse proxy? [y/N]: "; fi
if [ "$REPLY" = "y" ] || [ "$REPLY" = "Y" ]; then
    echo "Yes received. Configuring for reverse proxy."
    STOAT_HOSTNAME=':80'
    echo "Writing compose.override.yml..."
    echo "services:" > compose.override.yml
    echo "  caddy:" >> compose.override.yml
    echo "    ports: !override" >> compose.override.yml
    echo "     - \"127.0.0.1:8880:80\"" >> compose.override.yml
    echo "caddy is configured to host on 127.0.0.1:8880. If your proxy is on another machine or you need a different port, modify the compose.override.yml."
    TRUSTED_PROXIES="private_ranges"
    echo "STOAT_DOMAIN=" > .env
else
    echo "No received. Configuring with built in caddy as primary reverse proxy."
    echo "STOAT_DOMAIN=$DOMAIN" > .env
fi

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
echo "VITE_HOST=$DOMAIN" >> .env.web
echo "VITE_API_URL=https://$DOMAIN/api" >> .env.web
echo "VITE_DEV_GIFBOX_URL=https://$DOMAIN/gifbox" >> .env.web

# client config
echo -n "{\"api\":\"https://$DOMAIN/api\"}" > stoat.json

# hostnames
echo "# All secrets are stored in secrets.env" > Revolt.toml
echo "# Any configuration added to this file will be overwritten by generate_config on run; however," >> Revolt.toml
echo "# the script will back up your old configuration so you can copy over your old configuration" >> Revolt.toml
echo "# values if needed." >> Revolt.toml
echo "[hosts]" >> Revolt.toml
echo "app = \"https://$DOMAIN\"" >> Revolt.toml
echo "api = \"https://$DOMAIN/api\"" >> Revolt.toml
echo "events = \"wss://$DOMAIN/ws\"" >> Revolt.toml
echo "autumn = \"https://$DOMAIN/autumn\"" >> Revolt.toml
# The API calls January inside the stack; browsers use the public path.
echo "january = \"http://january:14705\"" >> Revolt.toml
echo "january_public = \"https://$DOMAIN/january\"" >> Revolt.toml
echo "gifbox = \"https://$DOMAIN/gifbox\"" >> Revolt.toml

# livekit hostname
echo "" >> Revolt.toml
echo "[hosts.livekit]" >> Revolt.toml
echo "worldwide = \"wss://$DOMAIN/livekit\"" >> Revolt.toml

# livekit yml (created private first: it receives the LiveKit and Valkey secrets)
private_file livekit.yml
echo "rtc:" > livekit.yml
echo "  use_external_ip: true" >> livekit.yml
echo "  port_range_start: 50000" >> livekit.yml
echo "  port_range_end: 50100" >> livekit.yml
echo "  tcp_port: 7881" >> livekit.yml
echo "" >> livekit.yml
echo "redis:" >> livekit.yml
echo "  address: redis:6379" >> livekit.yml
echo "  password: $VALKEY_PASSWORD" >> livekit.yml
echo "" >> livekit.yml
echo "turn:" >> livekit.yml
echo "  enabled: false" >> livekit.yml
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

echo "If you would like to enable the gif picker, please see the Guides section of the Readme"

if [[ $IS_OVERWRITING -eq 1 ]]; then
    echo "Overwrote existing config. If any custom configuration was present in old Revolt.toml, you may now copy it over from Revolt.toml.old."
fi