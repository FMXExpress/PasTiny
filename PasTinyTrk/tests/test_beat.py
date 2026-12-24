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


def effects():
    """The mixer's commands, measured on a pure tone loaded as a sample (needs numpy)."""
    import math, wave
    import numpy as np
    exe = build('TRACKER.PAS')
    w = wave.open(str(tmp / 'SINE.WAV'), 'wb'); w.setnchannels(1); w.setsampwidth(1); w.setframerate(16574)
    w.writeframes(bytes(int(math.sin(2 * math.pi * 440 * i / 16574) * 100) + 128 for i in range(50000))); w.close()

    def render(fx, notes='melody every 16 c3'):
        lines = ['sample 10 SINE', 'tempo 125', notes] + fx + ['order 0', 'wav F', 'quit']
        subprocess.run([str(exe)], input='\n'.join(lines) + '\n', capture_output=True, text=True, cwd=tmp)
        f = wave.open(str(tmp / 'F.WAV')); r = f.getframerate()
        d = np.frombuffer(f.readframes(f.getnframes()), dtype=np.uint8).astype(float) - 128
        level = lambda t, dur: float(np.sqrt((d[int(t * r):int((t + dur) * r)] ** 2).mean()))

        def pitch(t, n=1024):
            x = d[int(t * r):int(t * r) + n] * np.hanning(n); big = abs(np.fft.rfft(x, 8 * n))
            return float(np.fft.rfftfreq(8 * n, 1 / r)[big.argmax()])
        return level, pitch
    row, tick, bad = 0.12, 0.02, 0
    checks = []
    level, pitch = render([]); checks.append(('plain', abs(pitch(0.3) - 440) < 3 and level(0.2, 0.5) > 30))
    level, pitch = render(['fx 4 0-15 486']); ps = [pitch(0.1 + k * 0.01, 512) for k in range(60)]
    checks.append(('vibrato 4', min(ps) < 425 and max(ps) > 455))
    level, pitch = render(['fx 4 0-15 78C']); ls = [level(0.05 + k * 0.01, 0.01) for k in range(150)]
    checks.append(('tremolo 7', min(ls) < 12 and max(ls) > 30))
    level, pitch = render(['fx 4 4 EC3'])
    checks.append(('cut EC', level(4 * row + tick, tick * .9) > 30 and level(4 * row + 3.1 * tick, tick * .8) < 1))
    level, pitch = render(['fx 4 0 ED3']); checks.append(('delay ED', level(0, 2.8 * tick) < 1 and level(3.1 * tick, 0.05) > 30))
    level, pitch = render(['fx 4 4 E1F']); checks.append(('fine up E1', 468 < pitch(0.7) < 480))
    level, pitch = render(['fx 4 4 E2F']); checks.append(('fine down E2', 406 < pitch(0.7) < 418))
    level, pitch = render(['fx 4 4 EBF']); checks.append(('fine volume EB', 24 < level(0.7, 0.2) < 29))
    level, pitch = render(['fx 4 0 486', 'fx 4 1-7 602']); checks.append(('vibrato and volume 6', level(0.85, 0.05) < 3))
    level, pitch = render(['fx 4 8 330', 'fx 4 9-15 502'], 'melody every 8 c3 c2')
    checks.append(('slide and volume 5', abs(pitch(11 * row) - 220) < 4 and level(15 * row, 0.05) < 3))
    level, pitch = render(['K@0', 'bar 1', 'fx 1 0 E92'], 'melody clear')
    checks.append(('retrigger E9', level(4 * tick, tick) > 1.5 * level(16 * row + 4 * tick, tick)))
    for name, ok in checks:
        if not ok: bad += 1; print('effects: wrong:', name)
    print(f'effects: {len(checks)} commands measured on a tone, {bad} failures')
    return bad


