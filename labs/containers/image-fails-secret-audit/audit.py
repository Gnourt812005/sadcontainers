import base64
import gzip
import io
import sys
import tarfile

secret = open('/state/mirror-token', 'rb').read().strip()
needles = (secret, base64.b64encode(secret))


def contains(data):
    return any(value in data for value in needles)


try:
    with tarfile.open(fileobj=sys.stdin.buffer, mode='r|*') as archive:
        for entry in archive:
            if not entry.isfile():
                continue
            data = archive.extractfile(entry).read()
            if contains(data):
                raise ValueError
            if data.startswith(b'\x1f\x8b') and contains(gzip.decompress(data)):
                raise ValueError
except (ValueError, OSError, tarfile.TarError, EOFError):
    print('FAIL: token found in image')
    sys.exit(1)
print('PASS')
