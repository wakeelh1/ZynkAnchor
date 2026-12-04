"""Replays the exact calls the Flutter app makes and checks the JSON keys it reads.
Run:  python smoke_test.py            (uses a temporary SQLite database)
"""
import os, tempfile

os.environ['DATABASE_URL'] = 'sqlite:///' + os.path.join(tempfile.mkdtemp(), 't.db')
os.environ['SEED_DEMO'] = '1'

from cryptography.hazmat.primitives.asymmetric import rsa  # noqa: E402
from cryptography.hazmat.primitives import serialization  # noqa: E402
_k = rsa.generate_private_key(public_exponent=65537, key_size=2048)
_PRIV = _k.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                         serialization.NoEncryption()).decode()
_PUB = _k.public_key()

from backend.app import app  # noqa: E402

c = app.test_client()
fails = []


def check(name, cond, extra=''):
    print(('PASS ' if cond else 'FAIL ') + name + (f'  {extra}' if not cond else ''))
    if not cond:
        fails.append(name)


def call(method, url, body=None, token=None):
    h = {'Authorization': f'Bearer {token}'} if token else {}
    r = getattr(c, method)(url, json=body, headers=h) if body is not None else getattr(c, method)(url, headers=h)
    return r.status_code, (r.get_json(silent=True) or {})


def login(email):
    s, d = call('post', '/api/auth/login', {'email': email, 'password': 'Demo@1234'})
    check(f'login {email}', s == 200 and d.get('token') and isinstance(d['user']['id'], int), d)
    return d['token']


check('health', call('get', '/api/health')[0] == 200)
T, S, A = login('teacher@workshop.app'), login('student@workshop.app'), login('admin@workshop.app')

s, d = call('get', '/api/auth/profile', token=T)
check('profile (auto-login)', s == 200 and d['user']['role'] == 'teacher', d)
s, d = call('put', '/api/auth/profile', {'theme': 'dark'}, T)
check('theme update', s == 200 and d['user']['theme'] == 'dark', d)

s, d = call('post', '/api/auth/register', {'name': 'New Kid', 'email': 'kid@school.org', 'password': 'secret12', 'role': 'student'})
check('register', s == 201 and d.get('token'), d)
s, d = call('post', '/api/auth/register', {'name': 'Hacker', 'email': 'h@school.org', 'password': 'secret12', 'role': 'admin'})
check('register as admin is downgraded to student', d['user']['role'] == 'student', d)

s, d = call('post', '/api/auth/change-password', {'old_password': 'secret12', 'new_password': 'secret34'}, d['token'])
check('change-password (old_password key)', s == 200, d)

s, d = call('post', '/api/classrooms', {'name': 'Math 101', 'description': 'algebra'}, T)
check('create classroom (name key)', s == 201 and d['classroom']['name'] == 'Math 101' and d['classroom']['join_code'], d)
cid, code = d['classroom']['id'], d['classroom']['join_code']

s, d = call('get', '/api/classrooms', token=S)
cl = d['classrooms']
check('classrooms list has Flutter keys', s == 200 and all(k in cl[0] for k in ['id', 'name', 'join_code', 'created_by', 'member_count']), cl)

s, d = call('post', '/api/classrooms/join', {'join_code': code}, S)
check('join classroom (join_code key)', s == 200, d)
s, d = call('get', f'/api/classrooms/{cid}/members', token=S)
check('members', s == 200 and len(d['members']) == 2 and 'name' in d['members'][0], d)

s, d = call('post', f'/api/classrooms/{cid}/announcements', {'content': 'Hello class'}, T)
check('post announcement (content key)', s == 201, d)
s, d = call('get', f'/api/classrooms/{cid}/announcements', token=S)
a = d['announcements'][0]
check('announcements keys', a['content'] == 'Hello class' and a['author_name'] == 'Teacher Demo' and a['created_at'], a)

s, d = call('post', '/api/assignments', {'classroom_id': cid, 'title': 'HW1', 'description': 'd', 'max_points': 50, 'due_date': '2026-12-20T10:00:00.000'}, T)
check('create assignment (due_date key)', s == 201, d)
aid = d['assignment']['id']

s, d = call('get', f'/api/assignments/classroom/{cid}', token=S)
check('assignment list keys', s == 200 and d['assignments'][0]['due_date'] and d['assignments'][0]['max_points'] == 50, d)

s, d = call('post', f'/api/assignments/{aid}/submit', {'content': 'my answer'}, S)
check('submit (content key)', s == 200 and d['submission']['content'] == 'my answer', d)
s, d = call('get', f'/api/assignments/classroom/{cid}', token=S)
check('student sees submission_status', d['assignments'][0]['submission_status'] == 'submitted', d)

s, d = call('get', f'/api/assignments/{aid}/submissions', token=T)
sub = d['submissions'][0]
check('submissions list keys', s == 200 and sub['student_name'] == 'Student Demo' and sub['content'] == 'my answer' and sub['grade'] is None, d)

s, d = call('post', f'/api/assignments/grade/{sub["id"]}', {'grade': 45, 'feedback': 'good'}, T)
check('grade (grade key, /grade/<id> route)', s == 200 and d['submission']['grade'] == 45, d)
s, d = call('post', f'/api/assignments/grade/{sub["id"]}', {'grade': 99, 'feedback': 'x'}, T)
check('grade above max rejected', s == 400, d)
s, d = call('get', f'/api/assignments/classroom/{cid}', token=S)
x = d['assignments'][0]
check('student sees grade + feedback', x['submission_status'] == 'graded' and x['grade'] == 45 and x['feedback'] == 'good', x)

