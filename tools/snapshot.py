"""Copy a stopped game's saves or restore a snapshot to a NEW directory."""
import hashlib
import os
import shutil
import sys
from pathlib import Path


def manifest(root):
    result = {}
    for item in root.rglob('*'):
        if item.is_symlink() or not (item.is_dir() or item.is_file()):
            raise ValueError('Links and special files are not supported')
        if item.is_file():
            result[item.relative_to(root)] = hashlib.sha256(item.read_bytes()).digest()
    return result


if __name__ == '__main__':
    os.umask(0o077)
    if len(sys.argv) != 3:
        sys.exit('snapshot.py SOURCE NEW_DIRECTORY')
    src, dst = (Path(p).resolve() for p in sys.argv[1:])
    if not src.is_dir() or dst.exists() or src in dst.parents:
        sys.exit('Expected source directory and a new destination outside it')
    before = manifest(src)
    if not before:
        sys.exit('Empty source')
    shutil.copytree(src, dst, symlinks=True)
    if before != manifest(dst) or before != manifest(src):
        sys.exit('Incomplete snapshot or changed source; do not use this copy')
    print('SHA-256 verified files:', len(before))
