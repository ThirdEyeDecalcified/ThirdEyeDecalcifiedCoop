"""Counts the locals live at once in each file's main body (Lua's limit is 200; one over and
the whole file fails to load). Usage: python3 tools/check_lua_locals.py <file.lua> ...
Exits 1 if any file goes over 200."""
import re,sys
def strip(src):
    out=[];i=0;n=len(src)
    while i<n:
        c=src[i]
        if src.startswith('--',i):
            m=re.match(r'--\[(=*)\[',src[i:])
            if m:
                close=']'+m.group(1)+']'; j=src.find(close,i); j=n if j<0 else j+len(close)
                out.append('\n'*src[i:j].count('\n')); i=j; continue
            j=src.find('\n',i); j=n if j<0 else j; i=j; continue
        m=re.match(r'\[(=*)\[',src[i:])
        if m:
            close=']'+m.group(1)+']'; j=src.find(close,i); j=n if j<0 else j+len(close)
            out.append(' S '+'\n'*src[i:j].count('\n')); i=j; continue
        if c in '"\'':
            j=i+1
            while j<n and src[j]!=c:
                if src[j]=='\\': j+=1
                j+=1
            out.append(' S '); i=j+1; continue
        out.append(c); i+=1
    return ''.join(out)
def analyze(path):
    src=strip(open(path,encoding='utf-8',errors='replace').read())
    toks=[]
    for ln,line in enumerate(src.split('\n'),1):
        for t in re.findall(r'[A-Za-z_][A-Za-z0-9_]*|==|~=|<=|>=|\.\.\.|\.\.|[^\sA-Za-z0-9_]',line): toks.append((t,ln))
    stack=[['func',0]]  # frames: [kind, locals]
    pending_for=None; maxmain=0; maxline=0
    def active_main():
        tot=0
        for f in stack:
            if f[0]=='func' and f is not stack[0]: return None
            tot+=f[1]
        return tot
    i=0
    while i<len(toks):
        t,ln=toks[i]
        prev=toks[i-1][0] if i else ''
        if t=='local':
            nt=toks[i+1][0]
            if nt=='function': stack[-1][1]+=1
            else:
                j=i+1; c=0
                while j<len(toks):
                    tt=toks[j][0]
                    if re.match(r'[A-Za-z_]',tt): c+=1; j+=1
                    else: break
                    if j<len(toks) and toks[j][0]=='<': j+=3
                    if j<len(toks) and toks[j][0]==',': j+=1; continue
                    break
                stack[-1][1]+=c
        elif t=='function':
            stack.append(['func',0])
        elif t=='for':
            j=i+1; names=0; generic=False
            while toks[j][0] not in ('=','in'):
                if re.match(r'[A-Za-z_]',toks[j][0]): names+=1
                j+=1
            generic=toks[j][0]=='in'
            pending_for=names+(4 if generic else 3)
        elif t=='do':
            stack.append(['block',pending_for or 0]); pending_for=None
        elif t=='then':
            stack.append(['block',0])
        elif t in ('elseif','else'):
            stack.pop(); 
            if t=='else': stack.append(['block',0])
        elif t=='repeat': stack.append(['block',0])
        elif t in ('end','until'):
            if len(stack)>1: stack.pop()
        a=active_main()
        if a is not None and a>maxmain: maxmain=a; maxline=ln
        i+=1
    return maxmain,maxline
bad=False
for p in sys.argv[1:]:
    m,l=analyze(p); print(f"{p.split('/')[-1]}: max {m} active main-body locals (at line {l})" + ("  OVER THE LIMIT" if m>200 else ""))
    bad = bad or m>200
sys.exit(1 if bad else 0)
