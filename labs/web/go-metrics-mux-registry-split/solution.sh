#!/usr/bin/env bash
# SPOILER: expose the private registry on the mux actually served by the API.
set -euo pipefail
cd /srv/parcel-api
sed -i 's@http.Handle("/metrics", promhttp.Handler())@mux.Handle("/metrics", promhttp.HandlerFor(registry, promhttp.HandlerOpts{}))@' main.go
GO111MODULE=off GOPATH=/usr/share/gocode go build -o parcel-api main.go
systemctl restart parcel-api.service
