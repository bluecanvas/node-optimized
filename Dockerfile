# Node.js with V8 pointer compression for Alpine
# Usage: docker build --build-arg NODE_VERSION=v26.13.1 -o out .
ARG NODE_VERSION=v26.13.1
# Rust is needed from Node 26 on: V8's Temporal support is built from Rust
# crates. Same pin as platformatic/node-caged, whose recipe this follows.
ARG RUST_VERSION=1.88.0

FROM alpine:3.21 AS builder
ARG NODE_VERSION
ARG RUST_VERSION

ENV RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    PATH=/usr/local/cargo/bin:$PATH

RUN apk add --no-cache \
    build-base git python3 curl ca-certificates linux-headers openssl-dev ccache bash procps

RUN set -eux; \
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
        | sh -s -- -y --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}"; \
    rustc --version; \
    cargo --version

WORKDIR /build
RUN git clone --depth 1 --branch ${NODE_VERSION} https://github.com/nodejs/node.git .

# Temporal only exists as a configure option from Node 26; older releases
# (24.x) are still buildable with this file, without it.
RUN set -eux; \
    flags="--experimental-enable-pointer-compression"; \
    if ./configure --help | grep -q -- '--v8-enable-temporal-support'; then \
        flags="$flags --v8-enable-temporal-support"; \
    fi; \
    ./configure $flags --prefix=/usr/local

RUN make -j$(nproc)
RUN make install DESTDIR=/out

# Output stage - just the install directory
FROM scratch AS export
COPY --from=builder /out /
