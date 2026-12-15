#!/usr/bin/env python3
"""Tests for the PasTinyTrk beat language and its expert.

  python3 tests/test_beat.py                 the language: BEATLANG.PAS against gen_beat.py
  python3 tests/test_beat.py --model         also score BEAT.BIN in the integer engine
  python3 tests/test_beat.py --model --show  and list what went wrong

Needs Free Pascal (fpc) on the path.  Run from PasTinyTrk.
"""
import random, subprocess, sys, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'training'))
import gen_beat as g

tmp = Path(tempfile.mkdtemp())


def build(src, *more):
    exe = tmp / Path(src).stem
    out = subprocess.run(['fpc', '-Mtp', '-B', '-Fu' + str(root), '-Fu' + str(root.parent / 'PasTinyAsm'),
                          '-FU' + str(tmp), '-o' + str(exe), *more, str(root / src)], capture_output=True, text=True)
    if out.returncode:
        sys.exit(out.stdout[-2000:])
    return exe


def run(exe, lines, *args):
    out = subprocess.run([str(exe), *args], input='\n'.join(lines) + '\n', capture_output=True, text=True, cwd=root)
    return out.stdout.splitlines()


def meaning(line):
    """What BLCHECK prints for a valid line, from the Python reference."""
    gr = g.grid(line); out = [str(gr['T'] or 0)]
    for k in 'KSCHO':
        out.append(''.join('x' if c else '.' for c in gr.get(k, [''] * 16)))
    b = gr.get('B', [''] * 16); s = ''
    for i, c in enumerate(b):
        s += ((' ' if s else '') + '%s@%02d' % (c, i)) if c else '.'
    out.append(s)
    return '|'.join(out)


def language():
    chk = build('tests/BLCHECK.PAS'); r = random.Random(77); fails = 0
    good = sorted({g.make(r, m)[1] for m in ('seen', 'combo', 'held') for _ in range(3000)} | set(g.BANK.values()))
    for line, got in zip(good, run(chk, good, 'BEATS.TXT')):
        if got != '2|1|' + meaning(line):
            fails += 1; print('MEANING', line, got, meaning(line))
    bad = ['', 'T', 'T59', 'T221', 'T1250', 'K', 'K/', 'K/0', 'K/17', 'K/4+16', 'K@16', 'K@07', 'K/4,', 'K/4:', ':K/4',
           'X/4', 'k/4', 'K 4', 'BC2', 'B/4', 'BC4/4', 'BH2/4', 'BE#2/4', 'BC2/4,@3', '=NOSUCH', '=HOUS', 'K/4:=HOUSE',
           '-', '-X', '!', '!FIL', '!FILLS', 'K/4::S/8', '=HOUSE:', 'T120 K/4', 'K/4+', 'K@', 'HOUSE']
    for line, got in zip(bad, run(chk, [b or ' ' for b in bad], 'BEATS.TXT')):
        if got.split('|')[0] == '2':
            fails += 1; print('ACCEPTED', repr(line), got)
    print('language: %d valid lines mean the same in Pascal and Python, %d invalid lines refused, %d failures'
          % (len(good), len(bad), fails))
    return fails


def model(show):
    host = build('BEATHOST.PAS')
    for guide in ((), ('/NOGUIDE',)):
        print('guided writing %s' % ('off' if guide else 'on'))
        for mode, title in (('seen', 'trained styles, changes and wordings'), ('combo', 'held-out (style, change) pairs'),
                            ('held', 'wordings never trained on')):
            r = random.Random(935); pairs = [g.make(r, mode) for _ in range(300)]
            right = refused = wrong = second = 0
            for (q, a), got in zip(pairs, run(host, [q for q, _ in pairs], 'BEAT.BIN', 'BEATS.TXT', *guide)):
                ans = got.split(' -> ', 1)[1]
                second += ans.endswith('(second choice)'); ans = ans.replace('   (second choice)', '')
                if ans.startswith('?'):
                    refused += 1
                elif ans == a or g.grid(ans) == g.grid(a):
                    right += 1; continue
                else:
                    wrong += 1
                if show:
                    print('   %s\n      want %s\n      got  %s' % (q, a, ans))
            print('  %-40s right %3d  refused %3d  wrong but accepted %3d  (second choices %d)'
                  % (title, right, refused, wrong, second))


if __name__ == '__main__':
    bad = language()
    if '--model' in sys.argv:
        model('--show' in sys.argv)
    sys.exit(1 if bad else 0)
