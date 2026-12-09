"""Inspect Confluence storage XHTML.

Usage:
  storage_tool.py headings <file>
  storage_tool.py section <file> <heading text>
  storage_tool.py check <file>
"""
import re
import sys

HEADING = re.compile(r'<h([1-6])[^>]*>(.*?)</h\1>', re.S)
TAG = re.compile(r'<[^>]+>')


def text(fragment):
    return TAG.sub('', fragment).strip()


def headings(doc):
    return [(int(m.group(1)), text(m.group(2)), m) for m in HEADING.finditer(doc)]


def section(doc, title):
    found = headings(doc)
    for i, (level, name, match) in enumerate(found):
        if name != title:
            continue
        end = len(doc)
        for next_level, _, next_match in found[i + 1:]:
            if next_level <= level:
                end = next_match.start()
                break
        return doc[match.end():end]
    raise SystemExit('Heading not found: %s' % title)


def check(doc):
    issues = []
    for m in re.finditer(r'—|–|&mdash;|&ndash;', doc):
        issues.append(('dash', m.start(), text(doc[max(0, m.start() - 60):m.start() + 40])))
    for m in re.finditer(r'<p[^>]*>((?:(?!</p>).)*?\s{2,}- (?:(?!</p>).)*)</p>', doc, re.S):
        issues.append(('flattened list', m.start(), text(m.group(1))[:100]))
    for m in re.finditer(r'</ol>\s*<ul[^>]*>(?:(?!<ol).)*?</ul>\s*<ol[^>]*>', doc, re.S):
        issues.append(('numbered list split by sub-list', m.start(), text(doc[m.end():m.end() + 100])))
    return issues


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    command, path = sys.argv[1], sys.argv[2]
    doc = open(path, encoding='utf-8').read()
    if command == 'headings':
        for level, name, _ in headings(doc):
            print('%sh%d %s' % ('  ' * (level - 1), level, name))
    elif command == 'section' and len(sys.argv) == 4:
        print(section(doc, sys.argv[3]))
    elif command == 'check':
        issues = check(doc)
        for kind, pos, context in issues:
            print('[%s] at %d: %s' % (kind, pos, context))
        print('OK' if not issues else '%d issue(s)' % len(issues))
        sys.exit(1 if issues else 0)
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main()
