# go-metrics-mux-registry-split: an unhealthy metrics target

**Level:** Medium · **Time:** 30m · **Tags:** golang, languages, observability, prometheus

The parcel API answers requests, but its local Prometheus target is unhealthy. The application source is in `/srv/parcel-api`; Prometheus listens on port 9090 and the API on port 8865.

**Task:** restore monitoring so Prometheus reports the target up and observes the API request counter increasing when `/api/parcel` is called. Rebuild and restart the application. Dependencies are installed locally; build from `/srv/parcel-api` with `sudo env GO111MODULE=off GOPATH=/usr/share/gocode go build -o parcel-api main.go`.

Check: `make lab-check NAME=go-metrics-mux-registry-split` (from the repo root, on your host).