s, d = call('post', '/api/meetings', {'classroom_id': cid, 'title': 'Instant Meeting', 'is_instant': True}, T)
check('instant meeting has jitsi_url', s == 201 and d['meeting']['jitsi_url'].startswith('https://meet.jit.si/'), d)
mid = d['meeting']['id']
s, d = call('post', '/api/meetings', {'classroom_id': cid, 'title': 'Later', 'scheduled_at': '2026-12-25T10:00:00.000Z'}, T)
check('scheduled meeting (scheduled_at key)', s == 201 and d['meeting']['is_active'] is False, d)
s, d = call('get', f'/api/meetings/classroom/{cid}', token=S)
m = [x for x in d['meetings'] if x['id'] == mid][0]
check('meeting list keys + is_active', m['is_active'] is True and m['duration'] == 60 and m['scheduled_at'] and m['creator_name'], m)
s, d = call('post', f'/api/meetings/{mid}/join', {}, S)
check('join meeting returns jitsi_url', s == 200 and d['jitsi_url'], d)

s, d = call('get', '/api/notifications', token=S)
n = d['notifications']
check('notifications keys', s == 200 and len(n) >= 2 and all(k in n[0] for k in ['type', 'title', 'message', 'is_read']), n[:1])
s, d = call('post', f'/api/notifications/{n[0]["id"]}/read', {}, S)
check('mark read', s == 200, d)
s, d = call('post', '/api/notifications/read-all', {}, S)
check('read all', s == 200, d)

s, d = call('get', '/api/admin/analytics', token=A)
check('analytics flat keys', s == 200 and all(k in d for k in ['total_users', 'students', 'teachers', 'total_classrooms', 'total_assignments', 'total_meetings']), d)
s, d = call('get', '/api/admin/users', token=A)
uid = [u for u in d['users'] if u['role'] == 'student'][0]['id']
check('admin users', s == 200 and d['users'][0]['is_active'] is not None, d)
s, d = call('put', f'/api/admin/users/{uid}', {'is_active': False}, A)
check('admin deactivate', s == 200 and d['user']['is_active'] is False, d)
s, d = call('get', '/api/admin/classrooms', token=A)
check('admin classrooms keys', s == 200 and 'name' in d['classrooms'][0] and 'join_code' in d['classrooms'][0], d)
check('student blocked from admin', call('get', '/api/admin/users', token=T)[0] == 403)

# ---- JaaS + join by code ----
import jwt as _jwt  # noqa: E402
os.environ['JAAS_APP_ID'] = 'vpaas-magic-cookie-test123'
os.environ['JAAS_KID'] = 'vpaas-magic-cookie-test123/abc'
os.environ['JAAS_PRIVATE_KEY'] = _PRIV.replace('\n', '\\n')
s, d = call('post', '/api/meetings', {'classroom_id': cid, 'title': 'JaaS Meeting', 'is_instant': True}, T)
check('JaaS meeting link + code', s == 201 and d['meeting']['jitsi_url'].startswith('https://8x8.vc/vpaas-magic-cookie-test123/') and len(d['code']) == 8, d)
jm, jcode = d['meeting'], d['code']
tok = d['jitsi']['token']
cl = _jwt.decode(tok, _PUB, algorithms=['RS256'], audience='jitsi')
check('teacher token is moderator', cl['context']['user']['moderator'] == 'true' and cl['room'] == jm['jitsi_room_name'] and cl['sub'] == 'vpaas-magic-cookie-test123', cl)
check('token kid header', _jwt.get_unverified_header(tok)['kid'] == 'vpaas-magic-cookie-test123/abc')
check('flutter room path', d['jitsi']['room'] == 'vpaas-magic-cookie-test123/' + jm['jitsi_room_name'] and d['jitsi']['server'] == 'https://8x8.vc', d['jitsi'])
S2 = login('student@workshop.app') if False else S
s, d = call('post', '/api/meetings/join-by-code', {'code': jcode.lower()[:4] + ' ' + jcode.lower()[4:]}, S)
cl = _jwt.decode(d['jitsi']['token'], _PUB, algorithms=['RS256'], audience='jitsi') if s == 200 else {}
check('student joins by code, not moderator', s == 200 and cl['context']['user']['moderator'] == 'false' and d['meeting']['id'] == jm['id'], d)
check('bad code 404', call('post', '/api/meetings/join-by-code', {'code': 'ZZZZZZZZ'}, S)[0] == 404)
check('short code 400', call('post', '/api/meetings/join-by-code', {'code': 'abc'}, S)[0] == 400)
s, d = call('post', f'/api/meetings/{jm["id"]}/join', {}, S)
check('join returns jitsi info', s == 200 and d['jitsi']['token'] and d['jitsi_url'].startswith('https://8x8.vc/'), d)
s, d = call('get', '/api/notifications', token=S)
check('announcement notification', any(x['type'] == 'announcement' for x in d['notifications']), d['notifications'][:2])

# ---- attendance + overview ----
s, d = call('get', f'/api/meetings/{jm["id"]}/attendance', token=T)
check('attendance for teacher', s == 200 and d['unique_count'] >= 1 and d['attendees'][0]['name'], d)
check('attendance blocked for student', call('get', f'/api/meetings/{jm["id"]}/attendance', token=S)[0] == 403)
s, d = call('get', '/api/classrooms/overview', token=T)
row = [x for x in d.get('overview', []) if x['classroom_id'] == cid]
check('class overview', s == 200 and row and row[0]['students'] == 1 and row[0]['pending_to_grade'] == 0 and row[0]['live_now'] is True, d)
check('overview blocked for student', call('get', '/api/classrooms/overview', token=S)[0] == 403)

print('\nALL PASSED' if not fails else f'\n{len(fails)} FAILED: {fails}')
raise SystemExit(1 if fails else 0)
