#!/usr/bin/env bash
# SPOILER: creates a Go service with connection-local timeout and transaction lifetime faults.
set -euo pipefail
mkdir -p /opt/reservations /var/lib/reservations
cat > /opt/reservations/main.go <<'GO'
package main

import (
    "database/sql"
    "fmt"
    "log"
    "net/http"
    "os"
    "time"

    _ "github.com/mattn/go-sqlite3"
)

var db *sql.DB

func main() {
    var err error
    db, err = sql.Open("sqlite3", "/var/lib/reservations/bookings.db?_busy_timeout=0")
    if err != nil { log.Fatal(err) }
    db.SetMaxOpenConns(16)
    if _, err = db.Exec("PRAGMA busy_timeout = 5000"); err != nil { log.Fatal(err) }
    if _, err = db.Exec(`CREATE TABLE IF NOT EXISTS reservations (id INTEGER PRIMARY KEY, token TEXT NOT NULL UNIQUE);
        CREATE TABLE IF NOT EXISTS report_state (id INTEGER PRIMARY KEY, runs INTEGER NOT NULL);
        INSERT OR IGNORE INTO report_state VALUES (1, 0);
        INSERT OR IGNORE INTO reservations (token) VALUES ('initial-reservation');`); err != nil { log.Fatal(err) }
    http.HandleFunc("/reserve", reserve)
    http.HandleFunc("/report", report)
    http.HandleFunc("/report/tick", tick)
    log.Fatal(http.ListenAndServe("127.0.0.1:8539", nil))
}

func reserve(w http.ResponseWriter, r *http.Request) {
    if r.Method != http.MethodPost || r.FormValue("token") == "" { http.Error(w, "token required", 400); return }
    tx, err := db.Begin()
    if err != nil { http.Error(w, err.Error(), 500); return }
    defer tx.Rollback()
    if _, err = tx.Exec("INSERT INTO reservations(token) VALUES (?)", r.FormValue("token")); err != nil { http.Error(w, err.Error(), 503); return }
    time.Sleep(15 * time.Millisecond)
    if err = tx.Commit(); err != nil { http.Error(w, err.Error(), 503); return }
    fmt.Fprintln(w, "reserved")
}

func tick(w http.ResponseWriter, r *http.Request) {
    if _, err := db.Exec("UPDATE report_state SET runs = runs + 1 WHERE id = 1"); err != nil { http.Error(w, err.Error(), 503); return }
    fmt.Fprintln(w, "ok")
}

func report(w http.ResponseWriter, r *http.Request) {
    tx, err := db.Begin()
    if err != nil { http.Error(w, err.Error(), 500); return }
    defer tx.Rollback()
    if _, err = tx.Exec("UPDATE report_state SET runs = runs + 1 WHERE id = 1"); err != nil { http.Error(w, err.Error(), 503); return }
    // Refresh the report counter through the local reporting endpoint.
    resp, err := (&http.Client{Timeout: 3 * time.Second}).Get("http://127.0.0.1:8539/report/tick")
    if err != nil { http.Error(w, err.Error(), 503); return }
    resp.Body.Close()
    if resp.StatusCode != http.StatusOK { http.Error(w, "report refresh failed", 503); return }
    if err = tx.Commit(); err != nil { http.Error(w, err.Error(), 503); return }
    var n int
    if err = db.QueryRow("SELECT count(*) FROM reservations").Scan(&n); err != nil { http.Error(w, err.Error(), 500); return }
    fmt.Fprintf(w, "reservations: %d\n", n)
}

func init() { log.SetOutput(os.Stderr) }
GO
cat > /opt/reservations/build <<'EOF_BUILD'
#!/usr/bin/env bash
set -euo pipefail
cd /opt/reservations
GO111MODULE=off GOPATH=/usr/share/gocode CGO_ENABLED=1 go build -o /opt/reservations/reservations main.go
EOF_BUILD
chmod 755 /opt/reservations/build
/opt/reservations/build
cat > /etc/systemd/system/reservations.service <<'UNIT'
[Unit]
Description=Reservation service
After=network.target

[Service]
ExecStart=/opt/reservations/reservations
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now reservations.service