def devices():
    """What the AdLib card and the PC speaker are sent, tick by tick, without the hardware."""
    exe = build('TRACKER.PAS'); fm = build('tests/FMTEST.PAS')
    lines = ['tempo 125', 'bar 1', 'K@0,@8', 'melody every 16 a2 c3', 'fx 4 16 E1F', 'order 0', 'save DEV', 'quit']
    subprocess.run([str(exe)], input='\n'.join(lines) + '\n', capture_output=True, text=True, cwd=tmp)
    out = subprocess.run([str(fm), str(tmp / 'DEV.MOD')], capture_output=True, text=True).stdout.split('\n')
    ticks, cur = [], None
    for l in out:
        p = l.split()
        if p and p[0] == 'T': cur = {'F': [], 'S': []}; ticks.append(cur)
        elif p and p[0] in 'FS': cur[p[0]].append(tuple(map(int, p[1:])))
    ticks = ticks[1:]; bad = 0; checks = []
    checks.append(('64 rows of 6 ticks, less the last', len(ticks) == 383 and out[-2] == 'END 383'))
    reg, hz = {}, {}
    def fm_hz(c): b = reg.get(0xB0 + c, 0); return ((reg.get(0xA0 + c, 0) | (b & 3) << 8) * 49716 / 2 ** (20 - (b >> 2 & 7)), bool(b & 32))
    for i, t in enumerate(ticks):
        for r, v in t['F']: reg[r] = v
        hz[i] = (fm_hz(0), fm_hz(3))
    lead = lambda period: 3546895 / period / 32            # the lead is 32 bytes a cycle
    near = lambda got, want: abs(got / want - 1) < 0.01
    checks.append(('AdLib melody a2', hz[0][1][1] and near(hz[0][1][0], lead(254))))
    checks.append(('AdLib melody c3, fine slide up', hz[96][1][1] and near(hz[96][1][0], lead(214 - 15))))
    checks.append(('AdLib kick falls 150, 90, 55 Hz', all(near(hz[k][0][0], w) for k, w in ((0, 150), (1, 90), (2, 55), (48, 150)))))
    checks.append(('AdLib kick struck twice', sum(1 for t in ticks for r, v in t['F'] if r == 0xB0 and v & 32) == 6))  # two strikes of three pitches
    spk = [t['S'][-1][0] if t['S'] else None for t in ticks]
    checks.append(('speaker kick first', spk[0:3] == [1193182 // 220, 1193182 // 140, 1193182 // 80]))
    checks.append(('speaker then the melody', spk[3] is not None and near(1193182 / spk[3], lead(254))))
    checks.append(('speaker follows the slide', spk[96] is not None and near(1193182 / spk[96], lead(199))))
    for name, ok in checks:
        if not ok: bad += 1; print('devices: wrong:', name)
    print(f'devices: {len(checks)} checks of what the AdLib and the speaker are sent, {bad} failures')
    return bad


def screens():
    """The screens, the menus and the boxes, with a script pressing the keys: what stands on the
    80 x 25 screen after each, and what it did to the song and to the files."""
    import shutil
    exe = build('TRACKER.PAS')
    d = tmp / 'ui'; d.mkdir(exist_ok=True)
    for f in ('BEATS.TXT', 'TUNES.TXT'): shutil.copy(root / f, d / f)
    for f in ('JOY.MOD', 'HAPPY.MOD'): shutil.copy(root / 'songs' / f, d / f)
    keys = lambda text: ' '.join('space' if c == ' ' else c for c in text)
    lines = ['keys f2 snap:HOME ' + keys('acid silent night') + ' enter snap:SONG',
             'show',
             'keys ' + keys('=TECHNO:T140:-H:!FILL') + ' enter snap:DRUMS',
             'keys ' + keys('new silent night song') + ' enter snap:ASK esc snap:KEPT',
             'keys f7 snap:TAKE ctrl-z snap:BACK',
             'keys f10 snap:FILE right snap:MSONG right right snap:MSOUND enter snap:DEV down down down down enter',
             'keys ctrl-o snap:UNSAVED enter snap:PICK enter snap:OPENED ctrl-z snap:REOPEN',
             'keys f10 down down down enter snap:SAVEAS ' + keys('mine') + ' enter snap:SAVED',
             'keys f3 snap:GRID c tab tab snap:NOTE alt-x snap:QUIT c snap:STAYED',
             'keys f4 down enter snap:TUNES down enter snap:IDEA f1 snap:HELP esc',
             'keys alt-x q']
    out = subprocess.run([str(exe)], input='\n'.join(lines) + '\n', capture_output=True, text=True, cwd=d).stdout
    def scr(name):
        f = d / (name + '.BIN')
        if not f.exists(): return [''] * 25
        b = f.read_bytes()
        return [bytes(b[y * 160:(y + 1) * 160:2]).decode('cp437').rstrip() for y in range(25)]
    has = lambda name, *texts: all(any(t in l for l in scr(name)) for t in texts)
    top = lambda name: scr(name)[0]
    checks = [
        ('the first screen asks for a song', has('HOME', 'DESCRIBE A SONG', 'Say what you want', 'no song yet', 'MONITOR', 'CHANNELS') and top('HOME').endswith('SONG.MOD') and '*' not in top('HOME')),
        ('a sentence makes a song, told in words', has('SONG', 'acid silent night', 'a song: silent night as acid at 122 bpm', '8 patterns, 15 long', '122 bpm') and '* SONG.MOD' in top('SONG')),
        ('the song is in memory', '  order 0 1 2 3 4 5 6 7 1 2 3 4 5 6 0\n' in out),
        ('a beat line is told in words', has('DRUMS', 'techno pattern, 140 bpm, no hats, a fill in', '=TECHNO:T140:-H:!FILL')),
        ('a new song is asked about first', has('ASK', 'A new song', 'Write it', 'Cancel')),
        ('Esc keeps the old song', has('KEPT', 'the song is as it was', 'silent night acid')),
        ('another take of a tune it knows is that tune', has('TAKE', 'a song: silent night as acid at 122 bpm')),
        ('undo says what it took back', has('BACK', 'taken back: acid silent night')),
        ('the File menu', has('FILE', 'New song', 'Open...', 'Save as...', 'Write a WAV file...', 'Alt-X')),
        ('the Song menu', has('MSONG', 'Describe a song', 'Another take', 'Undo the last request', 'Ctrl-Z', 'Title...')),
        ('the Sound menu', has('MSOUND', 'Device...', 'Mixing rate...')),
        ('the devices to choose from', has('DEV', 'Sound device', 'Sound Blaster', 'AdLib', 'PC speaker', 'No sound')),
        ('the device chosen is set', 'no sound' in out or has('UNSAVED', 'no sound')),
        ('opening over changes is asked about', has('UNSAVED', 'changes that are not saved', 'Open another')),
        ('the files of the folder, by name, without the undo file', has('PICK', 'Open a module', '(type a name)', 'HAPPY.MOD', 'JOY.MOD') and not has('PICK', 'UNDO.MOD')),
        ('the file chosen is loaded', has('OPENED', 'loaded HAPPY.MOD') and top('OPENED').endswith(' HAPPY.MOD') and '*' not in top('OPENED')),
        ('undo brings back the song and its name', has('REOPEN', 'taken back: open HAPPY.MOD') and top('REOPEN').endswith('* SONG.MOD')),
        ('save as offers the name', has('SAVEAS', 'Save as', 'File name (.MOD is added)', 'SONG')),
        ('saved under the new name, no star', has('SAVED', 'saved MINE.MOD') and top('SAVED').endswith(' MINE.MOD') and '*' not in top('SAVED') and (d / 'MINE.MOD').stat().st_size > 20000),
        ('F3 shows the notes', has('GRID', 'kick         drums        bass         melody', 'Pattern 01', '01 kick')),
        ('a note typed marks the song changed', top('NOTE').endswith('* MINE.MOD')),
        ('quitting with changes is asked about', has('QUIT', 'Quit', 'Save and quit', 'Cancel')),
        ('Cancel stays', has('STAYED', 'Pattern 01') and not has('STAYED', 'Save and quit')),
        ('the tunes it knows', has('TUNES', 'Tunes', 'silent night', 'jingle bells')),
        ('the tune chosen goes into the box', has('IDEA', 'added to the box') and len(scr('IDEA')[20].strip(chr(0x2551) + chr(0x25ba) + ' ')) > 3),
        ('help', has('HELP', 'F2 Compose', 'F3 Pattern', 'Ctrl-Z takes back', 'Press a key.')),
        ('nothing runs off the screen', all(len(scr(n)[y]) <= 80 and (not 2 <= y <= 17 or (scr(n)[y][56] == scr(n)[y][79] == '\u2551')) for n in ('HOME', 'SONG', 'DRUMS') for y in range(25))),
        ('quit without saving ends the script', out.rstrip().endswith('> keys alt-x q')),
    ]
    # a tune it invents: another take is another tune, and undo is the one before
    out = subprocess.run([str(exe)], input='keys f2 ' + keys('sad tune') + ' enter\nshow\nkeys f7\nshow\nkeys ctrl-z\nshow\n',
                         capture_output=True, text=True, cwd=d).stdout.split('> show\n')
    tune = lambda t: t.split('> keys')[0]                  # the pattern as show lists it
    checks.append(('another take of an invented tune is another tune', len(out) == 4 and tune(out[1]) and tune(out[1]) != tune(out[2])))
    checks.append(('undo brings back the take before', len(out) == 4 and tune(out[3]) == tune(out[1])))
    # the notes are shown going in: at the 150th the pattern is partly written, and the song ends up the same
    for f in d.glob('*.BIN'): f.unlink()
    shown = subprocess.run([str(exe)], input='shot 150 MID\nkeys f2 ' + keys('acid silent night') + ' enter snap:END\nsave W1\n', capture_output=True, text=True, cwd=d).stdout
    plain = subprocess.run([str(exe)], input='acid silent night\nsave W2\n', capture_output=True, text=True, cwd=d).stdout
    grid = lambda name: sum(1 for l in scr(name)[2:21] for cell in l[4:56].split(chr(0x2502)) if cell.strip() and not cell.strip().startswith('--- .. ...'))
    checks.append(('the show is on the Pattern screen, part of the way', has('MID', 'kick         drums        bass         melody', 'writing', '(any key skips)') and grid('MID') > 0))
    checks.append(('after it the Compose screen is back', has('END', 'COMPOSE', 'a song: silent night as acid')))
    checks.append(('the song is the same with the show and without', (d / 'W1.MOD').read_bytes() == (d / 'W2.MOD').read_bytes()))
    # the opening: the rain leaves the music note and the name standing
    subprocess.run([str(exe)], input='splash 14 RAIN\nsplash WHOLE\n', capture_output=True, text=True, cwd=d)
    blocks = lambda name, rows: sum(l.count('\u2588') for l in scr(name)[rows])
    checks.append(('the opening ends with the note, the name and the bar full', blocks('WHOLE', slice(1, 11)) == 90 and blocks('WHOLE', slice(12, 17)) == 111 and has('WHOLE', 'M O D   T R A C K E R', '100%', 'SYSTEM  READY')))
    checks.append(('part of the way the rain has left part of it', 0 < blocks('RAIN', slice(1, 17)) < blocks('WHOLE', slice(1, 17)) and sum(c.isalnum() for l in scr('RAIN') for c in l) > 100))
    colours = lambda name: {(d / (name + '.BIN')).read_bytes()[i] for i in range(1, 4000, 2)}
    checks.append(('the note and the name are in several colours', {13, 9, 11, 10, 14} <= colours('WHOLE')))
    bad = 0
    for name, ok in checks:
        if not ok: bad += 1; print('screens: wrong:', name)
    print(f'screens: {len(checks)} checks of the screens, menus and boxes under scripted keys, {bad} failures')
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
    bad = language() + tracker() + script() + arranger() + effects() + devices() + screens()
    if '--model' in sys.argv:
        model('--show' in sys.argv)
    sys.exit(1 if bad else 0)
