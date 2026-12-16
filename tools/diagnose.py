"""Summarise MiniXS and optional kernel logs locally, without printing raw lines."""
import argparse
import collections
import re

parser = argparse.ArgumentParser()
parser.add_argument('logs', nargs='+', type=argparse.FileType('r', errors='replace'))
counts = collections.Counter()
longest = 0.0
for log in parser.parse_args().logs:
    for line in log:
        xid = re.search(r'\bXid (?:\([^)]*\): )?(\d+)\b', line)
        if xid:
            counts['Xid ' + xid[1]] += 1
        for pattern in (r'MXS-\d+', r'CardWait|LineWait|PipelineMake', r'no frame begun for \d+ s'):
            hit = re.search(pattern, line)
            if hit:
                counts[hit[0]] += 1
        hit = re.search(r'times between presents.*?longest (\d+(?:\.\d+)?);', line)
        if hit:
            longest = max(longest, float(hit[1]))
print('Longest interval (ms):', longest or 'unknown')
for key, count in counts.most_common():
    print(key, count)
