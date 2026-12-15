#!/usr/bin/env python3
"""Training and test requests for the PasTinyTrk beat expert (BEAT.BIN).

A request is what the user typed, cleaned the way the tracker cleans it
(small letters, digits, '#' and single spaces).  The answer is one line of
edits, which BEATLANG.PAS applies to a pattern from the bank BEATS.TXT:

    fast dnb groove no hats kick on steps 0 6 and 10 with a fill
    =DNB:T160:-H:K@0,@6,@10:!FILL

    =NAME        start from that pattern of the bank
    T n          tempo in beats a minute
    K S C H O    set kick, snare, clap, closed hat, open hat: then hits
    B            set the bass; every hit has its note in front (C2, D#1)
    /p   /p+o    a hit every p steps, from step 0 or from step o
    @s           one hit on step s
    ,            more hits for the same track
    -K           take a track out
    !HALF !FILL  half time (backbeat once a bar); two snare hits at the end

A bar is 16 steps, numbered 0 to 15.  The expert never writes a style's
pattern, only its name: the patterns are data, the wording is the model's.

Three sets:  seen   trained styles, changes and wordings, fresh numbers
             combo  (style, change) pairs held out of training
             held   wordings never trained on

  python3 gen_beat.py N [seen|combo|held] [--seed S]    prints N requests as JSON lines
"""
import json, random, re, sys, zlib
from pathlib import Path

ORDER = 'TKSCHOB'
def load_bank():
    """BEATS.TXT: the patterns themselves, which the expert never writes, and the words that ask for them."""
    bank = {}; styles = {}; aliases = {}
    for ln in open(Path(__file__).resolve().parents[1] / 'BEATS.TXT'):
        if ln.strip() and not ln.startswith(';'):
            name, line, *rest = ln.strip().split(' ', 2); bank[name] = line
            words = [w.strip() for w in rest[0].split(',')] if rest else [name.lower()]
            styles[words[0]] = name; aliases[words[0]] = words[1:]
    return bank, styles, aliases


# the patterns; what a style is called in a request -> its name in the bank; its other names
BANK, STYLES, ALIASES = load_bank()
NAMES = {'K': ['kick', 'kick drum'], 'S': ['snare', 'snare drum'], 'C': ['clap', 'claps'],
         'H': ['hats', 'hi hats', 'hat', 'hihat'], 'O': ['open hats', 'open hat'], 'B': ['bass', 'bassline']}
NOTES = [n + o for o in '123' for n in ('c', 'c#', 'd', 'd#', 'e', 'f', 'f#', 'g', 'g#', 'a', 'a#', 'b')]
BEAT = '(beat|groove|rhythm|pattern|drum beat|drum pattern|loop)'
LEADS = ['(make|give me|write|play|create|i want|do|) (a |)%s ' + BEAT, '%s ' + BEAT, '%s', 'some %s',
         '(make|write|play) (me |)(a |)%s ' + BEAT, '(a |)%s ' + BEAT + ' please',
         'can you (do|make|play) a %s ' + BEAT, 'let me hear some %s', 'something like %s', '%s drums',
         'lets have a %s ' + BEAT, 'how about (a |some )%s( beat|)', '(drop|put down|start|lay down) a %s ' + BEAT,
         'i need a %s ' + BEAT]
HELD_LEADS = ['could i get a %s beat', 'time for some %s', 'play me something %s', '%s style drums', 'i feel like %s',
              'kick off a %s groove', 'we need a %s beat', 'load a %s pattern', 'show me a %s rhythm', 'go %s']
COMP_LEADS = ['', '', '', '', 'beat with ', 'make a beat with ', 'pattern with ', 'i want ', 'give me ', 'put ',
              'lets have ', 'try ', 'now ', 'a groove with ', 'use ']
HELD_COMP_LEADS = ['set ', 'i would like ', 'can i get ', 'go with ', 'next ']


def clean(s):
    """What the tracker does to a typed request before the expert sees it."""
    return ' '.join(re.sub(r'[^a-z0-9#]', ' ', s.lower()).split())


