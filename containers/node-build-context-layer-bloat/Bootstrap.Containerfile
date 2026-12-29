# Prepare the offline image supply during the runner's initial build.
FROM localhost/labs-base:1 AS node-base
RUN apt-get update && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# Retain the executable, its transitive ELF dependencies and Debian's external
# JavaScript builtins. No package manager or build utilities enter this root.
RUN mkdir -p /runtime-root/usr/share /runtime-root/tmp \
    && chmod 1777 /runtime-root/tmp \
    && cp -L --parents /usr/bin/node /runtime-root \
    && ldd /usr/bin/node | awk '/=> \// {print $3} /^[[:space:]]*\// {print $1}' \
       | xargs -r -I '{}' cp -L --parents '{}' /runtime-root \
    && if [ ! -d /usr/share/nodejs ]; then mkdir -p /usr/share/nodejs; fi \
    && cp -a /usr/share/nodejs /runtime-root/usr/share/

FROM scratch AS runtime-base
COPY --from=node-base /runtime-root/ /
CMD ["/usr/bin/node", "-e", "setInterval(() => {}, 3600000)"]

FROM node-base AS build-base
RUN mkdir -p /opt/parcel-fixtures \
    && dd if=/dev/zero of=/opt/parcel-fixtures/integration-results.bin bs=1M count=208 status=none

FROM build-base AS initial
WORKDIR /srv/parcel
COPY . .
RUN cp -a production-deps/node_modules ./node_modules \
    && mkdir -p test-artifacts \
    && cp /opt/parcel-fixtures/integration-results.bin test-artifacts/
CMD ["node", "app/server.js"]
