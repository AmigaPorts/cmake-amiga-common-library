#!/usr/bin/env python3
# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.
"""Make a standard Amiga autodoc from an SFD and a text file.

Prototypes, registers and versions come from the SFD. The text file holds the
rest. An entry starts with "== NAME RESULT" ("-" when there is no result) and a
summary line; "== --name--" starts a general section, which is copied as it is,
as are examples. Other text is wrapped to fit. It is an error if a
function or an argument is not documented. With --names, it is also an error if a
function is mentioned that the library does not have. ==varargs functions can be
left out, and ==private ones must be."""
import argparse
import re
import sys
import textwrap

sys.dont_write_bytecode = True
from read_sfd import read_sfd

SECTIONS = {'FUNCTION', 'INPUTS', 'RESULT', 'EXAMPLE', 'NOTES', 'BUGS', 'SEE ALSO'}
WIDTH = 78
WIDE = r'(unsigned |signed )?long long( int)?|u?int64_t|U?QUAD|double|DOUBLE'


def read_text(path):
    entries, cur = [], None
    for line in open(path):
        line = line.rstrip()
        if line.startswith('== '):
            cur = [line[3:].split(), []]
            entries.append(cur)
        elif cur:
            cur[1].append(line)
    return entries


def fill(text, first='', rest=''):
    return textwrap.wrap(text, WIDTH - 8, initial_indent=first, subsequent_indent=rest,
                         break_on_hyphens=False, break_long_words=False)


def reflow(section, lines):
    """Wrap paragraphs. In INPUTS and RESULT, "name - text" starts an item, and
    may have items inside it, indented by 4. Elsewhere, an indented line with two
    spaces or more after its first word is a row of a table, and stays one."""
    items, listing = [], section in ('INPUTS', 'RESULT')
    for line in lines:
        text = line.strip()
        depth = len(line) - len(line.lstrip())
        inner = depth == 4 and re.match(r'-\d  |[\w ]{1,16} - ', text)
        if not text:
            items.append(None)
        elif not listing and depth >= 4 and re.match(r'\S+ {2,}\S', text):
            items.append([text, depth, depth])
        elif (not items or items[-1] is None or (listing and (depth == 0 or inner))
              or depth < items[-1][2]):
            items.append([text, depth, depth + (4 if listing and (depth == 0 or inner) else 0)])
        else:
            items[-1][0] += ' ' + text
    out = []
    for item in items:
        out += fill(item[0], ' ' * item[1], ' ' * item[2]) if item else ['']
    return out


def wrap(first, items, last, indent, room=()):
    """Join items with commas; continuation lines start at the indent. The next item
    starts after the room for this one."""
    lines, cur = [], first
    for i, item in enumerate(items):
        piece = item + (',' if i < len(items) - 1 else last)
        if len(cur) + len(piece) + 1 > WIDTH and cur.strip():
            lines.append(cur.rstrip())
            cur = ' ' * indent
        cur += piece.ljust(room[i] if room else 0) + ' '
    lines.append(cur.rstrip())
    return lines


def prototype(name, f):
    ret = f['ret'] if f['ret'].endswith('*') else f['ret'] + ' '
    types = [re.sub(r' \*', ' *', t) for t in f['types']] or ['void']
    return [''] + wrap('        ' + ret + name + '(', types, ');', 12)


