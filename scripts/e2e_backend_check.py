import json, urllib.request, threading, datetime, sys
B='http://localhost:5000/api/v1'
def call(m, p, body=None, tok=None, lang='en'):
    h={'Content-Type':'application/json','Accept-Language':lang}
    if tok: h['Authorization']='Bearer '+tok
    r=urllib.request.Request(B+p, data=json.dumps(body).encode() if body is not None else None, headers=h, method=m)
    try:
        with urllib.request.urlopen(r) as x: t=x.read(); return x.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t=e.read()
        try: return e.code, json.loads(t)
        except Exception: return e.code, t[:200]
res=[]
def check(name, ok, extra=''):
    res.append(ok); print(('PASS ' if ok else 'FAIL ')+name, extra)
def login(e,p): 
    s,d=call('POST','/auth/login',{'email':e,'password':p}); return s,d
s,d=login('Mohsen.Ayman@marmah90.com','TempPass123'); check('admin login',s==200 and d['data']['user']['role'] in ('Admin',1,'admin'), d['data']['user']['role'] if s==200 else d)
adm=d['data']['accessToken']
s,d=call('POST','/auth/login',{'email':'Mohsen.Ayman@marmah90.com','password':'wrong'}); check('bad password rejected',s in (400,401),str(s))
# player register
em=f'e2e{datetime.datetime.now().strftime("%H%M%S")}@example.test'
s,d=call('POST','/auth/register',{'fullName':'E2E Player','phone':'01012345678','email':em,'password':'Passw0rd!','preferredLanguage':'En'}); check('register',s in (200,201),str(s)+str(d)[:150])
tok=d['data']['accessToken']; ref=d['data']['refreshToken']
s,d=call('POST','/auth/register',{'fullName':'Dup','phone':'01012345679','email':em,'password':'Passw0rd!'}); check('duplicate email rejected',s>=400,str(s)+str(d)[:100])
s,d=call('POST','/auth/refresh',{'refreshToken':ref}); check('refresh rotation',s==200); tok=d['data']['accessToken']; ref2=d['data']['refreshToken']
s,d=call('POST','/auth/refresh',{'refreshToken':ref}); check('old refresh token rejected',s>=400,str(s))
s,d=call('GET','/me',tok=tok); check('GET /me',s==200 and d['data']['email']==em)
s,d=call('PUT','/me',{'fullName':'E2E Renamed','phone':'01012345678','preferredLanguage':'Ar'},tok=tok); check('PUT /me',s==200,str(s)+str(d)[:100])
s,d=call('GET','/pitch',tok=tok); check('pitch',s==200,json.dumps(d['data'])); pitch=d['data']
today=pitch['todayBusinessDate']; 
s,d=call('GET',f'/slots/days?from={today}&to={(datetime.date.fromisoformat(today)+datetime.timedelta(days=13)).isoformat()}',tok=tok); check('slots/days',s==200 and len(d['data'])>0,str(len(d['data'])))
days=d['data']
s,d=call('GET',f'/slots?date={today}',tok=tok); check('slots for today',s==200,str(len(d['data']))+' slots'); 
# find an available slot on a later day
target=None
for day in days:
    if day['availableCount']>3:
        s,d=call('GET',f'/slots?date={day["date"]}',tok=tok); av=[x for x in d['data'] if x['status']=='Available']
        if len(av)>3: target=av; break
print('target day slots', len(target))
s1,s2,s3,s4=target[0],target[1],target[2],target[3]
s,d=call('POST','/bookings',{'slotId':s1['id']},tok=tok); check('hold',s in (200,201),str(s)+str(d)[:200]); b=d['data']; print('  hold expires',b['holdExpiresAt'],'canCancelUntil',b.get('canCancelUntil'))
s,d=call('POST','/bookings',{'slotId':s2['id']},tok=tok); check('second active hold blocked',s>=400 and d.get('errorCode')=='ACTIVE_HOLD_EXISTS',str(s)+str(d.get('errorCode')))
s,d=call('GET',f'/slots?date={days[0]["date"]}',tok=tok)
s,d=call('POST',f'/bookings/{b["id"]}/confirm',tok=tok); check('confirm',s==200 and d['data']['status']=='Confirmed',str(s)+str(d)[:150])
s,d=call('GET','/bookings/mine?scope=upcoming',tok=tok); check('mine upcoming',s==200 and any(x['id']==b['id'] for x in d['data']))
s,d=call('GET',f'/bookings/{b["id"]}',tok=tok); check('booking details',s==200)
# other user cannot see
em2=em.replace('e2e','e2f'); s,d=call('POST','/auth/register',{'fullName':'Other','phone':'01012345670','email':em2,'password':'Passw0rd!'}); tok2=d['data']['accessToken']
s,d=call('GET',f'/bookings/{b["id"]}',tok=tok2); check("other player cannot read my booking",s in (403,404),str(s))
s,d=call('DELETE',f'/bookings/{b["id"]}',tok=tok2); check("other player cannot cancel my booking",s in (403,404),str(s))
s,d=call('POST','/bookings',{'slotId':s1['id']},tok=tok2); check('booked slot cannot be held',s>=400 and d.get('errorCode')=='SLOT_NOT_AVAILABLE',str(s)+str(d.get('errorCode')))
s,d=call('DELETE',f'/bookings/{b["id"]}',tok=tok); check('player cancel inside window',s==200,str(s)+str(d)[:150])
s,d=call('POST','/bookings',{'slotId':s1['id']},tok=tok2); check('slot free again after cancel',s in (200,201),str(s)); 
if s in (200,201): call('DELETE',f'/bookings/{d["data"]["id"]}',tok=tok2)
# limits: upcoming limit 3 (confirmed)
ids=[]
for sl in target[:4]:
    s,d=call('POST','/bookings',{'slotId':sl['id']},tok=tok)
    if s in (200,201):
        sc,dc=call('POST',f'/bookings/{d["data"]["id"]}/confirm',tok=tok); ids.append((sl['id'],sc,d['data']['id']))
    else: ids.append((sl['id'],s,d.get('errorCode') if isinstance(d,dict) else d))
