FROM node:24-bookworm-slim AS frontend
WORKDIR /app
COPY . .
RUN --mount=type=secret,id=build_ca,mode=0444 \
    if [ -s /run/secrets/build_ca ]; then export NODE_EXTRA_CA_CERTS=/run/secrets/build_ca; fi && \
    npm ci --no-audit --no-fund && npm run check && npm run build

FROM ruby:3.4-slim-bookworm
WORKDIR /app
COPY . .
# Mount the production web assets during assembly to avoid duplicating the
# bundle across layers on small hosts using Docker's VFS storage driver.
RUN --mount=type=bind,from=frontend,source=/app/public/ui,target=/assets \
    --mount=type=secret,id=build_ca,mode=0444 \
    sed -i 's|http://deb.debian.org|https://deb.debian.org|g' /etc/apt/sources.list.d/debian.sources && \
    ca=/etc/ssl/certs/ca-certificates.crt && \
    if [ -s /run/secrets/build_ca ]; then ca=/run/secrets/build_ca; export BUNDLE_SSL_CA_CERT="$ca" SSL_CERT_FILE="$ca"; fi && \
    apt-get -o Acquire::https::CAInfo="$ca" update && \
    apt-get -o Acquire::https::CAInfo="$ca" install -y --no-install-recommends build-essential libyaml-dev libpq-dev pkg-config libpq5 fonts-dejavu-core ca-certificates && \
    bundle install --jobs 4 && \
    apt-get purge -y --auto-remove build-essential libyaml-dev libpq-dev pkg-config && apt-get clean && \
    useradd --create-home investigator && mkdir -p public/ui log tmp storage && \
    cp -R /assets/. public/ui/ && chmod -R a+rX /app && chmod +x bin/* && \
    chown -R investigator:investigator log tmp storage
USER investigator
EXPOSE 3000
CMD ["bundle","exec","puma","-b","tcp://0.0.0.0:3000"]
