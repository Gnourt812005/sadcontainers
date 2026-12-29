#!/usr/bin/env bash
# SPOILER: paginate the inventory and apply retention using dates in valid keys.
set -euo pipefail
podman exec -i "${LAB_PROJECT}_inventory_1" python3 - <<'PY'
import datetime, re
import botocore.session

s3 = botocore.session.get_session().create_client('s3', endpoint_url='http://archive:9000', region_name='us-east-1')
objects = []
for page in s3.get_paginator('list_objects_v2').paginate(Bucket='records', Prefix='exports/'):
    objects.extend(page.get('Contents', []))
for obj in objects:
    key = obj['Key']
    match = re.match(r'^exports/(\d{4})/(\d{2})/(\d{2})/', key)
    if not match: continue
    try: date = datetime.date(*(int(x) for x in match.groups()))
    except ValueError: continue
    if date < datetime.date(2021, 4, 1):
        s3.delete_object(Bucket='records', Key=key)
    elif date < datetime.date(2024, 4, 1):
        s3.copy_object(Bucket='records', Key=key, CopySource={'Bucket': 'records', 'Key': key}, StorageClass='GLACIER', MetadataDirective='COPY')
PY
