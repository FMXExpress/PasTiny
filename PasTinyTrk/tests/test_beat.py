#!/usr/bin/env python3
"""Tests for the PasTinyTrk beat language and its expert.

  python3 tests/test_beat.py                 the language and the tracker core against gen_beat.py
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


def tracker():
    """Beat lines through LayBeat, SaveMod, LoadMod and the mixer."""
    import struct
    exe = build('tests/TRKTEST.PAS'); r = random.Random(41); fails = 0
    lines = [g.make(r, 'seen')[1] for _ in range(24)] + ['=FUNK:!FILL', '=TRANCE:S/8+4:H/2', '=DISCO:T200:-B']
    mod, mod2, wav = tmp / 'T.MOD', tmp / 'T2.MOD', tmp / 'T.WAV'
    out = run(exe, lines, 'BEATS.TXT', str(mod), str(mod2), str(wav), '22050')
    if out != ['ok']:
        print('TRKTEST', out); return 1
    data = mod.read_bytes()
    if data != mod2.read_bytes() or data[1080:1084] != b'M.K.':
        fails += 1; print('MODULE not the same after loading and saving again')
    periods = [856,808,762,720,678,640,604,570,538,508,480,453,428,404,381,360,339,320,302,285,269,254,240,226,
               214,202,190,180,170,160,151,143,135,127,120,113]
    names = [n + o for o in '123' for n in ('C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B')]
    for n, line in enumerate(lines):
        gr = g.grid(line); plain = g.grid(line.replace(':!FILL', '')) if '!FILL' in line else gr
        for row in range(64):
            bar, s = divmod(row, 16); use = gr if bar == 3 else plain
            cell = lambda k: (use.get(k) or [''] * 16)[s]
            want = [(1, 25) if cell('K') else (0, 0),
                    (2, 25) if cell('S') else (3, 25) if cell('C') else (5, 25) if cell('O') else
                    (4, 25) if cell('H') else (0, 0),
                    (6, names.index(cell('B')) + 1) if cell('B') else (0, 0), (0, 0)]
            for c in range(4):
                b = data[1084 + n * 1024 + row * 16 + c * 4:][:4]
                smp = (b[0] & 0xF0) | (b[2] >> 4); per = (b[0] & 15) * 256 + b[1]
                got = (smp, periods.index(per) + 1 if per else 0)
                if got != want[c]:
                    fails += 1; print('ROWS', line, 'row', row, 'channel', c, got, want[c])
                if row == 0 and c == 0 and gr['T'] and (b[2] & 15, b[3]) != (15, gr['T']):
                    fails += 1; print('TEMPO', line, b[2] & 15, b[3])
    w = wav.read_bytes(); body = w[44:]
    # every pattern is 64 rows of 6 ticks, a tick is rate * 5 / (tempo * 2) bytes
    tempo = 125; want = 0
    for line in lines:
        tempo = g.grid(line)['T'] or tempo; want += 64 * 6 * (22050 * 5 // (tempo * 2))
    if w[:4] != b'RIFF' or abs(len(body) - want) > 1024 or struct.unpack('<I', w[40:44])[0] != len(body):
        fails += 1; print('WAV length', len(body), 'wanted', want)
    if max(body) - min(body) < 100 or abs(sum(body) / len(body) - 128) > 4:
        fails += 1; print('WAV is too quiet or off centre', min(body), max(body), sum(body) / len(body))
    print('tracker: %d beats laid into patterns, saved, loaded and rendered (%.0f s of sound), %d failures'
          % (len(lines), len(body) / 22050, fails))
    return fails


def arranger():
    """One sentence to a whole song, without the expert: the tune and the acid line from TUNES.TXT."""
    import shutil
    exe = build('TRACKER.PAS')
    for f in ('BEATS.TXT', 'TUNES.TXT'): shutil.copy(root / f, tmp / f)
    run = lambda lines: subprocess.run([str(exe)], input='\n'.join(lines) + '\n', capture_output=True, text=True, cwd=tmp).stdout
    out = run(['write me an acid auld lang syne at 130 bpm', 'show', 'pattern 0', 'show', 'save A1', 'quit'])
    bad = 0
    for want in ('  =ACID:T130\n', '  =ACID:T130:!FILL\n', '  =ACID:T130:-K\n', '  order 0 1 2 3 4 5 1 2 3 4 0\n',
                 'a song: auld lang syne as acid at 130 bpm, 6 patterns, an acid line\n',
                 '  pattern 1 tempo 130\n  1 K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...\n'
                 '  2 H.O.C.O.H.O.C.O.H.O.C.O.H.O.C.O.H.O.C.O.H.O.C.O.H.O.C.O.H.O.C.O.\n'
                 '  3 AAA.AAA.AA.AAAAAAA.AAA.AA.AAAAAAA.AAA.AA.AAAAAAA.AAA.AA.AAAAA\n'.replace('3 AAA.AAA.AA.AAAAAAA.AAA.AA.AAAAAAA.AAA.AA.AAAAAAA.AAA.AA.AAAAA', '3 ' + 'AAA.AAA.AA.AAAAA' * 4)
                 + '  4 L.....L.L...L...L.....L.L...L...L.....L.L...L...L...........L...\n',
                 '  pattern 0 tempo 130\n  1 ' + '.' * 64 + '\n'):
        if want not in out: bad += 1; print('arranger: missing', repr(want[:60]))
    for ask, say in (('a techno song of silent night', 'a song: silent night as techno at 122 bpm, 8 patterns\n'),
                     ('song deck the halls', 'a song: deck the halls as house at 134 bpm, 6 patterns\n'),
                     ('an acid christmas song', '(the tune was my choice)\n')):
        if say not in run([ask, 'quit']): bad += 1; print('arranger: wrong for', ask)
    # an invented tune: the same sentence gives the same tune, and where a half bar begins the note is of the chord
    one, two, other = run(['play me something nice', 'quit']), run(['play me something nice', 'quit']), run(['something else', 'quit'])
    tunes = lambda o: [l for l in o.splitlines() if l.startswith('  melody')]
    if '(the tune is invented)' not in one or one != two or tunes(one) == tunes(other) or len(tunes(one)) != 20:
        bad += 1; print('arranger: the invented tune is not as it should be')
    print(f'arranger: sentences to whole songs without the expert, {bad} failures')
    return bad


def script():
    """The tracker run from a script, without the expert: commands, lines, melody, files."""
    import shutil
    exe = build('TRACKER.PAS'); shutil.copy(root / 'BEATS.TXT', tmp / 'BEATS.TXT')
    lines = ['=HOUSE:T128', 'show', 'bar 4', 'S@14,@15', 'bar all', 'melody e3 . e3 . e3 . . .', 'show', 'pattern 1',
             'K/4:H/2', 'melody every 4 from 32 c3 d3 x9', 'order 0 1 0', 'copy 2', 'save S1', 'new', 'show', 'load S1',
             'show', 'pattern 2', 'show', 'wav S1', 'make a house beat', 'K/99', 'quit', 'not reached']
    out = subprocess.run([str(exe)], input='\n'.join(lines) + '\n', capture_output=True, text=True, cwd=tmp).stdout
    want = """> =HOUSE:T128
