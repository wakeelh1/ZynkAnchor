"""JaaS (8x8 Jitsi as a Service) helpers.

Set these environment variables on the server to turn JaaS on:
  JAAS_APP_ID       the App ID, starts with vpaas-magic-cookie-
  JAAS_KID          the Key ID shown in the JaaS console after you upload your public key
  JAAS_PRIVATE_KEY  the private key (PEM text). \\n is accepted instead of real new lines.
                    A base64 version of the PEM also works.
If they are missing, meetings fall back to the free public meet.jit.si server.
"""
import base64
import os
import time
from urllib.parse import urlparse

import jwt

JAAS_SERVER = 'https://8x8.vc'


def _app_id():
    return (os.environ.get('JAAS_APP_ID') or '').strip()


def _kid():
    return (os.environ.get('JAAS_KID') or '').strip()


def _private_key():
    key = (os.environ.get('JAAS_PRIVATE_KEY') or '').strip().strip('"').strip("'")
    if not key:
        return ''
    key = key.replace('\\n', '\n')
    if 'BEGIN' not in key:
        try:
            key = base64.b64decode(key).decode()
        except Exception:
            return ''
    return key


def jaas_enabled():
    return bool(_app_id() and _kid() and _private_key())


def room_base_url():
    """Base of the link stored for a new meeting."""
    if jaas_enabled():
        return f'{JAAS_SERVER}/{_app_id()}'
    return 'https://meet.jit.si'


def make_token(user, room, moderator):
    now = int(time.time())
    payload = {
        'aud': 'jitsi',
        'iss': 'chat',
        'sub': _app_id(),
        'room': room,
        'iat': now,
        'nbf': now - 10,
        'exp': now + 4 * 3600,
        'context': {
            'user': {
                'id': str(user.id),
                'name': user.name,
                'email': user.email,
                'avatar': '',
                'moderator': 'true' if moderator else 'false',
            },
            'features': {
                'recording': False,
                'livestreaming': False,
                'transcription': False,
                'outbound-call': False,
            },
        },
    }
    return jwt.encode(payload, _private_key(), algorithm='RS256',
                      headers={'kid': _kid(), 'typ': 'JWT'})


def join_info(meeting, user):
    """What the Flutter app needs to join a meeting as this user."""
    link = meeting.link or ''
    room = link.rstrip('/').rsplit('/', 1)[-1]
    is_jaas_room = jaas_enabled() and f'/{_app_id()}/' in link
    if is_jaas_room:
        moderator = user.role in ('teacher', 'admin') or user.id == meeting.created_by
        token = make_token(user, room, moderator)
        return {
            'provider': 'jaas',
            'server': JAAS_SERVER,
            'room': f'{_app_id()}/{room}',
            'token': token,
            'url': f'{link}?jwt={token}',
        }
    parsed = urlparse(link)
    return {
        'provider': 'jitsi',
        'server': f'{parsed.scheme}://{parsed.netloc}' if parsed.netloc else 'https://meet.jit.si',
        'room': room,
        'token': None,
        'url': link,
    }
