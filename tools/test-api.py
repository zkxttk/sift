import uuid,requests,time,sys,subprocess,os,datetime
url="http://127.0.0.1:18089/api/v1"
pw=os.environ["SIFT_ADMIN_PASSWORD"]
def sql(query):
    return subprocess.check_output(["mysql","--no-defaults","-uroot","-S",sys.argv[1],"--init-command=SET time_zone=\'+00:00\'","-N","sift-database-gpt","-e",query],text=True).strip()
class Client:
    def __init__(self):
        self.s=requests.Session()
        self.csrf()
    def csrf(self):
        d=self.call('GET','auth/csrf')
        self.s.headers[d['headerName']]=d['token']
    def call(self,m,p,status=200,**body):
        r=self.s.request(m,url+'/'+p,json=body if body else None,timeout=10)
        assert r.status_code==status,(m,p,r.status_code,r.text[:240])
        return r.json()['data']
    def login(self,user):
        self.me=self.call('POST','auth/login',identifier=user,password=pw)
        self.csrf()
a,b,t=Client(),Client(),Client()
a.login('admin')
def user(name,sid,role=0):
    return dict(name=name,username=name,nickname=name,password=pw,school='S',**({'teacherId':sid,'role':role} if role else {'stuId':sid}))
uid=b.call('POST','auth/register',**user('alice','001'))['id']
b.call('POST','auth/register',409,**user('other','001'))
assert sql("select count(*) from user where username='other'")=='0'
for status in (401,401,423): b.call('POST','auth/login',status,identifier='001',password='incorrect')
sql("update user set locked_until=now()-interval 1 second where username='alice'")
b.login('001')
b.call('GET','users',403)
a.call('POST','users',**user('teach','01',1))
t.login('teach')
gid=t.call('POST','teams',name='Test',studentIds=[])['id']
g='teams/'+str(gid)
aid=b.call('POST',g+'/applications')['id']
t.call('PUT',g+'/applications/'+str(aid),state='APPROVED')
assert t.call('GET',g+'/members')['total']==1
print('PASS account, role, team',flush=True)
problem=dict(title='A+B',statement='求和',difficulty=1,timeMs=2000,memoryMb=512,samples=[dict(input='1 2',output='3')],tagIds=[],isPublic=False)
pid=t.call('POST','problems',**problem)['id']
p='problems/'+str(pid)
b.call('GET',p,404)
b.call('GET',p+'/cases',403)
a.call('PUT',p+'/cases',cases=[dict(seq=1,input='3 4',output='7')])
problem['isPublic']=True
t.call('PUT',p,**problem)
assert Client().call('GET','problems')['total']==1
assert b.call('GET',p)['samples'][0]['output']=='3'
sub=dict(requestId=str(uuid.uuid4()),problemId=pid,kind='PRACTICE',lang=1,source='public class Main {}')
sid=b.call('POST','submissions',202,**sub)['id']
assert b.call('POST','submissions',202,**sub)['id']==sid
b.call('POST','submissions',429,**{**sub,'requestId':str(uuid.uuid4())})
assert sql(f"select count(*) from judge_job where submit_id={sid}")=='1'
a.call('GET',f'submissions/{sid}/source',403)
assert b.call('GET',f'submissions/{sid}')['status']==6
assert b.call('GET',f'stats/users/{uid}')['totals']['submissions']==0
a.call('GET','monitor/summary')
a.call('PUT','monitor/queue',paused=True,reason='test')
print('PASS problem, queue, ownership, stats',flush=True)
def date(m):
    return (datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(minutes=m)).isoformat()
contest=dict(title='Round',description='demo',groupId=gid,visibility='PRIVATE',registerBeginTime=date(-5),registerEndTime=date(5),contestBeginTime=date(6),contestEndTime=date(75),languages=[1],problems=[dict(problemId=pid,seq=1)],frozenTime=10,makeupOpen=False)
cid=t.call('POST','contests',**contest)['id']
c=f'contests/{cid}'
t.call('POST',c+'/actions',action='PUBLISH')
assert t.call('GET','contests')['items'][0]['phase']=='REGISTERING'
a.call('PUT','admin/'+c+'/rating',isRated=True,ratingLimit=1600)
b.call('POST',c+'/registrations')
t.call('PUT',c+f'/registrations/{uid}',state='APPROVED')
b.call('DELETE',g+f'/members/{uid}',409)
sql("update contest set register_begin_time=now()-interval 1 hour,register_end_time=now()-interval 40 minute,contest_begin_time=now()-interval 30 minute,contest_end_time=now()+interval 5 minute;update submit set submit_time=now()-interval 1 minute")
assert b.call('GET',c+'/board')['frozen']
sub.update(requestId=str(uuid.uuid4()),kind='CONTEST',contestId=cid)
s=b.call('POST','submissions',202,**sub)['id']
# Explicit DB fixture for scoring, never executed as student code
sql(f"update submit set status=0,submit_time=now()-interval 2 minute where id={s};update judge_job set status=0 where submit_id={s}")
assert b.call('GET',c+'/board')['rows'][0]['solved']==0
assert a.call('GET',c+'/board')['rows'][0]['solved']==1
a.call('POST',c+'/actions',action='END')
time.sleep(7)
assert b.call('GET','me/ratings')['items'][0]['ratingReason']=='TOO_FEW'
assert t.call('GET',g+'/members')['items'][0]['points']==10
report=b.call('GET',f'stats/users/{uid}')
assert report['totals']['solved']==1 and report['series'][1]['points'][0]['value']==1,report
assert b.call('GET',f'stats/users/{uid}?difficulty=2')['totals']['submissions']==0
assert b.call('GET',f'stats/users/{uid}?difficulty=1&contestId={cid}')['items'][0]['accepted']==1
a.call('PUT',c+f'/registrations/{uid}',state='INVALID',reason='test')
assert t.call('GET',g+'/members')['items'][0]['points']==0
a.call('POST',f'submissions/{s}/rejudge',reason='test')
assert b.call('GET',f'submissions/{s}')['versionNo']==2
a.call('POST','announcements',requestId=str(uuid.uuid4()),content='test')
assert b.call('GET','messages/unread-count')['count']>0
b.call('PUT','messages/read-all')
assert b.call('GET','messages/unread-count')['count']==0
assert t.call('GET',f'stats/teams/{gid}')['members'][0]['points']==0
assert b.call('GET',f'stats/contests/{cid}')['totals']['submissions']==0
assert b.call('GET',f'stats/problems/{pid}')['totals']['submissions']==0
print('PASS contest, freeze, scoring, rejudge, messages')
import io,zipfile
template=a.s.get(url+'/problems/import').content
bad=io.BytesIO()
with zipfile.ZipFile(io.BytesIO(template)) as z,zipfile.ZipFile(bad,'w') as out:
    for k in z.namelist():
        if not k.endswith('hidden/1.out'): out.writestr(k,z.read(k))
for body,expected in [(bad.getvalue(),0),(template,1)]:
    result=a.s.post(url+'/problems/import',files={'file':('a.zip',body)}).json()
    assert result['data']['successCount']==expected,result
assert sql("select count(*) from problem")=='2'
assert a.s.get(url+'/problems/export?ids='+str(pid)+'&includeCases=true').content.startswith(b'PK')
assert a.s.get(url+'/'+c+'/export?format=xlsx').content.startswith(b'PK')
print('PASS problem import/export, missing output, board export')
