#!/usr/bin/env python3
"""Score MOOD.BIN in the integer engine: python3 tests/test_mood.py [N]   (needs ./MOODHOST built).

Three sets (training/gen_mood.py): trained words and wordings, mood words kept
out of training, trained words in wordings kept out of training.  For each,
how often the whole line is right, and how often each of its three parts is."""
import random, subprocess, sys
from pathlib import Path
root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'training'))
import gen_mood
n = int(sys.argv[1]) if len(sys.argv) > 1 else 300
for flag in ([], ['/NOGUIDE']):
    print('guided writing', 'off' if flag else 'on')
    for mode, what in (('seen', 'trained words and wordings'), ('word', 'mood words never trained on'), ('lead', 'wordings never trained on')):
        r = random.Random(77); pairs = [gen_mood.make(r, mode) for _ in range(n)]
        out = subprocess.run([str(root / 'MOODHOST'), str(root / 'MOOD.BIN')] + flag, input='\n'.join(q for q, _ in pairs) + '\n',
                             capture_output=True, text=True).stdout.splitlines()
        got = [l.split(' -> ')[1] if ' -> ' in l else '' for l in out]
        part = lambda i: sum(g.split(':')[i:i + 1] == a.split(':')[i:i + 1] for g, (_, a) in zip(got, pairs))
        print('  %-28s right %3d of %d   chords %3d  feel %3d  tempo %3d' % (what, sum(g == a for g, (_, a) in zip(got, pairs)), n, part(0), part(1), part(2)))
