"""Receptor de webhook do Alertmanager para o lab: imprime uma linha por alerta."""
import json
from http.server import BaseHTTPRequestHandler, HTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        for alert in payload["alerts"]:
            print(
                f'{alert["status"].upper():8} {alert["labels"]["alertname"]} '
                f'severity={alert["labels"].get("severity")} inicio={alert["startsAt"]} '
                f'fim={alert["endsAt"]}'
            )
        self.send_response(200)
        self.end_headers()

    def log_message(self, *args):
        pass


HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
