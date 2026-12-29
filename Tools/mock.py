"""Optional macOS LAN simulator. Publishes synthetic data only."""
import json
import math
import socketserver
import subprocess
import time


def frame(t):
    return (json.dumps({
        "v": 1,
        "celsius": round(22 + math.sin(t / 15), 2),
        "humidity": round(50 + 6 * math.cos(t / 25), 2),
    }) + "\n").encode("ascii")


class Sensor(socketserver.BaseRequestHandler):
    def handle(self):
        self.request.settimeout(1)
        self.request.sendall(frame(time.monotonic()))


if __name__ == "__main__":
    with socketserver.TCPServer(("0.0.0.0", 0), Sensor) as server:
        port = str(server.server_address[1])
        with subprocess.Popen(["dns-sd", "-R", "Room Demo", "_roomclimate._tcp",
                               "local.", port]) as registration:
            try:
                print("Serving synthetic readings on TCP " + port + ". Ctrl-C to stop.")
                server.serve_forever()
            except KeyboardInterrupt:
                pass
            finally:
                registration.terminate()
