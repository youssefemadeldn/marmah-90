#!/usr/bin/env python3
"""Verify actual WebP bytes fetched from the Marmah 90 staging avatar bucket."""
import argparse
import re
import struct
import sys
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

MAX_BYTES = 120_000
STAGING_BUCKET = 'pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev'


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, msg, headers, newurl):
        return None


def fetch(url):
    parts = urlsplit(url)
    if (parts.scheme, parts.netloc) != ('https', STAGING_BUCKET) or parts.query or parts.fragment or not re.fullmatch(r'/users/[0-9a-f]{32}-avatar-[0-9a-f]{16}\.webp', parts.path):
        raise ValueError('object URL is not a staged avatar in the approved bucket')
    with build_opener(NoRedirect).open(Request(url, headers={'User-Agent': 'Marmah90-Staging-Media-Check/1.0'}), timeout=20) as response:
        content_type = response.headers.get_content_type()
        if content_type != 'image/webp':
            raise ValueError(f'expected image/webp from the bucket, got {content_type}')
        data = response.read(MAX_BYTES)
    return data


def check(data):
    if len(data) >= MAX_BYTES:
        raise ValueError(f'object must be strictly under {MAX_BYTES} bytes')
    if len(data) < 12 or data[:4] != b'RIFF' or data[8:12] != b'WEBP':
        raise ValueError('object has no RIFF WebP header')
    if struct.unpack_from('<I', data, 4)[0] + 8 != len(data):
        raise ValueError('RIFF size does not match object size')
    canvas = image = None
    position = 12
    while position < len(data):
        if position + 8 > len(data):
            raise ValueError('incomplete WebP chunk header')
        kind = data[position:position + 4]
        size = struct.unpack_from('<I', data, position + 4)[0]
        start = position + 8
        end = start + size
        position = end + size % 2
        if position > len(data):
            raise ValueError('incomplete WebP chunk')
        part = data[start:end]
        if kind in (b'EXIF', b'XMP '):
            raise ValueError('WebP still contains EXIF or XMP metadata')
        if kind in (b'ANIM', b'ANMF'):
            raise ValueError('expected a single still image')
        if kind == b'VP8X' and len(part) == 10:
            if part[0] & 0x0e:
                raise ValueError('extended header declares EXIF, XMP or animation')
            canvas = (1 + int.from_bytes(part[4:7], 'little'), 1 + int.from_bytes(part[7:10], 'little'))
        elif kind == b'VP8 ' and len(part) >= 10 and part[3:6] == b'\x9d\x01\x2a':
            image = tuple(value & 0x3fff for value in struct.unpack_from('<HH', part, 6))
        elif kind == b'VP8L' and len(part) >= 5 and part[0] == 0x2f:
            packed = int.from_bytes(part[1:5], 'little')
            image = (1 + (packed & 0x3fff), 1 + ((packed >> 14) & 0x3fff))
    if image != (512, 512) or canvas not in (None, image):
        raise ValueError(f'expected 512x512 pixels, got image={image}, canvas={canvas}')
    return len(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    inputs = parser.add_mutually_exclusive_group(required=True)
    inputs.add_argument('--url')
    inputs.add_argument('--file', type=argparse.FileType('rb'))
    inputs.add_argument('--walk-log', nargs='+', type=argparse.FileType('r', encoding='utf-8', errors='replace'))
    args = parser.parse_args()
    try:
        if args.walk_log:
            urls = {
                url
                for log in args.walk_log
                for line in log
                for url in re.findall(r'== harness: G-MEDIA-11 committed avatar (https://[^\s]+)', line)
            }
            if len(urls) != 1:
                raise ValueError(f'expected one committed avatar URL in the walk evidence, found {len(urls)}')
            data = fetch(urls.pop())
        elif args.url:
            data = fetch(args.url)
        else:
            data = args.file.read(MAX_BYTES)
        length = check(data)
    except (OSError, ValueError) as exc:
        print(f'FAIL: {exc}', file=sys.stderr)
        return 1
    print(f'PASS: WebP, 512x512, {length} bytes (under {MAX_BYTES}), no EXIF or XMP')
    return 0


if __name__ == '__main__':
    sys.exit(main())
