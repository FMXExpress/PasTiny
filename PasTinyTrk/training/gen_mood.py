#!/usr/bin/env python3
"""Requests and answers for the PasTinyTrk mood expert (MOOD.BIN).

The arranger invents a tune by rule.  The mood expert reads the sentence and
chooses what the rules start from, as one short line:

    P6:R1:T78      P 0..8  the chord progression (TRKARR.Progs)
                   R 1..3  how busy the tune is: long notes, mixed, short notes
                   T       the tempo, 60 to 220

A mood word gives all three; "fast", "slow", "busy", "simple" and a tempo in
the sentence change one of them.  With no mood word the answer is P1:R2:T128.

  make(r, mode): 'seen'   mood words and wordings that are trained
                 'word'   mood words kept out of training (a synonym the
                          expert never saw: does it know what it means?)
                          With ALLWORDS=1 in the environment they are trained too.
                 'lead'   trained mood words in wordings kept out of training
"""
import os, random, re, sys

#        name        P  R  T    trained words                                        held-out words
MOODS = [('happy',     1, 2, 126, 'happy cheerful joyful sunny bright upbeat merry jolly', 'glad cheery'),
         ('bouncy',    3, 3, 132, 'bouncy playful funny silly cute fun', 'goofy quirky'),
         ('calm',      2, 1, 84,  'calm gentle peaceful soft dreamy relaxing chill mellow sleepy', 'soothing tranquil'),
         ('sad',       6, 1, 78,  'sad melancholy lonely blue tearful heartbroken sorrowful', 'gloomy mournful'),
         ('dark',      8, 3, 140, 'dark evil sinister scary angry aggressive menacing spooky', 'creepy ominous'),
         ('epic',      5, 2, 134, 'epic heroic triumphant huge powerful mighty glorious', 'majestic grand'),
         ('classical', 0, 2, 100, 'classical canon wedding baroque elegant stately noble', 'regal graceful'),
         ('hopeful',   4, 2, 120, 'hopeful uplifting warm tender sweet romantic loving', 'heartfelt wistful'),
         ('strange',   7, 1, 96,  'mysterious strange eerie haunting cold icy wintry frosty', 'ghostly misty')]
NEUTRAL = (1, 2, 128)
ALL = bool(os.environ.get('ALLWORDS'))    # the expert that ships is trained on the held-out words too
STYLES = ['', '', '', 'acid ', 'techno ', 'house ', 'trance ', 'edm ', 'dance ', 'disco ', 'synthwave ']
THING = '(song|tune|track|music|melody|piece|one|)'
LEADS = ['(play|write|make|give) me (a|some|something) %s ' + THING, '(a|some) %s ' + THING, '%s ' + THING,
         'i want (a|something) %s ' + THING, '(make|write|play) (a|something) %s ' + THING, 'something %s',
         '%s (christmas|winter|holiday|) ' + THING]
HELD_LEADS = ['could you do a %s ' + THING, 'i am in the mood for something %s', 'how about a %s ' + THING,
              'surprise me with a %s ' + THING, 'let us hear a %s ' + THING]
CHANGES = [('', None, None), ('', None, None), ('', None, None),
           ('(but |and |that is |)(fast|quick|energetic|driving)', 150, 3), ('(but |and |that is |)(slow|slower|laid back)', 80, None),
           ('(but |and |with a |)busy( tune|)', None, 3), ('(but |and |)(simple|sparse)', None, 1)]
TEMPI = ['at %d bpm', '%d bpm', 'tempo %d', 'at %d']


def clean(s):
    return ' '.join(re.sub(r'[^a-z0-9#]', ' ', s.lower()).split())


def expand(r, q):
    while '(' in q:
        q = re.sub(r'\(([^()]*)\)', lambda m: r.choice(m[1].split('|')), q, count=1)
    return ' '.join(q.split())


def make(r, mode='seen'):
    while True:
        if mode == 'seen' and r.random() < 0.08:
            word, (p, f, t) = '', NEUTRAL
        else:
            _, p, f, t, seen, held = r.choice(MOODS)
            word = r.choice((held if mode == 'word' else seen + ' ' + held if ALL else seen).split())
        q = r.choice(HELD_LEADS if mode == 'lead' else LEADS) % (word + ' ' + r.choice(STYLES))
        text, t2, f2 = r.choice(CHANGES)
        if text: q += ' ' + text
        if t2: t = t2
        if f2: f = f2
        if r.random() < 0.3:
            t = r.randrange(60, 221); q += ' ' + r.choice(TEMPI) % t
        q = clean(expand(r, q))
        if q and len(q) <= 72:
            return q, 'P%d:R%d:T%d' % (p, f, t)


if __name__ == '__main__':
    r = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    for _ in range(int(sys.argv[1]) if len(sys.argv) > 1 else 12):
        print('%s\t%s' % make(r, sys.argv[3] if len(sys.argv) > 3 else 'seen'))