def synopsis(name, result, f, wide):
    call = '\t'.expandtabs(8) + (result + ' = ' if result != '-' else '') + name + '('
    indent = min(len(call), 28)
    out = []
    # A pair such as D0-D1 may need more room than the name above it.
    room = [len(r) for r in f['regs']] if f['vector'] else []
    lines = wrap(call, f['names'], ')', indent, room) if f['names'] else [call + ')']
    if not f['vector']:
        return lines + prototype(name, f)
    todo = list(zip(f['names'], f['regs']))
    for i, line in enumerate(lines):
        regs = [' '] * (WIDTH + 8)
        if i == 0 and result != '-':
            regs[8:13] = 'D0-D1' if re.fullmatch(wide, f['ret']) else 'D0   '
        pos = len(call) if i == 0 else 0
        while todo and (m := re.compile(r'\b%s\b' % todo[0][0]).search(line, pos)):
            regs[m.start():m.start() + len(todo[0][1])] = todo[0][1]
            pos = m.end()
            todo.pop(0)
        out += [line, ''.join(regs).rstrip()]
    assert not todo, name
    return out + prototype(name, f)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('sfd')
    p.add_argument('text')
    p.add_argument('output')
    p.add_argument('--names', metavar='REGEX', help="what the library's function names look like")
    p.add_argument('--other', metavar='NAME', action='append', default=[],
                   help='a name like them that is not a vector, such as a macro')
    p.add_argument('--wide', metavar='REGEX', action='append', default=[WIDE],
                   help='another type whose result is in D0-D1')
    args = p.parse_args()
    lib, found = read_sfd(args.sfd)
    if not lib:
        sys.exit(f'{args.sfd}: no ==libname')
    funcs = {f['name']: f for f in found if f['public']}
    entries, errors = read_text(args.text), []
    wide = '|'.join(args.wide)
    seen, pages = set(), {}
    for head, body in entries:
        name = head[0]
        while body and not body[-1]:
            body.pop()
        if name in seen:
            errors.append(f'{name}: documented twice')
        seen.add(name)
        for used in re.findall(r'\b(\w+)\(\)', '\n'.join(body)) if args.names else []:
            if re.fullmatch(args.names, used) and used not in funcs and used not in args.other:
                errors.append(f'{name}: mentions {used}(), which is not in the library')
        page = []
        if name.startswith('--'):
            page = ['    ' + b if b else '' for b in body]
        elif name not in funcs or len(head) != 2:
            errors.append(f'{name}: not in the SFD, or no result name')
            continue
        else:
            f = funcs[name]
            if (head[1] == '-') != (f['ret'].lower() == 'void'):
                errors.append(f'{name}: result name does not match the SFD')
            page = ['    NAME'] + ['        ' + x for x in
                    fill(f'{name} -- {body[0]} (V{f["version"]})', '', '    ')]
            page += ['', '    SYNOPSIS'] + synopsis(name, head[1], f, wide)
            found = {}
            for line in body[1:]:
                if line in SECTIONS:
                    section = found[line] = []
                else:
                    section.append(line)
            for title, lines in found.items():
                while lines and not lines[-1]:
                    lines.pop()
                if title != 'EXAMPLE':
                    lines = reflow(title, lines)
                page += ['', '    ' + title] + ['        ' + x if x else '' for x in lines]
            inputs = '\n'.join(found.get('INPUTS', []))
            for arg in f['names'] if f['vector'] else []:
                if not re.search(r'^(\w+, )*%s\b' % arg, inputs, re.M):
                    errors.append(f'{name}: argument {arg} is not documented')
            for need in ['FUNCTION'] + (['RESULT'] if f['ret'].lower() != 'void' else []):
                if need not in found:
                    errors.append(f'{name}: no {need}')
        for line in page:
            if len(line) > WIDTH + 1 or not line.isascii():
                errors.append(f'{name}: too long or not ASCII: {line.strip()}')
        pages[name] = page
    errors += [f'{n}: not documented' for n, f in funcs.items() if n not in seen and f['vector']]
    if errors:
        sys.exit('\n'.join(errors))

    order = sorted(pages, key=lambda n: (not n.startswith('--'), n if n[0] != '-' else ''))
    with open(args.output, 'w', newline='\n') as out:
        out.write('TABLE OF CONTENTS\n\n')
        out.writelines(f'{lib}/{n}\n' for n in order)
        for n in order:
            title = f'{lib}/{n}'
            gap = max(3, WIDTH - 2 * len(title))
            out.write(f'\f{title}{" " * gap}{title}\n\n' + '\n'.join(pages[n]) + '\n\n')
    print(f'{args.output}: {len(funcs)} functions')


main()
