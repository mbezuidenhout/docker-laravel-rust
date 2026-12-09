ARG RUST_IMAGE=rust:1-trixie

FROM ${RUST_IMAGE}
LABEL maintainer="Marius Bezuidenhout <marius.bezuidenhout@gmail.com>"

RUN curl -fsSL https://deb.nodesource.com/setup_24.x | bash -

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        curl nodejs ca-certificates gnupg iproute2 \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd -g 1000 appuser && \
    useradd -u 1000 -g appuser -m -s /bin/bash appuser

WORKDIR /laravel
RUN chown -R appuser:appuser /laravel

USER appuser

RUN curl -fsSL https://laravel.com/install.sh | sh

USER root

COPY entrypoint.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/entrypoint.sh

RUN mkdir -p /usr/local/cargo/registry \
             /usr/local/cargo/git \
             /usr/local/cargo/build \
    && chown -R appuser:appuser /usr/local/cargo/registry

USER appuser

ENTRYPOINT ["entrypoint.sh"]
CMD ["laravel"]

EXPOSE 5173 8000
