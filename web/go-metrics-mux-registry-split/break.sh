#!/usr/bin/env bash
# SPOILER: the server's mux and the metrics handler's registry are both split.
set -euo pipefail
# The package enables its own server on 9090 at boot. This lab owns that port
# through a separate unit and configuration, so stop the packaged instance.
systemctl disable --now prometheus.service >/dev/null
mkdir -p /srv/parcel-api /var/lib/parcel-prometheus
cat > /srv/parcel-api/main.go <<'GO'
package main

import (
    "fmt"
    "net/http"

    "github.com/prometheus/client_golang/prometheus"
    "github.com/prometheus/client_golang/prometheus/promhttp"
)

func main() {
    registry := prometheus.NewRegistry()
    requests := prometheus.NewCounter(prometheus.CounterOpts{
        Name: "parcel_api_requests_total",
        Help: "Successful parcel API requests.",
    })
    registry.MustRegister(requests)

    mux := http.NewServeMux()
    mux.HandleFunc("/api/parcel", func(w http.ResponseWriter, r *http.Request) {
        requests.Inc()
        fmt.Fprintln(w, "parcel ready")
    })
    http.Handle("/metrics", promhttp.Handler())
    http.ListenAndServe("127.0.0.1:8865", mux)
}
GO
cat > /srv/parcel-api/prometheus.yml <<'YAML'
global:
  scrape_interval: 1s
  scrape_timeout: 1s
scrape_configs:
  - job_name: parcel-api
    static_configs:
      - targets: ['127.0.0.1:8865']
YAML
cat > /etc/systemd/system/parcel-api.service <<'UNIT'
[Unit]
Description=Parcel API
After=network.target

[Service]
WorkingDirectory=/srv/parcel-api
ExecStart=/srv/parcel-api/parcel-api
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/parcel-prometheus.service <<'UNIT'
[Unit]
Description=Parcel monitoring
After=network.target

[Service]
ExecStart=/usr/bin/prometheus --config.file=/srv/parcel-api/prometheus.yml --storage.tsdb.path=/var/lib/parcel-prometheus --web.listen-address=127.0.0.1:9090
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
cd /srv/parcel-api
GO111MODULE=off GOPATH=/usr/share/gocode go build -o parcel-api main.go
systemctl daemon-reload
systemctl enable --now parcel-api.service parcel-prometheus.service >/dev/null