def expand(r, q):
    while '(' in q:
        q = re.sub(r'\(([^()]*)\)', lambda m: r.choice(m[1].split('|')), q, count=1)
    return ' '.join(q.split())


def parse(line):
    """A line as a list of [letter, body] items, in the order written."""
    return [[it[0], it[1:]] for it in line.split(':')]


def join(items):
    return ':'.join(k + v for k, v in items)


def put(items, key, body):
    """Replace the track where it stands, or add it at the end."""
    for it in items:
        if it[0] == key:
            it[1] = body
            return
    items.append([key, body])


def steps(r, held=False):
    n = r.choices([1, 2, 3, 4], [3, 4, 2, 1])[0]
    s = sorted(r.sample(range(16), n))
    words = [str(x) for x in s]
    shown = words[0] if n == 1 else ' '.join(words[:-1]) + ' and ' + words[-1]
    if held:
        return 'on ' + ('positions ' if n > 1 else 'position ') + shown, ','.join('@%d' % x for x in s)
    if n > 2 and r.random() < 0.4:
        shown = ' '.join(words)
    return 'on ' + ('steps ' if n > 1 else 'step ') + shown, ','.join('@%d' % x for x in s)


def rhythm(r, held=False):
    """A way of saying when a track plays, and its hits."""
    k = r.random()
    if k < 0.30:
        p = r.choice([2, 3, 4, 6, 8])
        return expand(r, 'every %d( steps|)' % p), '/%d' % p
    if k < 0.50:
        p = r.choice([2, 3, 4, 6, 8, 16]); o = r.randint(1, p - 1)
        w = '(offset|starting on)' if held else '(from|starting at|starting from|beginning at)'
        return expand(r, 'every %d( steps|) %s %d' % (p, w, o)), '/%d+%d' % (p, o)
    if k < 0.75:
        return steps(r, held)
    if k < 0.90:
        return r.choice([('on every step', '/1'), ('on every beat', '/4'), ('on the offbeat', '/4+2'),
                         ('on the offbeats', '/4+2'), ('on the backbeat', '/8+4'), ('on the one', '@0'),
                         ('once a bar', '/16'), ('on every other step', '/2')])
    b = sorted(r.sample(range(1, 5), r.choice([1, 2, 2, 3])))
    shown = str(b[0]) if len(b) == 1 else ' '.join(map(str, b[:-1])) + ' and ' + str(b[-1])
    return ('on beats ' if len(b) > 1 else 'on beat ') + shown, ','.join('@%d' % ((x - 1) * 4) for x in b)


def track(r, key, held=False):
    """A phrase that sets one track, and the track's body."""
    if key != 'B':
        ph, hits = rhythm(r, held)
        return r.choice(NAMES[key]) + ' ' + ph, hits
    parts = []; body = []
    for _ in range(r.choices([1, 2], [3, 1])[0]):
        note = r.choice(NOTES); ph, hits = rhythm(r, held)
        parts.append('%s %s' % (note, ph)); body.append(','.join(note.upper() + h for h in hits.split(',')))
    return r.choice(['bass ', 'bassline ', 'bass on ']) + ' then '.join(parts), ','.join(body)


def tempo(r, held=False):
    n = r.choice([r.randint(60, 220), r.randrange(60, 221, 5), r.randrange(60, 221, 10)])
    if held:
        return r.choice(['going at %d', '%d beats each minute', 'tempo set to %d', 'pace %d']) % n, n
    return r.choice(['at %d bpm', '%d bpm', 'at %d', 'tempo %d', 'at tempo %d', 'at %d beats per minute',
                     'running at %d', 'with tempo %d', '%d beats a minute', 'speed %d', 'at %d bpm']) % n, n


# A change to a style: its key (for holding pairs out), the track it touches, wordings, the edit item.
def gone(names):
    """The trained ways of taking a track out."""
    n = '(%s)' % '|'.join(names)
    return ['(with |)no ' + n, 'without( the| a|) ' + n, '(drop|remove|mute|skip|lose) the ' + n,
            '(leave|take) out the ' + n, 'leave the %s out' % n, n + ' off']


