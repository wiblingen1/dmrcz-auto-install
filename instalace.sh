#!/bin/bash

echo "=== Instalace kompletniho D-APRS baliku ==="

# 1) Adresarova struktura
mkdir -p /opt/D-APRS/dashboard
mkdir -p /opt/D-APRS/data
mkdir -p /opt/D-APRS/core

# 2) Zavislosti
apt update
apt install -y python3 python3-pip git
pip3 install flask requests

# 3) Dashboard backend
cat << 'EOF' > /opt/D-APRS/dashboard/server.py
#!/usr/bin/python3
from flask import Flask, send_from_directory
import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, '..', 'data')

app = Flask(__name__, static_folder=BASE_DIR)

@app.route('/')
def index():
    return send_from_directory(BASE_DIR, 'index.html')

@app.route('/js/<path:path>')
def js(path):
    return send_from_directory(os.path.join(BASE_DIR, 'js'), path)

@app.route('/css/<path:path>')
def css(path):
    return send_from_directory(os.path.join(BASE_DIR, 'css'), path)

@app.route('/data/<path:path>')
def data(path):
    return send_from_directory(DATA_DIR, path)

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8080)
EOF

chmod +x /opt/D-APRS/dashboard/server.py

# 4) Minimalni D-APRS core (GPS → JSON)
cat << 'EOF' > /opt/D-APRS/core/daprs-core.py
#!/usr/bin/python3
import json, time, os

DATA_DIR = "/opt/D-APRS/data"
GPS_FILE = os.path.join(DATA_DIR, "gps.json")

def append_record(rec):
    os.makedirs(DATA_DIR, exist_ok=True)
    data = []
    if os.path.exists(GPS_FILE):
        try:
            with open(GPS_FILE, "r") as f:
                data = json.load(f)
        except:
            data = []
    data.append(rec)
    with open(GPS_FILE, "w") as f:
        json.dump(data, f)

while True:
    # DEMO DATA – nahradime pozdeji realnym GPS/DMR vstupem
    rec = {
        "callsign": "NOCALL-1",
        "lat": 50.05,
        "lon": 14.45,
        "time": int(time.time())
    }
    append_record(rec)
    time.sleep(10)
EOF

chmod +x /opt/D-APRS/core/daprs-core.py

# 5) Systemd – dashboard
cat << 'EOF' > /etc/systemd/system/daprs-board.service
[Unit]
Description=D-APRS Dashboard
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/D-APRS/dashboard
ExecStart=/usr/bin/python3 /opt/D-APRS/dashboard/server.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

# 6) Systemd – core
cat << 'EOF' > /etc/systemd/system/daprs-core.service
[Unit]
Description=D-APRS Core
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/D-APRS/core
ExecStart=/usr/bin/python3 /opt/D-APRS/core/daprs-core.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

# 7) Aktivace sluzeb
systemctl daemon-reload
systemctl enable daprs-board
systemctl enable daprs-core
systemctl start daprs-board
systemctl start daprs-core

echo "=== Instalace dokoncena ==="
echo "Dashboard bezi na http://IP:8080"
echo "D-APRS core bezi a generuje data do /opt/D-APRS/data/gps.json"
