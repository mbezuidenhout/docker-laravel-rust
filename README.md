# Laravel for Rust Docker Image

A Docker-based development environment for [Laravel Rust](https://github.com/laravel/rust). The image provides the Rust toolchain, Node.js and the official Laravel CLI, allowing you to initialise and run a Laravel Rust application without installing the development toolchain on your host.

## Features

- Official Rust base image (`rust:1-trixie`, Debian Trixie).
- Node.js 24 and npm for frontend development.
- Official Laravel CLI installed during the image build.
- Automatic creation of a Laravel Rust application on first startup.
- Automatic database migrations before starting the development server.
- Vite configuration for Docker-based frontend development and hot module replacement (HMR).
- Application processes run as a non-root user (`appuser`, UID/GID 1000).
- Support for persistent application storage and Cargo dependency caching.

## Quick start

The examples use `bezuidenhout/laravel-rust:latest` as a placeholder. Replace it with the published Docker Hub image name.

### Docker Compose

Create a `compose.yml` file with the following configuration. PostgreSQL and Valkey run as separate services; they are not bundled into the application image.

```yaml
services:
  app:
    image: bezuidenhout/laravel-rust:latest
    ports:
      - "127.0.0.1:8000:8000"
      - "127.0.0.1:5173:5173"
    environment:
      APP_ENV: local
      APP_DEBUG: "true"
      APP_KEY: ${APP_KEY:?Set APP_KEY in .env}
      APP_URL: http://localhost:8000
      DATABASE_URL: postgres://laravel:development-password@db:5432/laravel
      REDIS_URL: redis://cache:6379
      SERVER_HOST: 0.0.0.0
      SERVER_PORT: 8000
    volumes:
      - laravel-data:/laravel
      - cargo-registry:/usr/local/cargo/registry
    depends_on:
      db:
        condition: service_healthy
      cache:
        condition: service_started

  db:
    image: postgres:17-alpine
    environment:
      POSTGRES_USER: laravel
      POSTGRES_PASSWORD: development-password
      POSTGRES_DB: laravel
    volumes:
      - pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U laravel -d laravel"]
      interval: 5s
      timeout: 5s
      retries: 5

  cache:
    image: valkey/valkey:8-alpine

volumes:
  laravel-data:
  cargo-registry:
  pgdata:
```

Generate a unique application key in a new Compose project directory:

```bash
printf 'APP_KEY=base64:%s\n' "$(openssl rand -base64 32)" > .env
```

Keep this key consistent across container restarts and do not commit it to source control. The database password above is an example for local development only.

Start the environment:

```bash
docker compose up -d
docker compose logs -f app
```

Once initialisation and compilation have completed, open <http://localhost:8000> in your browser.

The first startup may take several minutes while dependencies are downloaded and the Rust application is compiled. Internet access is required for initialisation and dependency downloads.

### Mounting a local project directory

For direct access to source files from your host editor, replace the `laravel-data:/laravel` volume mapping with:

```yaml
- ./data/laravel:/laravel
```

Ensure the mounted directory is writable by the container user (UID/GID 1000). The Laravel application will be created in `./data/laravel/app` if the `app` directory does not already exist. To reuse an existing application, place its complete source tree in that directory before starting the container.

## Startup behaviour

The entrypoint performs the following steps:

1. Loads the Laravel CLI environment.
2. Creates `/laravel/app` by running `laravel new --rust app` if the application directory does not exist.
3. Changes the working directory to `/laravel/app`.
4. Adjusts the generated Vite configuration, where its expected localhost configuration is present, to listen on all container interfaces and use localhost for browser HMR connections.
5. For the default command, sets `SERVER_HOST=0.0.0.0`, runs `laravel migrate --force`, and starts `laravel dev`.

The development command starts the application server, queue worker and Vite development server. A failed initialisation or migration stops startup. An existing application directory is not recreated; it must contain a working project.

Custom commands other than those beginning with `laravel` are executed in the application directory after the initialisation and Vite configuration steps. Use `docker compose exec` for running individual Laravel CLI commands in an already running container.

## Configuration

| Environment variable | Example | Description |
| --- | --- | --- |
| `APP_ENV` | `local` | Application environment. |
| `APP_DEBUG` | `true` | Enables detailed debugging during development. |
| `APP_KEY` | `base64:...` | Unique application encryption key. |
| `APP_URL` | `http://localhost:8000` | Browser-facing application URL. |
| `SERVER_HOST` | `0.0.0.0` | Listening address; set by the default startup script. |
| `SERVER_PORT` | `8000` | Application HTTP port. |
| `DATABASE_URL` | `postgres://user:password@db:5432/laravel` | PostgreSQL connection URL. |
| `REDIS_URL` | `redis://cache:6379` | Redis-compatible service connection URL. |

### Exposed ports

| Port | Service |
| --- | --- |
| `8000/tcp` | Laravel Rust HTTP development server. |
| `5173/tcp` | Vite development server and HMR. |

### Persistent directories

| Container path | Purpose |
| --- | --- |
| `/laravel` | Application source and generated project files. |
| `/laravel/app` | Laravel Rust project root. |
| `/usr/local/cargo/registry` | Cargo registry dependency cache. |

## Development commands

Run these commands from the directory containing `compose.yml`:

```bash
# Open a shell
docker compose exec -w /laravel/app app bash

# Apply database migrations
docker compose exec -w /laravel/app app cargo run -- migrate

# Run Rust tests
docker compose exec -w /laravel/app app cargo test

# Check frontend code
docker compose exec -w /laravel/app app npm run check

# Build frontend assets
docker compose exec -w /laravel/app app npm run build
```

## HTTPS and reverse proxies

The image currently serves HTTP. Native TLS termination is not configured in the Dockerfile or entrypoint. To access the development environment over HTTPS, place a reverse proxy such as Nginx or Caddy in front of the application and Vite servers.

- Configure the proxy with a trusted TLS certificate.
- Set `APP_URL` to the external HTTPS URL.
- Configure Laravel Rust to trust only the appropriate reverse proxies and their forwarded headers.
- Configure Vite with its external HTTPS origin and secure WebSocket (`wss`) HMR settings. The default Vite configuration targets `localhost:5173`.
- Avoid directly exposing the upstream development ports when using a reverse proxy.

## Building locally

From the directory containing `Dockerfile` and `entrypoint.sh`:

```bash
docker build -t laravel-rust:local .
```

To use the local image, set `image: laravel-rust:local` in the Compose application service instead of the Docker Hub image name.

The base image can be overridden at build time using `RUST_IMAGE`:

```bash
docker build --build-arg RUST_IMAGE=rust:1-trixie -t laravel-rust:local .
```

Alternative base images should be compatible with the Debian package installation steps in the Dockerfile. Rust, Node.js and Laravel CLI versions may change between builds because the base tag and installers are not fully pinned.

## Development use only

This image is intended for local development. It runs `laravel dev`, enables live development tooling and automatically applies migrations. For production, use a separately configured deployment with a compiled Rust application, built frontend assets, appropriate secrets management, disabled debug mode and a production HTTP/TLS configuration.

## Maintainer

Marius Bezuidenhout

## Resources

- [Laravel Rust](https://github.com/laravel/rust)
- [Official Rust Docker image](https://hub.docker.com/_/rust)
- [Docker Compose documentation](https://docs.docker.com/compose/)