def gone_held(name):
    return ['kill the ' + name, 'get rid of the ' + name, 'take the %s away' % name, 'i do not want ' + name,
            'minus the ' + name]


CHANGES = [
    ('nok', 'K', gone(['kick']), '-K'),
    ('nos', 'S', gone(['snare']), '-S'),
    ('noc', 'C', gone(['clap', 'claps']), '-C'),
    ('noh', 'H', gone(['hats', 'hi hats']), '-H'),
    ('noo', 'O', gone(['open hats', 'open hat']), '-O'),
    ('nob', 'B', gone(['bass', 'bassline']) + ['drums only', 'just the drums', 'only drums'], '-B'),
    ('clap', 'C', ['with (claps|a clap)', 'add (claps|a clap)', 'plus claps', 'put claps on it', 'throw in claps',
                   'claps too'], 'C/8+4'),
    ('open', 'O', ['with open (hats|hat)', 'add open (hats|hat)', 'plus open hats', 'put open hats on it',
                   'throw in open hats', 'open hats too'], 'O/4+2'),
    ('h1', 'H', ['with (fast|busy|sixteenth|rapid|quick) hats', '(fast|busy|rapid|quick) hats'], 'H/1'),
    ('h2', 'H', ['with eighth (note |)hats', 'eighth (note |)hats'], 'H/2'),
    ('h4', 'H', ['with (quarter|slow) hats', 'quarter (note |)hats'], 'H/4'),
    ('hoff', 'H', ['with offbeat hats', 'offbeat hats'], 'H/4+2'),
    ('k4', 'K', ['with (a |)four on the floor( kick|)', 'kick on all four beats', 'with a steady kick'], 'K/4'),
    ('half', 'S', ['half time', '(in|at) half time', 'make it half time', 'with a half time feel'], '!HALF'),
    ('fill', 'F', ['with a fill', 'with a (snare|drum) fill', 'and a fill( at the end|)', 'plus a fill',
                   'end it with a fill', 'add a fill', 'fill at the end'], '!FILL'),
]
HELD_CHANGES = {
    'nok': gone_held('kick'), 'nos': gone_held('snare'), 'noc': gone_held('claps'), 'noh': gone_held('hats'),
    'noo': gone_held('open hats'), 'nob': gone_held('bass') + ['drums alone'],
    'clap': ['and some claps', 'give it claps'], 'open': ['and some open hats', 'give it open hats'],
    'h1': ['with speedy hats', 'racing hats'], 'half': ['halftime', 'with a halftime feel'],
    'fill': ['finish with a fill', 'throw in a fill'], 'k4': ['kick on each beat', 'with a kick on each beat'],
}


def held_pair(style, key):
    """About one (style, change) pair in seven is never trained on."""
    return zlib.crc32(('%s/%s' % (style, key)).encode()) % 7 == 0


def styled(r, mode):
    """A style from the bank, perhaps a tempo, perhaps changes: =NAME and the edits, in the order said."""
    while True:
        style = r.choice(list(STYLES)); items = ['=' + STYLES[style]]
        name = r.choice([style] * 3 + ALIASES.get(style, []))
        speed = r.random()
        if speed < 0.12:
            word = r.choice(['slow', 'fast']); name = word + ' ' + name
            items.append('T80' if word == 'slow' else 'T160')
        q = expand(r, r.choice(HELD_LEADS if mode == 'held' else LEADS) % name)
        if 0.12 <= speed < 0.45:
            ph, n = tempo(r, mode == 'held'); q += ' ' + ph; items.append('T%d' % n)
        want = 1 if mode == 'combo' else r.choices([0, 1, 2, 3], [4, 5, 3, 1])[0]
        used = set(); ok = True
        for _ in range(want):
            if r.random() < 0.3:      # set one track by description
                key = r.choice('KSCHOB'); ckey = 'set' + key; tk = key
                ph, body = track(r, key, mode == 'held')
                q += r.choice([' with ', ' and ', ' ']) + ph; items.append(key + body)
            else:
                ckey, tk, words, item = r.choice(CHANGES)
                if mode == 'held':
                    if ckey not in HELD_CHANGES:
                        ok = False; break
                    words = HELD_CHANGES[ckey]
                q += ' ' + expand(r, r.choice(words)); items.append(item)
            if tk in used or ((mode == 'combo') != held_pair(style, ckey) and mode != 'held'):
                ok = False; break
            used.add(tk)
        if ok:
            return q, ':'.join(items)


