# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.
"""Reads an SFD, for make_autodoc.py and check_vectors.py."""
import re
import sys


def read_sfd(path):
    """The library's name and its functions, in order. Each is a dictionary with ret,
    name, types, names, regs, version, public, and vector: False for a ==varargs function,
    which is another name for the one before it."""
    funcs, lib, version, public, vector, text, start = [], None, 1, True, True, '', 0
    with open(path, encoding='latin-1') as f:
        lines = f.read().splitlines()
    for number, line in enumerate(lines, 1):
        line = ' '.join(line.split())
        if not line or (line[0] in '*=' and not text):
            word, _, rest = line.partition(' ')
            if word == '==libname':
                lib = rest
            elif word == '==version':
                version = int(rest)
            elif word in ('==public', '==private'):
                public = word == '==public'
            elif word == '==varargs':
                vector = False
            continue
        # A prototype ends with its second list in brackets, maybe on another line.
        start = start or number
        text = f'{text} {line}'.strip()
        m = re.fullmatch(r'(.*?)(\w+) ?\((.*)\) ?\(([^()]*)\)', text)
        if not m:
            continue
        ret, name, args, regs = m.groups()
        args = [] if args.strip() in ('', 'void', 'VOID') else re.split(r', ?', args.strip())
        split = [('...', '...') if a == '...' else re.fullmatch(r'(.*?)(\w+)', a) for a in args]
        split = [a if isinstance(a, tuple) else a and a.groups() for a in split]
        if None in split:
            sys.exit(f'{path}:{start}: cannot read the arguments of {name}()')
        funcs.append(dict(ret=ret.strip(), name=name, types=[t.strip() for t, _ in split],
                          names=[n for _, n in split], version=version, public=public, vector=vector,
                          regs=re.split(r', ?', regs.strip().upper()) if regs.strip() else []))
        if vector and len(funcs[-1]['regs']) != len(split):
            sys.exit(f'{path}:{start}: {name}() has {len(split)} arguments and {len(funcs[-1]["regs"])} registers')
        vector, text, start = True, '', 0
    if text:
        sys.exit(f'{path}:{start}: cannot read this function: {text[:60]}')
    return lib, funcs
