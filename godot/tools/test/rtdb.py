import json,threading,time,sys,queue
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
T={};L=threading.Lock();S=[];ST={"n":0,"up":0,"down":0}
def ts(v):
    if isinstance(v,dict):
        if v=={".sv":"timestamp"}: return int(time.time()*1000)
        r={k:ts(x) for k,x in v.items()}; r={k:x for k,x in r.items() if x is not None}
        return r or None
    return v
def get(p):
    n=T
    for k in [x for x in p.split('/') if x]:
        if not isinstance(n,dict) or k not in n: return None
        n=n[k]
    return n
def put(p,v):
    global T
    ks=[x for x in p.split('/') if x]; v=ts(v)
    if not ks: T=v or {}; return
    n=T; st=[]
    for k in ks[:-1]:
        if not isinstance(n.get(k),dict):
            if v is None: return
            n[k]={}
        st.append((n,k)); n=n[k]
    if v is None: n.pop(ks[-1],None)
    else: n[ks[-1]]=v
    for a,k in reversed(st):
        if a[k]=={}: del a[k]
def note(p):
    p='/'.join(x for x in p.split('/') if x)
    for sp,q in list(S):
        if p==sp or p.startswith(sp+'/'): q.put(('put',p[len(sp):] or '/',get(p)))
        elif sp.startswith(p): q.put(('put','/',get(sp)))
class H(BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def log_message(s,*a): pass
    def path_(s): return s.path.split('?')[0].replace('.json','').strip('/')
    def ans(s,v,code=200):
        b=json.dumps(v).encode()
        if 'print=silent' in s.path and code==200: s.send_response(204); s.end_headers(); return
        s.send_response(code); s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def body(s):
        n=int(s.headers.get('Content-Length',0)); ST['n']+=1; ST['up']+=n; time.sleep(LAT); return json.loads(s.rfile.read(n) or b'null')
    def do_PUT(s):
        v=s.body(); p=s.path_()
        with L: put(p,v); note(p)
        s.ans(v)
    def do_POST(s):
        v=s.body(); k='-%015d%03d'%(time.time()*1e6,ST['n']%1000); p=s.path_()+'/'+k
        with L: put(p,v); note(p)
        s.ans({"name":k})
    def do_PATCH(s):
        v=s.body(); p=s.path_()
        if p.startswith('market/listings/') and 'sold' in v:
            c=get(p)
            if not c or 'sold' in c: return s.ans({'error':'Permission denied'},401)
        with L:
            for k,x in v.items(): put(p+'/'+k,x)
            for k in v: note(p+'/'+k)
        s.ans(v)
    def do_DELETE(s):
        s.body(); p=s.path_()
        with L: put(p,None); note(p)
        s.ans(None)
    def do_GET(s):
        p=s.path_()
        if p=='_stat': return s.ans(ST)
        if 'event-stream' not in s.headers.get('Accept',''):
            s.body()
            import urllib.parse as U
            q=U.parse_qs(s.path.split('?')[1] if '?' in s.path else '')
            with L: v=get(p)
            if 'orderBy' in q and isinstance(v,dict):
                o=json.loads(q['orderBy'][0]); val=(lambda k:k) if o=='$key' else (lambda k:(v[k] or {}).get(o))
                assert o in ('$key','at','sold','level'),q
                ks=sorted(v,key=lambda k:(val(k) is not None,str(type(val(k))),val(k) if val(k) is not None else 0,k))
                if 'equalTo' in q: ks=[k for k in ks if val(k)==json.loads(q['equalTo'][0])]
                if 'startAfter' in q: a=json.loads(q['startAfter'][0]); ks=[k for k in ks if val(k)>a]
                if 'limitToLast' in q: ks=ks[-int(q['limitToLast'][0]):]
                if 'limitToFirst' in q: ks=ks[:int(q['limitToFirst'][0])]
                v={k:v[k] for k in ks} or None
            s.ans(v); return
        if 'ns=' not in s.path:
            s.send_response(307); s.send_header('Location','http://127.0.0.1'+s.path+'&ns=x'); s.send_header('Content-Length','0'); s.end_headers(); return
        q=queue.Queue()
        with L: S.append((p,q)); q.put(('put','/',get(p)))
        s.send_response(200); s.send_header('Content-Type','text/event-stream'); s.send_header('Transfer-Encoding','chunked'); s.end_headers()
        try:
            while True:
                try: e,pp,v=q.get(timeout=30); t='event: %s\ndata: %s\n\n'%(e,json.dumps({"path":pp,"data":v}))
                except queue.Empty: t='event: keep-alive\ndata: null\n\n'
                b=t.encode(); ST['down']+=len(b); s.wfile.write(b'%x\r\n'%len(b)+b+b'\r\n'); s.wfile.flush()
        except Exception: pass
        S.remove((p,q)); s.close_connection=True
T['quests']={'q1':{'name':'骨の海','desc':'みんなで敵を倒す','metric':'kill','goal':30,'min':5,'gold':500,'title':'骨拾い','order':1},'q2':{'name':'次','desc':'主を倒す','metric':'boss','goal':3,'min':1,'gold':900,'title':'主狩り','order':2,'after':['q1']}}
LAT=0.04;REDIR=False
ThreadingHTTPServer(('127.0.0.1',8099),H).serve_forever()
