import re,sys
src=open(sys.argv[1],encoding='utf-8',errors='replace').read()
i=0;n=len(src);line=1;toks=[]
while i<n:
    c=src[i]
    if c=='\n': line+=1;i+=1;continue
    if src.startswith('--',i):
        m=re.match(r'--\[(=*)\[',src[i:])
        if m:
            e=src.find(']'+m.group(1)+']',i); seg=src[i:e]; line+=seg.count('\n'); i=e+len(m.group(1))+2; continue
        e=src.find('\n',i); i=n if e<0 else e; continue
    m=re.match(r'\[(=*)\[',src[i:])
    if m:
        e=src.find(']'+m.group(1)+']',i); line+=src[i:e].count('\n'); i=e+len(m.group(1))+2; continue
    if c in '"\'':
        j=i+1
        while j<n and src[j]!=c:
            if src[j]=='\\': j+=1
            if src[j]=='\n': line+=1
            j+=1
        i=j+1; continue
    m=re.match(r'[A-Za-z_][A-Za-z0-9_]*',src[i:])
    if m:
        w=m.group(0); prev=src[i-1] if i else ''
        if prev not in '.:': toks.append((w,line))
        i+=len(w); continue
    i+=1
stack=[]
for w,l in toks:
    if w in('function','if','do','repeat'): stack.append((w,l))
    elif w in ('end','until'):
        if not stack: print('extra',w,'at',l); continue
        stack.pop()
for s in stack: print('unclosed',s)
