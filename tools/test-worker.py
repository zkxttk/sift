"""Protocol fixture only. No compiler, interpreter or student code is invoked."""
import os,sys,threading,http.server,json,base64,time,subprocess,requests
socket=sys.argv[1]
def sql(q):
    return subprocess.check_output(['mysql','--no-defaults','-uroot','-S',socket,'-N','sift-database-gpt','-e',q],text=True).strip()
def wait_for(check):
    for _ in range(120):
        if check():return
        time.sleep(.25)
    raise AssertionError('timeout')
class Fixture(http.server.BaseHTTPRequestHandler):
    count=0
    failure=False
    def log_message(self,*args):pass
    def respond(self,value):
        data=json.dumps(value).encode()
        self.send_response(200)
        self.send_header('Content-Type','application/json')
        self.send_header('Content-Length',str(len(data)))
        self.end_headers()
        self.wfile.write(data)
    def do_GET(self):
        if self.path=='/languages':
            self.respond([dict(id=54,name='C++'),dict(id=62,name='Java 21'),dict(id=71,name='Python 3')])
        else:
            number=int(self.path.split('/')[-1].split('?')[0])
            if number==4:time.sleep(2)
            if Fixture.failure:return self.respond({'status':{'id':13}})
            self.respond({'status':{'id':3},'stdout':base64.b64encode(b'3\n').decode(),'time':'0.04','memory':512})
    def do_POST(self):
        body=json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        assert body['enable_network'] is False and 'expected_output' not in body
        assert self.headers['X-Auth-Token']=='fixture'
        Fixture.count+=1
        self.respond({'token':str(Fixture.count)})
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),Fixture)
threading.Thread(target=server.serve_forever,daemon=True).start()
env={**os.environ,'JUDGE_VERIFIED':'true','JUDGE_LANGUAGES':'54,62,71','JUDGE_URL':'http://127.0.0.1:'+str(server.server_port),'JUDGE_TOKEN':'fixture'}
app=subprocess.Popen(['java','-jar','backend/target/sift-server-1.0.jar'],env=env,stdout=open('.test-run/worker.log','w'),stderr=subprocess.STDOUT)
try:
    wait_for(lambda: Fixture.count>=3)
    assert sql('select count(*) from judge_job where status=7')=='0'
    sid=sql('select min(submit_id) from judge_job where status=6')
    sql(f'update judge_job set status=8 where status=6 and submit_id<>{sid};update submit set status=8 where status=6 and id<>{sid};update queue_control set paused=0')
    wait_for(lambda: Fixture.count>=4)
    sql(f"update judge_job set lease_until=utc_timestamp()-interval 1 minute where submit_id={sid}")
    time.sleep(3)
    assert sql(f'select status from submit where id={sid}')=='7'
    wait_for(lambda: sql('select count(*) from judge_job where status in (6,7)')=='0')
    assert sql(f'select attempt from judge_job where submit_id={sid}')=='2'
    assert int(sql('select count(*) from judge_case'))>0
    Fixture.failure=True
    other=sql(f'select max(id) from submit where id<>{sid}')
    sql(f'update judge_job j join submit s on s.id=j.submit_id and s.version_no=j.version_no set s.status=6,j.status=6 where s.id={other}')
    wait_for(lambda: sql(f'select status from submit where id={other}')=='8')
    assert sql(f'select max(attempt) from judge_job where submit_id={other}')=='3'
    print('PASS fixture only: pause, claim, expired lease, stale result, retry, finalization')
finally:
    app.terminate()
    app.wait(timeout=30)
    server.shutdown()