=HOUSE:T128
> show
  pattern 0 tempo 128
  1 K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...
  2 ..H.S.H...H.S.H...H.S.H...H.S.H...H.S.H...H.S.H...H.S.H...H.S.H.
  3 ..B...B...B...B...B...B...B...B...B...B...B...B...B...B...B...B.
  4 ................................................................
> bar 4
beats go into bar 4
> S@14,@15
S@14,@15
> bar all
beats go into all four bars
> melody e3 . e3 . e3 . . .
melody: 3 notes in pattern 0
> show
  pattern 0 tempo 128
  1 K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...
  2 ..H.S.H...H.S.H...H.S.H...H.S.H...H.S.H...H.S.H...H...H...H...SS
  3 ..B...B...B...B...B...B...B...B...B...B...B...B...B...B...B...B.
  4 L...L...L.......................................................
> pattern 1
pattern 1
> K/4:H/2
K/4:H/2
> melody every 4 from 32 c3 d3 x9
"x9" is not a note: c1 to b3, or . for nothing
> order 0 1 0
order 0 1 0
> copy 2
pattern 1 copied to 2
> save S1
saved S1.MOD
> new
a new song
> show
  pattern 0 tempo 0
  1 ................................................................
  2 ................................................................
  3 ................................................................
  4 ................................................................
> load S1
loaded S1.MOD
> show
  pattern 0 tempo 128
  1 K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...
  2 ..H.S.H...H.S.H...H.S.H...H.S.H...H.S.H...H.S.H...H...H...H...SS
  3 ..B...B...B...B...B...B...B...B...B...B...B...B...B...B...B...B.
  4 L...L...L.......................................................
> pattern 2
pattern 2
> show
  pattern 2 tempo 0
  1 K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...K...
  2 H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.H.
  3 ................................................................
  4 ................................L...L...........................
> wav S1
wrote S1.WAV
> make a house beat
the beat expert BEAT.BIN is not there; type a line such as =HOUSE:T120
> K/99
the beat expert BEAT.BIN is not there; type a line such as =HOUSE:T120
> quit
"""
    ok = out == want and (tmp / 'S1.WAV').stat().st_size > 100000
    if not ok:
        import difflib
        print('\n'.join(difflib.unified_diff(want.splitlines(), out.splitlines(), 'wanted', 'got', lineterm='')))
    print('script: a session of %d lines without the expert, %d failures' % (len(lines), 0 if ok else 1))
    return 0 if ok else 1


if __name__ == '__main__':
    bad = language() + tracker() + script() + arranger()
    if '--model' in sys.argv:
        model('--show' in sys.argv)
    sys.exit(1 if bad else 0)
