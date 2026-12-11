import argparse
import re
import sys
from pathlib import Path

VERSION = re.compile(r'^\d+\.\d+\.\d+$')
REPO = re.compile(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')
SHA256 = re.compile(r'^[0-9a-f]{64}$')
APK = 'onset-arm64.apk'


def entry(path, version):
    try:
        lines = Path(path).read_text(encoding='utf-8').splitlines()
    except (OSError, UnicodeDecodeError):
        return None
    found = None
    for line in lines:
        if found is None:
            if line.strip() == f'## v{version}':
                found = []
        elif line.startswith('## '):
            break
        else:
            found.append(line.rstrip())
    if found is None:
        return None
    while found and not found[0].strip():
        found.pop(0)
    if found:
        found.pop(0)
    while found and not found[0].strip():
        found.pop(0)
    summary = []
    while found and found[0].strip() and not found[0].startswith('#'):
        summary.append(found.pop(0).strip())
    while found and not found[0].strip():
        found.pop(0)
    while found and not found[-1].strip():
        found.pop()
    if not summary and not found:
        return None
    blocks = []
    if summary:
        blocks.append(' '.join(summary))
    if found:
        blocks.append('\n'.join(found))
    return '\n\n'.join(blocks)


def install(repo, sha256):
    lines = [
        '### Install',
        '',
        f'- **New to ONSET:** download `{APK}` below and open it. It runs on '
        'Android 7.0 or later, on phones and tablets with a 64-bit ARM '
        '(arm64) processor.',
        '- **Already installed:** ONSET offers this update on its own, or tap '
        '**Check for updates** in `Settings › Other`.',
    ]
    if REPO.match(repo):
        link = (
            'https://apps.obtainium.imranr.dev/redirect'
            f'?r=obtainium://add/https://github.com/{repo}'
        )
        lines.append(
            f'- **Obtainium:** [add ONSET to Obtainium]({link}) to get new '
            'releases there.',
        )
    if SHA256.match(sha256):
        lines += ['', f'SHA-256 of `{APK}`: `{sha256}`']
    return '\n'.join(lines)


def body(args):
    version = args.version.strip()
    english = entry(args.english, version) if VERSION.match(version) else None
    french = entry(args.french, version) if english else None
    blocks = [english or args.fallback.strip() or f'ONSET {version}'.strip()]
    blocks.append(install(args.repo.strip(), args.sha256.strip().lower()))
    if french:
        blocks.append(
            '<details>\n<summary>Notes en français</summary>\n\n'
            f'{french}\n\n</details>',
        )
    return '\n\n'.join(blocks) + '\n'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--version', default='')
    parser.add_argument('--repo', default='')
    parser.add_argument('--sha256', default='')
    parser.add_argument('--fallback', default='')
    parser.add_argument('--english', default='assets/release-notes.md')
    parser.add_argument('--french', default='assets/release-notes.fr.md')
    sys.stdout.buffer.write(body(parser.parse_args()).encode('utf-8'))


if __name__ == '__main__':
    main()
