#!/usr/bin/env python3
"""Use a running Zrzur server like a person: sign up, make a server, send a message and a file.

    python3 scripts/try-server.py write  http://localhost:8080 state.json
    python3 scripts/try-server.py read   http://localhost:8080 state.json
    python3 scripts/try-server.py twofactor http://localhost:8080 state.json

"write" invents an account and keeps it in state.json; "read" signs in with it
and checks that the message and the file are still there (after an update or a
restore); "twofactor" switches on the authenticator app of that account.
ZRZUR_INVITE holds the code when sign-up is closed.
For a server without a captcha (this computer) or with ZRZUR_ALLOW_EXAMPLE_SECRETS.
"""
import base64, hashlib, hmac, json, os, secrets, ssl, struct, sys, time, urllib.request, uuid

action, base, state_file = sys.argv[1:4]
base = base.rstrip('/')
# only this machine is asked, and its certificate is its own
local = ssl._create_unverified_context() if base.startswith('https://localhost') else None


def call(method, path, body=None, headers=None, raw=False):
    headers = dict(headers or {})
    if body is not None and not isinstance(body, bytes):
        body = json.dumps(body).encode()
        headers['content-type'] = 'application/json'
    request = urllib.request.Request(base + path, data=body, method=method, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=30, context=local) as answer:
            data = answer.read()
    except urllib.error.HTTPError as error:
        sys.exit(f'{method} {path}: {error.code} {error.read()[:300]!r}')
    return data if raw else (json.loads(data) if data else None)


def sign_in(state):
    answer = call('POST', '/api/auth/session/login', {
        'email': state['email'], 'password': state['password'], 'captcha': 'XXXX.DUMMY.TOKEN.XXXX'})
    if answer.get('result') == 'MFA':
        answer = call('POST', '/api/auth/session/login', {
            'mfa_ticket': answer['ticket'], 'mfa_response': {'totp_code': totp(state['totp'])}})
    return {'x-session-token': answer['token']}


def totp(secret):
    key = base64.b32decode(secret + '=' * (-len(secret) % 8))
    digest = hmac.new(key, struct.pack('>Q', int(time.time()) // 30), hashlib.sha1).digest()
    at = digest[-1] & 15
    return f'{(struct.unpack(">I", digest[at:at + 4])[0] & 0x7fffffff) % 1000000:06}'


def upload(session, name, content):
    border = uuid.uuid4().hex
    body = (f'--{border}\r\nContent-Disposition: form-data; name="file"; filename="{name}"\r\n'
            f'Content-Type: text/plain\r\n\r\n').encode() + content + f'\r\n--{border}--\r\n'.encode()
    return call('POST', '/autumn/attachments', body,
                {**session, 'content-type': f'multipart/form-data; boundary={border}'})['id']


if action == 'write':
    # example.com is on the backend's list of throwaway domains; example.org is not
    state = {'email': f'try-{secrets.token_hex(4)}@example.org', 'password': 'Try-' + secrets.token_hex(12),
             'name': 'try' + secrets.token_hex(3), 'text': 'hello ' + secrets.token_hex(8)}
    call('POST', '/api/auth/account/create', {'email': state['email'], 'password': state['password'],
         'captcha': 'XXXX.DUMMY.TOKEN.XXXX', 'birth_month': '2000-01', 'invite': os.environ.get('ZRZUR_INVITE')})
    session = sign_in(state)
    call('POST', '/api/onboard/complete', {'username': state['name']}, session)
    server = call('POST', '/api/servers/create', {'name': 'Try'}, session)
    state['channel'] = server['channels'][0]['_id']
    state['file'] = upload(session, 'try.txt', state['text'].encode())
    message = call('POST', f"/api/channels/{state['channel']}/messages",
                   {'content': state['text'], 'attachments': [state['file']]}, session)
    state['message'] = message['_id']
    with os.fdopen(os.open(state_file, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), 'w') as out:
        json.dump(state, out)
    print(f"signed up {state['name']}, made a server, sent a message with a file")
else:
    with open(state_file) as source:
        state = json.load(source)
    session = sign_in(state)
    if action == 'read':
        message = call('GET', f"/api/channels/{state['channel']}/messages/{state['message']}", headers=session)
        assert message['content'] == state['text'], message
        name = message['attachments'][0]['filename']
        data = call('GET', f"/autumn/attachments/{state['file']}/{name}", headers=session, raw=True)
        assert data == state['text'].encode(), 'the file is not the same'
        print('signed in; the message and the file are there and unchanged')
    elif action == 'twofactor':
        def ticket(answer):
            return {**session, 'x-mfa-ticket': call('PUT', '/api/auth/mfa/ticket', answer, session)['token']}
        state['totp'] = call('POST', '/api/auth/mfa/totp', headers=ticket({'password': state['password']}), body=b'')['secret']
        call('PUT', '/api/auth/mfa/totp', {'totp_code': totp(state['totp'])}, session)
        with open(state_file, 'w') as out:
            json.dump(state, out)
        print('two-factor sign-in is on')
    else:
        sys.exit(__doc__)