def composed(r, mode):
    """One to three tracks said outright, perhaps with a tempo."""
    held = mode == 'held'
    keys = r.sample('KSCHOB', r.choices([1, 2, 3], [3, 4, 3])[0])
    parts = []; items = []
    for k in keys:
        ph, body = track(r, k, held); parts.append(ph); items.append([k, body])
    q = r.choice(HELD_COMP_LEADS if held else COMP_LEADS)
    for i, ph in enumerate(parts):
        q += ('' if i == 0 else r.choice([' and ', ' ', ' then ', ' with '])) + ph
    if r.random() < 0.3:
        ph, n = tempo(r, held)
        if r.random() < 0.5:
            q += ' ' + ph; items.append(['T', str(n)])
        else:
            q = ph + ' ' + q; items.insert(0, ['T', str(n)])
    return q, join(items)


def tempo_only(r, mode):
    n = r.randint(60, 220)
    if mode == 'held':
        return r.choice(['bpm %d', 'i want %d bpm', 'switch to %d bpm', 'pace %d']) % n, 'T%d' % n
    return expand(r, r.choice(['tempo %d', '(set|change) the tempo to %d', '%d bpm', 'set tempo %d',
                               'tempo of %d( bpm|)', 'play at %d bpm', 'make the tempo %d', 'speed %d',
                               'go to %d bpm'])) % n, 'T%d' % n


def make(r, mode='seen'):
    """One request and its line.  Request at most 72 letters; both fit the 128-letter window."""
    while True:
        k = r.random()
        if mode == 'combo' or k < 0.50:
            q, a = styled(r, mode)
        elif k < 0.94:
            q, a = composed(r, mode)
        else:
            q, a = tempo_only(r, mode)
        q = clean(q)
        if len(q) <= 72 and len(q) + len(a) + 2 <= 126:
            return q, a


def resolve(line, bank=BANK):
    """An answer as a plain line: the style's pattern with the edits applied in order."""
    items = []
    for it in line.split(':'):
        if it[0] == '=':
            items = parse(bank[it[1:]])
        elif it[0] == '-':
            items = [x for x in items if x[0] != it[1]]
        elif it == '!HALF':
            for x in items:
                if x[0] in 'SC' and x[1] == '/8+4':
                    x[1] = '/16+8'
        elif it == '!FILL':
            if not any(x[0] == 'S' for x in items):
                items.append(['S', '@14,@15'])
            else:
                for x in items:
                    if x[0] == 'S':
                        x[1] += ',@14,@15'
        else:
            put(items, it[0], it[1:])
    return join(items)


def grid(line):
    """The reference meaning of an answer: tempo, and for each track 16 cells ('' or 'x' or a note)."""
    out = {'T': None}
    for key, body in parse(resolve(line)):
        if key == 'T':
            out['T'] = int(body); continue
        cells = out.setdefault(key, [''] * 16)
        for hit in body.split(','):
            m = re.fullmatch(r'([A-G]#?[1-3])?(?:/(\d+)(?:\+(\d+))?|@(\d+))', hit)
            mark = m[1] or 'x'
            if m[4] is not None:
                cells[int(m[4])] = mark
            else:
                for s in range(int(m[3] or 0), 16, int(m[2])):
                    cells[s] = mark
    return out


if __name__ == '__main__':
    args = sys.argv[1:]
    seed = int(args[args.index('--seed') + 1]) if '--seed' in args else 1
    mode = args[1] if len(args) > 1 and not args[1].startswith('--') else 'seen'
    r = random.Random(seed)
    for _ in range(int(args[0])):
        q, a = make(r, mode)
        print(json.dumps(dict(question=q, answer=a)))
