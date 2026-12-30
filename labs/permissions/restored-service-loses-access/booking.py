import re
from http.server import BaseHTTPRequestHandler, HTTPServer


class BookingHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.reply(200, b"Booking desk ready\n")

    def do_POST(self):
        size = int(self.headers.get("Content-Length", "0"))
        if not 0 < size <= 100:
            self.reply(400, b"Invalid booking\n")
            return
        row = self.rfile.read(size).strip()
        if not re.fullmatch(rb"[A-Za-z0-9-]+,[1-9][0-9]?", row):
            self.reply(400, b"Invalid booking\n")
            return
        try:
            with open("/srv/museum/bookings/ledger.csv", "ab") as ledger:
                ledger.write(row + b"\n")
        except OSError as error:
            self.log_error("Booking save failed: %s", error)
            self.reply(503, b"Booking unavailable\n")
            return
        self.reply(201, b"Saved\n")

    def reply(self, status, body):
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 8864), BookingHandler).serve_forever()
