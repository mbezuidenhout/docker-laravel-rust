#!/bin/bash

set -e

APP_DIR="/laravel/app"

. "$HOME/.config/laravel-cli/env.sh"

echo "$PATH"

# Initialize the application if missing
if [ ! -d "$APP_DIR" ]; then
    echo "Initializing Laravel Rust application..."

    cd "$(dirname "$APP_DIR")"
    laravel new --rust app
else
    echo "Existing Laravel application detected."
fi

# Switch to the application directory
cd "$APP_DIR"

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
