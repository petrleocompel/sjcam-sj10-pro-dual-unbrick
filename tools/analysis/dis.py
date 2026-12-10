#!/usr/bin/env python3
"""dis.py LISTING START END - print the lines of a tab-separated disassembly listing (address<TAB>text)
whose address lies in [START, END) (hex), two columns side by side. Works on files only."""
import sys
if len(sys.argv) != 4: sys.exit(__doc__)
s=int(sys.argv[2],16); e=int(sys.argv[3],16)
out=[]
for l in open(sys.argv[1]):
    p=l.rstrip('\n').split('\t')
    try: a=int(p[0],16)
    except ValueError: continue
    if s<=a<e: out.append('%05x  %s'%(a,' '.join(p[1:])))
for i in range(0,len(out),2):
    print('%-62s %s'%(out[i], out[i+1] if i+1<len(out) else ''))
