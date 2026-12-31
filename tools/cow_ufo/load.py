# reads a model: the page's data file or the mod's Lua file -> {'parts':{part:{paint:{pos,nor,tri}}},'spots':..,'colours':..}
import json,os
H=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def load(f):
    p=os.path.join(H,f)
    if f.endswith('.js'):return json.loads(open(p).read().split('=',2)[-1].strip().rstrip(';'))
    import lupa
    m=lupa.LuaRuntime().execute(open(p).read())
    def c(v):
        if lupa.lua_type(v)!='table':return v
        k=list(v.keys())
        if k and all(isinstance(i,int) for i in k):return [c(v[i]) for i in range(1,len(k)+1)]
        if set(k)=={'X','Y','Z'}:return [v['X']/100,v['Y']/100,v['Z']/100]
        return {i:c(x) for i,x in v.items()}
    return c(m)
