#!/bin/bash

set -e

APP_DIR="/laravel/app"

. "$HOME/.config/laravel-cli/env.sh"

echo "$PATH"

# Initialize the application if missing
if [ ! -d "$APP_DIR" ]; then
    echo "Initializing Laravel Rust application..."

    cd "$(dirname "$APP_DIR")"
    if [ -f /opt/laravel-template/Cargo.toml ]; then
        # Use the snapshot packaged in this image rather than downloading the
        # latest skeleton when an older Docker tag is started.
        STAGING_DIR="$(mktemp -d /laravel/.app-XXXXXX)"
        trap 'rm -rf -- "$STAGING_DIR"' EXIT
        cp -a /opt/laravel-template/. "$STAGING_DIR/"

        (
            cd "$STAGING_DIR"
            umask 077
            cp .env.example .env
            # Never reuse an application key baked into a public image.
            KEY="${APP_KEY:-base64:$(openssl rand -base64 32)}"
            sed -i '/^APP_KEY=/d' .env
            printf '\nAPP_KEY=%s\n' "$KEY" >> .env
            if [ -f package-lock.json ]; then
                npm ci
            else
                npm install
            fi
        )
        mv "$STAGING_DIR" "$APP_DIR"
        trap - EXIT
    else
        laravel new --rust app
    fi
else
    echo "Existing Laravel application detected."
fi

# Switch to the application directory
cd "$APP_DIR"

# Make locally installed npm binaries available
export PATH="$APP_DIR/node_modules/.bin:$PATH"

# Ensure npm dependencies are installed and compatible
if [ -f package.json ]; then
    NEEDS_INSTALL=0

    if [ ! -x node_modules/.bin/concurrently ]; then
        NEEDS_INSTALL=1
    elif [ -d node_modules/vite-plus ]; then
        if ! node -e "require('./node_modules/vite-plus/binding/index.cjs')" >/dev/null 2>&1; then
            echo "Incompatible or missing Vite Plus native bindings."
            NEEDS_INSTALL=1
        fi
    fi

    if [ "$NEEDS_INSTALL" -eq 1 ]; then
        echo "Installing npm dependencies for $(node -p 'process.platform + \"-\" + process.arch')..."

        if [ -f package-lock.json ]; then
            npm ci --include=dev --include=optional
        else
            npm install --include=dev --include=optional
        fi
    fi
fi

# Configure Vite for Docker
VITE_CONFIG="$APP_DIR/vite.config.ts"

if [ -f "$VITE_CONFIG" ]; then
    echo "Checking Vite configuration..."

    sed -i '/^[[:space:]]*server: {/ {
        n
        s/^\([[:space:]]*\)host: '\''localhost'\'',\s*$/\1host: '\''0.0.0.0'\'',\n\1hmr: {\n\1    host: '\''localhost'\'',\n\1    clientPort: 5173,\n\1},/
    }' "$VITE_CONFIG"
fi

# Execute the supplied command or start Laravel
if [ "$#" -eq 0 ] || [ "$1" = "laravel" ]; then

    # Configure Laravel
    export SERVER_HOST=0.0.0.0

    # Check database and apply pending migrations
    echo "Checking database migrations..."
    laravel migrate --force

    # Start development server
    echo "Starting Laravel development server..."
    exec laravel dev
else
    echo "Executing: $*"
    exec "$@"
fi
