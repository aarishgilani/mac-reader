import http.server,gzip,json,sys
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self,*a): pass
    def go(self):
        b=self.rfile.read(int(self.headers.get('Content-Length') or 0))
        if self.headers.get('Content-Encoding')=='gzip' or b[:2]==b'\x1f\x8b': b=gzip.decompress(b)
        print('REQ',self.command,self.path,'UA',self.headers.get('User-Agent'),'|',b.decode('utf-8','replace'),flush=True)
        out={}
        try: out={'status':1,'results':{e['uuid']:{'result':'ok'} for e in json.loads(b).get('batch',[])}}
        except Exception: pass
        o=json.dumps(out).encode(); self.send_response(200); self.send_header('Content-Type','application/json'); self.send_header('Content-Length',str(len(o))); self.end_headers(); self.wfile.write(o)
    do_GET=do_POST=go
http.server.ThreadingHTTPServer(('127.0.0.1',8799),H).serve_forever()