print('  limit sequence',[(x[1],x[2] if x[1]>=400 else 'ok') for x in ids])
check('3 upcoming limit enforced (4th rejected BOOKING_LIMIT_REACHED)', ids[3][1]>=400 and ids[3][2]=='BOOKING_LIMIT_REACHED')
# arabic message
s,d=call('POST','/bookings',{'slotId':target[3]['id']},tok=tok,lang='ar'); print('  ar message:',d.get('message') if isinstance(d,dict) else d)
# race: 8 players hold same slot
toks=[]
for i in range(8):
    s,d=call('POST','/auth/register',{'fullName':f'Racer {i}','phone':f'0101111000{i}','email':f'race{i}{em}','password':'Passw0rd!'}); toks.append(d['data']['accessToken'])
slot=[x for x in call('GET',f'/slots?date={days[-1]["date"]}',tok=tok)[1]['data'] if x['status']=='Available'][0]
out=[]
def go(t): out.append(call('POST','/bookings',{'slotId':slot['id']},tok=t))
th=[threading.Thread(target=go,args=(t,)) for t in toks]; [t.start() for t in th]; [t.join() for t in th]
wins=[o for o in out if o[0] in (200,201)]; print('  race statuses',sorted(o[0] for o in out))
check('double-booking race: exactly one winner of 8',len(wins)==1)
# admin
s,d=call('GET',f'/admin/schedule?date={today}',tok=adm); print('  admin schedule',s,str(d)[:100])
s,d=call('GET','/admin/slots?date='+today,tok=adm); print('  admin slots',s)
s,d=call('GET','/admin/schedule?date='+today,tok=tok); check('player forbidden on admin',s==403,str(s))
s,d=call('GET','/admin/users?q=e2e',tok=adm); check('admin users list with bookingsCount',s==200 and 'bookingsCount' in json.dumps(d),str(s)+json.dumps(d)[:200])
s,d=call('GET','/admin/settings',tok=adm); check('admin settings get',s==200); settings=d['data']; print('  settings',json.dumps(settings)[:300])
s,d=call('GET','/admin/bookings?date='+days[-1]['date'],tok=adm); check('admin bookings list',s==200)
# admin create booking for customer
fresh=[x for x in call('GET',f'/slots?date={days[-2]["date"]}',tok=tok)[1]['data'] if x['status']=='Available'][0]
s,d=call('POST','/admin/bookings',{'slotId':fresh['id'],'customerName':'Walk In','customerPhone':'01099998888'},tok=adm); check('admin books for customer',s in (200,201),str(s)+str(d)[:200])
if s in (200,201):
    bid=d['data']['id']
    s,d=call('DELETE',f'/admin/bookings/{bid}',{'reason':'test'},tok=adm); check('admin cancels with reason',s==200,str(s)+str(d)[:150])
s,d=call('POST','/admin/slots',{'startsAt':'2026-12-20T20:00:00Z','endsAt':'2026-12-20T21:30:00Z','price':200},tok=adm); print('  admin create slot',s,str(d)[:200])
s,d=call('POST','/me/devices',{'fcmToken':'tok123','platform':'Android'},tok=tok); check('register device',s in (200,201,204),str(s))
s,d=call('DELETE','/me/devices/tok123',tok=tok); check('unregister device',s in (200,204),str(s))
s,d=call('POST','/auth/logout',{'refreshToken':ref2},tok=tok); check('logout',s in (200,204),str(s))
print('\n%d/%d passed'%(sum(res),len(res)))
