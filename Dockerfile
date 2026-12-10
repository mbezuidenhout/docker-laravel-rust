ARG RUST_IMAGE=rust:1-trixie

FROM ${RUST_IMAGE}
LABEL maintainer="Marius Bezuidenhout <marius.bezuidenhout@gmail.com>"
ARG RUST_VERSION=
ARG LARAVEL_VERSION=
ARG LARAVEL_SKELETON_TAG=
LABEL io.github.mbezuidenhout.rust.version="${RUST_VERSION}" \
      io.github.mbezuidenhout.laravel.version="${LARAVEL_VERSION}" \
      io.github.mbezuidenhout.laravel.skeleton="${LARAVEL_SKELETON_TAG}"

RUN curl -fsSL https://deb.nodesource.com/setup_24.x | bash -

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        curl nodejs ca-certificates gnupg iproute2 openssl \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd -g 1000 appuser && \
    useradd -u 1000 -g appuser -m -s /bin/bash appuser

WORKDIR /laravel
RUN chown -R appuser:appuser /laravel

USER appuser

RUN bash -o pipefail -c 'curl -fsSL https://laravel.com/install.sh | sh'

USER root

COPY entrypoint.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/entrypoint.sh

RUN mkdir -p /usr/local/cargo/registry \
             /usr/local/cargo/git \
             /usr/local/cargo/build \
             /opt/laravel-template \
    && chown -R appuser:appuser /usr/local/cargo/registry /opt/laravel-template

USER appuser

# Versioned CI builds embed the matching skeleton and lock the framework
# dependency. Unversioned local builds retain the original CLI initialisation.
RUN bash -euo pipefail -c '\
    if [[ -n "$RUST_VERSION" ]]; then \
        rustc --version | grep -F "rustc $RUST_VERSION "; \
    fi; \
    if [[ -n "$LARAVEL_VERSION" || -n "$LARAVEL_SKELETON_TAG" ]]; then \
        [[ "$LARAVEL_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; \
        [[ "$LARAVEL_SKELETON_TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; \
        curl -fsSL --retry 3 "https://github.com/laravel/rust/archive/refs/tags/$LARAVEL_SKELETON_TAG.tar.gz" \
            | tar -xz --strip-components=1 -C /opt/laravel-template; \
        cd /opt/laravel-template; \
        sed -i -E "s/^(laravel-rust[[:space:]]*=[[:space:]]*\{[[:space:]]*version[[:space:]]*=[[:space:]]*\")[^\"]+(\")/\1=$LARAVEL_VERSION\2/" Cargo.toml; \
        grep -E "^laravel-rust[[:space:]]*=" Cargo.toml | grep -F "\"=$LARAVEL_VERSION\""; \
        cargo generate-lockfile; \
        cargo tree --locked -p laravel-rust --depth 0 | grep -Fx "laravel-rust v$LARAVEL_VERSION"; \
    fi'

ENTRYPOINT ["entrypoint.sh"]
CMD ["laravel"]

EXPOSE 5173 8000
