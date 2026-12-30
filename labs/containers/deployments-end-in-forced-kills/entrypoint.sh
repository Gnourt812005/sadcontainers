#!/usr/bin/env bash
set -e
printf 'renderer ready\n' > /data/setup.log
python3 /srv/app.py
