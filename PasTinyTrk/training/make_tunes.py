#!/usr/bin/env python3
"""Write TUNES.TXT, the tunes the arranger knows.  Run from PasTinyTrk."""
import re
def eighths(line):   # places of two rows, '.' holds the note before
    t=line.split(); bars=[]
    for b in range(4):
        out=[]
        for x in t[b*8:b*8+8]:
            if x=='.':
                if out: out[-1]=(out[-1][0],out[-1][1]+2)
                else: out.append(('r',2))
            else: out.append((x,2))
        bars.append(' '.join('%s:%d'%p for p in out))
    return bars
m1="e3 . e3 . e3 . . . e3 . e3 . e3 . . . e3 . g3 . c3 . . d3 e3 . . . . . . ."
m2="f3 . f3 . f3 . . f3 f3 . e3 . e3 . e3 e3 e3 . d3 . d3 . e3 . d3 . . . g3 . . ."
m4="f3 . f3 . f3 . . f3 f3 . e3 . e3 . e3 e3 g3 . g3 . f3 . d3 . c3 . . . . . . ."
J=[]
for m,ch in ((m1,'C C C C'),(m2,'F C D G'),(m1,'C C C C'),(m4,'F C G C')):
    J+=['%-3s %s'%(c,b) for c,b in zip(ch.split(),eighths(m))]
def dq(x,y,z): return f'{x}:6 {y}:2 {z}:8'
def hq(x,y): return f'{x}:8 {y}:8'
def dh(x): return f'{x}:16'
S=[('C',dq('g2','a2','g2')),('C',dh('e2')),('C',dq('g2','a2','g2')),('C',dh('e2')),
('G',hq('d3','d3')),('G',dh('b2')),('C',hq('c3','c3')),('C',dh('g2')),
('F',hq('a2','a2')),('F',dq('c3','b2','a2')),('C',dq('g2','a2','g2')),('C',dh('e2')),
('F',hq('a2','a2')),('F',dq('c3','b2','a2')),('C',dq('g2','a2','g2')),('C',dh('e2')),
('G',hq('d3','d3')),('G',dq('f3','d3','b2')),('C',dh('c3')),('C',dh('e3')),
('C','c3:6 g2:6 e2:4'),('G',dq('g2','f2','d2')),('C',dh('c2')),('C',dh('c2'))]
S=['%-3s %s'%x for x in S]
JOY=["C   c3:4 b2:3 a2:1 g2:6 f2:2","C   e2:4 d2:4 c2:6 g2:2","FG  a2:6 a2:2 b2:6 b2:2","C   c3:6 c3:2 c3:2 b2:2 a2:2 g2:2",
"C   g2:3 f2:1 e2:2 c3:2 c3:2 b2:2 a2:2 g2:2","C   g2:3 f2:1 e2:2 e2:2 e2:2 e2:2 e2:2 e2:1 f2:1","CG  g2:6 f2:1 e2:1 d2:2 d2:2 d2:2 d2:1 e2:1","GC  f2:6 e2:1 d2:1 c2:2 c3:4 a2:2",
"CG  g2:3 f2:1 e2:2 f2:2 e2:4 d2:4","C   c2:16"]
def al(c,a,b,x,y): return f'{c:3} {a}:6 {b}:2 {x}:4 {y}:4'
A=[al('C','c2','c2','c2','e2'),al('G','d2','c2','d2','e2'),al('C','c2','c2','e2','g2'),'F   a2:12 a2:4',
al('C','g2','e2','e2','c2'),al('G','d2','c2','d2','e2'),al('FG','c2','a1','a1','g1'),'C   c2:12 a2:4',
al('C','g2','e2','e2','c2'),al('G','d2','c2','d2','a2'),al('C','g2','e2','e2','g2'),'F   a2:12 a2:4',
al('C','g2','e2','e2','c2'),al('G','d2','c2','d2','e2'),al('FG','c2','a1','a1','g1'),'C   c2:16']
A=[re.sub(r'([a-g]#?)([12]):',lambda m:m[1]+str(int(m[2])+1)+':',x) for x in A]   # an octave up, where the lead sings
D=["C   g2:6 f2:2 e2:4 d2:4","C   c2:4 d2:4 e2:4 c2:4","GC  d2:2 e2:2 f2:2 d2:2 e2:6 d2:2","C   c2:4 b1:4 c2:8"]
D=D+D+["G   d2:6 e2:2 f2:4 d2:4","C   e2:6 f2:2 g2:4 d2:4","CD  e2:2 f#2:2 g2:4 a2:2 b2:2 c3:4","G   b2:4 a2:4 g2:8",
"C   g2:6 f2:2 e2:4 d2:4","C   c2:4 d2:4 e2:4 c2:4","FC  a2:2 a2:2 a2:2 a2:2 g2:6 f2:2","GC  e2:4 d2:4 c2:8"]
T=['; PasTinyTrk: the tunes the arranger knows.  All are in the public domain.',
';   =NAME tempo names | words shared with other tunes',
';   CHORD note:length ...     a bar a line; lengths in sixteenths, sixteen a bar; r is a rest',
'; CHORD is a root, or two roots for the two halves of the bar.  Tunes are in C.',
'','; Jingle Bells, the chorus (J. Pierpont, 1857)','=JINGLE 132 jingle bells, jingle | christmas, christmassy, xmas, holiday, festive']+J+[
'','; Silent Night (F. X. Gruber, 1818), each bar of three stretched to a bar of four','=SILENT 122 silent night | christmas, christmassy, xmas, holiday, festive']+S+[
'','; Joy to the World ("Antioch", arr. L. Mason, 1839)','=JOY 136 joy to the world | christmas, christmassy, xmas, holiday, festive']+JOY+[
'','; Deck the Halls (Welsh, traditional)','=DECK 134 deck the halls, deck the hall | christmas, christmassy, xmas, holiday, festive']+D+[
'','; Auld Lang Syne (Scottish, traditional)','=AULD 126 auld lang syne, auld lang | new year, new years, hogmanay']+A
G=['A  a2:4 e3:4 e3:4 d3:4', 'FG c3:4 b2:4 a2:4 g2:4', 'AD a2:4 b2:4 c3:4 d3:4', 'E  e3:12 a2:4', 'A  a2:4 e3:4 e3:4 d3:4', 'FG c3:4 b2:4 a2:4 g2:4', 'AD a2:4 b2:4 c3:4 d3:4', 'E  e3:12 e3:4', 'D  f3:4 d3:4 e3:4 f3:4', 'CA g3:4 a3:4 e3:4 d3:4', 'AE c3:4 a2:4 b2:4 c3:4', 'G  d3:8 c3:4 d3:4', 'C  e3:8 f3:4 e3:4', 'AE e3:4 d3:4 c3:4 b2:4', 'A  a2:8 c3:2 b2:2 a2:4', 'G  d3:8 c3:4 d3:4', 'CF e3:4 f3:4 g3:4 a3:4', 'AE e3:4 d3:4 c3:4 b2:4', 'A  a2:16', 'A  r:16']
T+=['','; God Rest Ye Merry, Gentlemen (English, traditional), in A minor','=GODREST 140 god rest ye merry gentlemen, god rest you merry gentlemen, god rest ye | christmas, christmassy, xmas, holiday, festive']+G
for l in T:
    if l and l[0] not in ';=': assert sum(int(x.split(':')[1]) for x in l.split()[1:])==16,l
open('TUNES.TXT','w').write('\n'.join(T)+'\n')
