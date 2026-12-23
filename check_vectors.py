#!/usr/bin/env python3
# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.
"""Check the vectors of an SFD: the library test calls every one, and those of
the first release still have their places.

The frozen file has the prototypes of the released functions, as they are in the
SFD and in the same order. The SFD must start with them."""
import argparse
import re
import sys

sys.dont_write_bytecode = True
from read_sfd import read_sfd

p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
p.add_argument('sfd')
p.add_argument('test')
p.add_argument('--after', help='look for calls only after this text')
p.add_argument('--except', dest='skip', metavar='REGEX', help='names that need not be called by name')
p.add_argument('--frozen', metavar='FILE')
args = p.parse_args()


def signature(f):
    args = ', '.join(f'{t} {r.lower()}'.replace('* ', '*') for t, r in zip(f['types'], f['regs']))
    return f"{f['ret']} {f['name']}({args})"


# A ==varargs function has no place of its own.
found = [f for f in read_sfd(args.sfd)[1] if f['vector']]
names = [f['name'] for f in found if f['public']]
with open(args.test) as f:
    test = f.read()
if args.after:
    test = test[test.index(args.after):]
missing = [n for n in names if not re.search(r'\b%s\s*\(' % n, test)
           and not (args.skip and re.fullmatch(args.skip, n))]
print(f'{len(found)} vectors, {len(missing)} not tested', *missing)
bad = bool(missing) or not found
if args.frozen:
    released = [signature(f) for f in read_sfd(args.frozen)[1] if f['vector']]
    now = [signature(f) for f in found]
    for i, line in enumerate(released):
        if i >= len(now) or now[i] != line:
            print(f'vector {i + 1} was released as\n  {line}\nand now is\n  {now[i] if i < len(now) else "missing"}')
            bad = True
            break
    else:
        print(f'{len(released)} released vectors are unchanged')
sys.exit(bad)
