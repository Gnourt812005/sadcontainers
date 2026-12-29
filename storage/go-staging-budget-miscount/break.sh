#!/usr/bin/env bash
# SPOILER: install the worker with a budget accounting error and a misplaced staging directory.
set -euo pipefail
mkdir -p /srv/exporter/input /srv/exports /var/tmp/exporter /etc/exporter /usr/local/libexec
# Deterministic, incompressible-sized fixtures make the budget meaningful.
head -c 120000 /dev/zero | tr '\0' 'A' > /srv/exporter/input/orders.txt
head -c 100000 /dev/zero | tr '\0' 'B' > /srv/exporter/input/customers.txt
(cd /srv/exporter/input && sha256sum customers.txt orders.txt) > /srv/exporter/manifest.sha256
cat > /srv/exporter/go.mod <<'GO'
module example.local/exporter

go 1.23
GO
cat > /srv/exporter/main.go <<'GO'
package main

import (
    "archive/tar"
    "fmt"
    "io"
    "os"
    "path/filepath"
    "strconv"
)

func run() error {
    input, stage, output := os.Getenv("INPUT_DIR"), os.Getenv("STAGING_DIR"), os.Getenv("OUTPUT_FILE")
    budget, err := strconv.ParseInt(os.Getenv("STAGING_BUDGET"), 10, 64)
    if err != nil || budget <= 0 { return fmt.Errorf("invalid staging budget") }
    entries, err := os.ReadDir(input)
    if err != nil { return err }
    var required int64 = 1024 // tar end blocks
    for _, entry := range entries {
        if !entry.Type().IsRegular() { continue }
        info, err := entry.Info(); if err != nil { return err }
        required += 512 + ((info.Size()+511)/512)*512
    }
    // Account for all data occupying the export workspace.
    var retained int64
    for _, entry := range entries {
        if entry.Type().IsRegular() {
            info, err := entry.Info(); if err != nil { return err }; retained += info.Size()
        }
    }
    if required + retained > budget { return fmt.Errorf("staging budget exceeded: need %d bytes, limit %d", required + retained, budget) }
    if err := os.MkdirAll(stage, 0755); err != nil { return err }
    tmp, err := os.CreateTemp(stage, "export-*.tar")
    if err != nil { return err }
    defer os.Remove(tmp.Name())
    tw := tar.NewWriter(tmp)
    for _, entry := range entries {
        if !entry.Type().IsRegular() { continue }
        path := filepath.Join(input, entry.Name())
        info, err := entry.Info(); if err != nil { return err }
        hdr, err := tar.FileInfoHeader(info, ""); if err != nil { return err }; hdr.Name = entry.Name()
        if err = tw.WriteHeader(hdr); err != nil { return err }
        f, err := os.Open(path); if err != nil { return err }
        _, err = io.Copy(tw, f); closeErr := f.Close()
        if err != nil { return err }; if closeErr != nil { return closeErr }
    }
    if err = tw.Close(); err != nil { return err }
    if err = tmp.Close(); err != nil { return err }
    return os.Rename(tmp.Name(), output)
}
func main() { if err := run(); err != nil { fmt.Fprintln(os.Stderr, err); os.Exit(1) } }
GO
cat > /etc/exporter/worker.env <<'ENV'
INPUT_DIR=/srv/exporter/input
STAGING_DIR=/srv/exporter/input
OUTPUT_FILE=/srv/exports/release.tar
STAGING_BUDGET=300000
ENV
cat > /etc/systemd/system/export-worker.service <<'UNIT'
[Unit]
Description=Release export worker

[Service]
Type=oneshot
EnvironmentFile=/etc/exporter/worker.env
WorkingDirectory=/srv/exporter
ExecStart=/usr/local/libexec/export-worker
UNIT
(cd /srv/exporter && go build -o /usr/local/libexec/export-worker .)
systemctl daemon-reload
systemctl start export-worker.service || true
