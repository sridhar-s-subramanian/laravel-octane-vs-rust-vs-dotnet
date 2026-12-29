# syntax=docker/dockerfile:1
FROM rust:1.100-slim-trixie AS build
WORKDIR /src
RUN --mount=type=secret,id=ca,required=false \
    if [ -f /run/secrets/ca ]; then cp /run/secrets/ca /usr/local/share/ca-certificates/extra.crt && update-ca-certificates >/dev/null; fi
COPY . .
RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/src/target \
    cargo build --release --locked && cp target/release/bookings-laravel-rust /app

FROM debian:trixie-slim
RUN useradd -r -u 10001 app
COPY --from=build /app /usr/local/bin/app
USER app
ENV APP_ENV=production APP_DEBUG=false SERVER_HOST=0.0.0.0 SERVER_PORT=8000
EXPOSE 8000
ENTRYPOINT ["/usr/local/bin/app"]
CMD ["serve"]
