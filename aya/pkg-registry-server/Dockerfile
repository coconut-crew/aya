# build from the repository root so the workspace lockfile is used:
#   docker build -f aya/pkg-registry-server/Dockerfile -t aya-pkg-registry .
FROM rust:slim-bookworm AS builder

WORKDIR /usr/src/aya

RUN apt-get update && apt-get install -y --no-install-recommends pkg-config libssl-dev && rm -rf /var/lib/apt/lists/*

COPY Cargo.toml Cargo.lock ./
COPY aya/pkg-registry-server/Cargo.toml aya/pkg-registry-server/Cargo.toml
COPY aya/pkg-registry-server/src aya/pkg-registry-server/src

RUN cargo build --release --locked -p ayapkg-registry-server

FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates libssl3 && rm -rf /var/lib/apt/lists/*

COPY --from=builder /usr/src/aya/target/release/ayapkg-registry-server /usr/local/bin/ayapkg-registry-server

ENV ROCKET_ADDRESS=0.0.0.0 ROCKET_PORT=8000
EXPOSE 8000

CMD ["ayapkg-registry-server"]
