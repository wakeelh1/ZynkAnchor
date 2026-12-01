from datetime import datetime, timezone
from flask_jwt_extended import get_jwt_identity as _identity


def get_jwt_identity():
    """JWT subject is stored as a string; the app uses integer ids."""
    return int(_identity())


def parse_dt(value):
    """Accept ISO strings (with or without Z / offset). Returns naive UTC or None."""
    if not value:
        return None
    s = str(value).strip()
    if s.endswith("Z"):
        s = s[:-1] + "+00:00"
    dt = datetime.fromisoformat(s)
    if dt.tzinfo is not None:
        dt = dt.astimezone(timezone.utc).replace(tzinfo=None)
    return dt
