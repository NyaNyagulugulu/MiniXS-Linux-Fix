"""Reassemble an explicitly pinned public seed or verify it inside an AppImage."""
import base64
import hashlib
import os
from pathlib import Path
import sys
from metadata import manifest

EXPECTED = 'f239d041cea5da7e7e7d34d8ed69e4a15bd9bd6aee7bf9c7bf10873971db5aa3'


def validate(data):
    if hashlib.sha256(data).hexdigest() != EXPECTED:
        raise SystemExit('Release seed is missing or does not match the approved SHA-256')
    meta = manifest(data)
    print('Verified seed:', len(meta['files']), 'files,', meta['total'], 'bytes')


if __name__ == '__main__':
    path = Path(sys.argv[1])
    if len(sys.argv) == 2:
        parts = [os.environ[f'HUB_SEED_{i}'] for i in range(1, 10)]
        data = base64.b64decode(''.join(parts), validate=True)
        validate(data)
        path.write_bytes(data)
        path.chmod(0o600)
    else:
        data = path.read_bytes()
        validate(data)
        if data not in Path(sys.argv[2]).read_bytes():
            raise SystemExit('Refusing release: embedded torrent not found in packaged executable')
