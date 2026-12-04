"""Validate isolated Iron Tide test logs, including renderer errors masked by a zero exit."""
import argparse
import json
from pathlib import Path
import re

ERROR = re.compile(r'^(?:SHADER ERROR|SCRIPT ERROR|ERROR|FAIL)(?:\b|:)|\b(?:failed|failures)=[1-9]', re.M)


def inspect(folder):
    log = (folder / 'godot.log').read_text(encoding='utf-8-sig', errors='replace')
    issues = [line for line in log.splitlines() if ERROR.search(line)]
    if 'Godot Engine' not in log or not re.search(r'checks=\d+ failed=0|failures=0|errors=\[\]|objects=\d+ materials=.* FAIL=0', log):
        issues.append('No successful test summary')
    if 'OpenGL API' in log or 'Vulkan API' in log:
        isolation = json.loads((folder / 'isolation.json').read_bytes())
        if isolation.get('activated') is not False or isolation.get('returncode') != 0:
            issues.append('GPU desktop activation or process failure')
    return issues


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('scenes', nargs='+', type=Path)
    failed = False
    for folder in parser.parse_args().scenes:
        issues = inspect(folder)
        failed |= bool(issues)
        print(folder.name, issues or 'OK')
    return int(failed)


if __name__ == '__main__':
    raise SystemExit(main())
