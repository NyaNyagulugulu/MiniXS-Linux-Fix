"""Validate a local v1 torrent and emit a build-only manifest."""
import hashlib
import json
from pathlib import Path
import sys


def manifest(data):
    pos = 0

    def parse(depth=0):
        nonlocal pos
        if depth > 32:
            raise ValueError('too deep')
        kind = data[pos:pos+1]
        if kind in (b'd', b'l'):
            obj = {} if kind == b'd' else []
            pos += 1
            while data[pos:pos+1] != b'e':
                val = parse(depth+1)
                if kind == b'd':
                    if not isinstance(val, bytes) or val in obj:
                        raise ValueError('bad key')
                    obj[val] = parse(depth+1)
                else:
                    obj.append(val)
            pos += 1
            return obj
        if kind == b'i':
            end = data.index(b'e', pos)
            val = int(data[pos+1:end])
            pos = end + 1
            return val
        colon = data.index(b':', pos)
        size = int(data[pos:colon])
        if size < 0 or colon + 1 + size > len(data):
            raise ValueError('invalid length')
        pos = colon + 1 + size
        return data[colon+1:pos]

    def part(s):
        name = s.decode('utf8')
        if name.startswith('.') or any(ord(c) < 32 for c in name) or name in ('', '.', '..') or any(c in name for c in '/\\\0'):
            raise ValueError('unsafe path')
        return name

    info = parse()[b'info']
    if pos != len(data) or info.get(b'private') or b'name.utf-8' in info:
        raise ValueError('unsupported or private torrent')
    files = {}
    single = b'files' not in info
    if single:
        files[''] = info[b'length']
    for entry in info.get(b'files', []):
        path = '/'.join(map(part, entry[b'path']))
        if not path or path in files or b'path.utf-8' in entry or b'symlink path' in entry or entry[b'length'] < 0:
            raise ValueError('invalid file')
        files[path] = entry[b'length']
    total = sum(files.values())
    piece = info[b'piece length']
    if total <= 0 or piece <= 0 or len(info[b'pieces']) != 20*((total+piece-1)//piece):
        raise ValueError('invalid torrent size')
    return dict(single=single, name=part(info[b'name']), total=total, files=files, key=hashlib.sha256(data).hexdigest())


if __name__ == '__main__':
    if sys.argv[1] == '--stdin':
        print(json.dumps(manifest(sys.stdin.buffer.read())))
        sys.exit(0)
    root = Path(sys.argv[1])
    meta = manifest((root/'embedded.torrent').read_bytes())
    (root/'meta.json').write_text(json.dumps(meta))
