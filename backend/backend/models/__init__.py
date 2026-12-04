from flask_sqlalchemy import SQLAlchemy
from datetime import datetime

db = SQLAlchemy()

def iso(dt):
    """UTC ISO string with Z so Flutter/JS parse it as UTC."""
    return dt.isoformat() + 'Z' if dt else None

def generate_classroom_code():
    import random
    import string
    return ''.join(random.choices(string.ascii_uppercase + string.digits, k=6))

class User(db.Model):
    __tablename__ = 'users'

    id = db.Column(db.Integer, primary_key=True)
    name = db.Column(db.String(100), nullable=False)
    email = db.Column(db.String(120), unique=True, nullable=False)
    password_hash = db.Column(db.String(255), nullable=False)
    role = db.Column(db.String(20), default='student')  # student, teacher, admin
    photo_url = db.Column(db.String(500), nullable=True)
    is_active = db.Column(db.Boolean, default=True)
    notifications_enabled = db.Column(db.Boolean, default=True)
    assignment_notifications = db.Column(db.Boolean, default=True)
    meeting_notifications = db.Column(db.Boolean, default=True)
    theme = db.Column(db.String(10), default='light')
    default_late_policy = db.Column(db.String(20), default='allow')
    default_meeting_duration = db.Column(db.Integer, default=60)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    def to_dict(self):
        return {
            'id': self.id,
            'name': self.name,
            'email': self.email,
            'role': self.role,
            'photo_url': self.photo_url,
            'is_active': self.is_active,
            'notifications_enabled': self.notifications_enabled,
            'assignment_notifications': self.assignment_notifications,
            'meeting_notifications': self.meeting_notifications,
            'theme': self.theme,
            'default_late_policy': self.default_late_policy,
            'default_meeting_duration': self.default_meeting_duration,
            'created_at': iso(self.created_at),
            'updated_at': iso(self.updated_at)
        }

class Classroom(db.Model):
    __tablename__ = 'classrooms'

    id = db.Column(db.Integer, primary_key=True)
    title = db.Column(db.String(200), nullable=False)
    description = db.Column(db.Text, nullable=True)
    code = db.Column(db.String(8), unique=True, default=generate_classroom_code)
    start_date = db.Column(db.DateTime, nullable=True)
    end_date = db.Column(db.DateTime, nullable=True)
    owner_id = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    is_archived = db.Column(db.Boolean, default=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    owner = db.relationship('User', backref='owned_classrooms')

    def to_dict(self):
        return {
            'id': self.id,
            'title': self.title,
            'name': self.title,
            'description': self.description,
            'code': self.code,
            'join_code': self.code,
            'start_date': iso(self.start_date),
            'end_date': iso(self.end_date),
            'owner_id': self.owner_id,
            'owner_name': self.owner.name if self.owner else None,
            'created_by': self.owner_id,
            'creator_name': self.owner.name if self.owner else None,
            'is_archived': self.is_archived,
            'created_at': iso(self.created_at)
        }

class ClassroomMember(db.Model):
    __tablename__ = 'classroom_members'

    id = db.Column(db.Integer, primary_key=True)
    classroom_id = db.Column(db.Integer, db.ForeignKey('classrooms.id'), nullable=False)
    user_id = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    role = db.Column(db.String(20), default='student')
    joined_at = db.Column(db.DateTime, default=datetime.utcnow)

    classroom = db.relationship('Classroom', backref='members')
    user = db.relationship('User', backref='classroom_memberships')

    __table_args__ = (db.UniqueConstraint('classroom_id', 'user_id', name='unique_classroom_member'),)

class Announcement(db.Model):
    __tablename__ = 'announcements'

    id = db.Column(db.Integer, primary_key=True)
    classroom_id = db.Column(db.Integer, db.ForeignKey('classrooms.id'), nullable=False)
    title = db.Column(db.String(200), nullable=False)
    body = db.Column(db.Text, nullable=True)
    attachments = db.Column(db.JSON, default=list)
    created_by = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    classroom = db.relationship('Classroom', backref='announcements')
    creator = db.relationship('User', backref='announcements')

    def to_dict(self):
        return {
            'id': self.id,
            'classroom_id': self.classroom_id,
            'title': self.title,
            'body': self.body,
            'content': self.body or self.title,
            'attachments': self.attachments,
            'created_by': self.created_by,
            'creator_name': self.creator.name if self.creator else None,
            'author_name': self.creator.name if self.creator else None,
            'created_at': iso(self.created_at)
        }

class Assignment(db.Model):
    __tablename__ = 'assignments'

    id = db.Column(db.Integer, primary_key=True)
    classroom_id = db.Column(db.Integer, db.ForeignKey('classrooms.id'), nullable=False)
    title = db.Column(db.String(200), nullable=False)
    description = db.Column(db.Text, nullable=True)
    due_at = db.Column(db.DateTime, nullable=True)
    max_points = db.Column(db.Integer, default=100)
    attachments = db.Column(db.JSON, default=list)
    created_by = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    classroom = db.relationship('Classroom', backref='assignments')
    creator = db.relationship('User', backref='assignments')

    def to_dict(self):
        return {
            'id': self.id,
            'classroom_id': self.classroom_id,
            'title': self.title,
            'description': self.description,
            'due_at': iso(self.due_at),
            'due_date': iso(self.due_at),
            'max_points': self.max_points,
            'attachments': self.attachments,
            'created_by': self.created_by,
            'created_at': iso(self.created_at)
        }

class Submission(db.Model):
    __tablename__ = 'submissions'

    id = db.Column(db.Integer, primary_key=True)
    assignment_id = db.Column(db.Integer, db.ForeignKey('assignments.id'), nullable=False)
    student_id = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    submitted_at = db.Column(db.DateTime, nullable=True)
    attachments = db.Column(db.JSON, default=list)
    content = db.Column(db.Text, nullable=True)
    status = db.Column(db.String(20), default='assigned')  # assigned, submitted, late, graded
    score = db.Column(db.Integer, nullable=True)
    feedback = db.Column(db.Text, nullable=True)
    graded_at = db.Column(db.DateTime, nullable=True)
    graded_by = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=True)

    assignment = db.relationship('Assignment', backref='submissions')
    student = db.relationship('User', foreign_keys=[student_id], backref='submissions')
    grader = db.relationship('User', foreign_keys=[graded_by])

    __table_args__ = (db.UniqueConstraint('assignment_id', 'student_id', name='unique_submission'),)

    def to_dict(self):
        return {
            'id': self.id,
            'assignment_id': self.assignment_id,
            'student_id': self.student_id,
            'student_name': self.student.name if self.student else None,
            'submitted_at': iso(self.submitted_at),
            'attachments': self.attachments,
            'status': self.status,
            'score': self.score,
            'grade': self.score,
            'content': self.content,
            'feedback': self.feedback,
            'graded_at': iso(self.graded_at)
        }

class Meeting(db.Model):
    __tablename__ = 'meetings'

    id = db.Column(db.Integer, primary_key=True)
    classroom_id = db.Column(db.Integer, db.ForeignKey('classrooms.id'), nullable=False)
    title = db.Column(db.String(200), nullable=False)
    start_at = db.Column(db.DateTime, nullable=False)
    duration_minutes = db.Column(db.Integer, default=60)
    link = db.Column(db.String(500), nullable=True)
    is_instant = db.Column(db.Boolean, default=False)
    created_by = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    classroom = db.relationship('Classroom', backref='meetings')
    creator = db.relationship('User', backref='meetings')

    @property
    def is_active(self):
        if not self.start_at:
            return False
        now = datetime.utcnow()
        from datetime import timedelta
        return self.start_at - timedelta(minutes=5) <= now <= self.start_at + timedelta(minutes=self.duration_minutes or 60)

    def to_dict(self):
        return {
            'id': self.id,
            'classroom_id': self.classroom_id,
            'title': self.title,
            'scheduled_at': iso(self.start_at),
            'duration': self.duration_minutes,
            'jitsi_url': self.link,
            'jitsi_room_name': (self.link or '').rsplit('/', 1)[-1] or None,
            'code': (self.link or '').rsplit('-', 1)[-1].upper() if self.link else None,
            'is_active': self.is_active,
            'creator_name': self.creator.name if self.creator else None,
            'start_at': iso(self.start_at),
            'duration_minutes': self.duration_minutes,
            'link': self.link,
            'is_instant': self.is_instant,
            'created_by': self.created_by,
            'created_at': iso(self.created_at)
        }

class Attendance(db.Model):
    __tablename__ = 'attendance'

    id = db.Column(db.Integer, primary_key=True)
    meeting_id = db.Column(db.Integer, db.ForeignKey('meetings.id'), nullable=False)
    user_id = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    joined_at = db.Column(db.DateTime, default=datetime.utcnow)
    left_at = db.Column(db.DateTime, nullable=True)

    meeting = db.relationship('Meeting', backref='attendances')
    user = db.relationship('User', backref='attendances')

class Notification(db.Model):
    __tablename__ = 'notifications'

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    title = db.Column(db.String(200), nullable=False)
    body = db.Column(db.Text, nullable=True)
    notification_type = db.Column(db.String(50), nullable=False)  # assignment, meeting, announcement
    reference_id = db.Column(db.Integer, nullable=True)
    is_read = db.Column(db.Boolean, default=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    user = db.relationship('User', backref='notifications')

    def to_dict(self):
        return {
            'id': self.id,
            'title': self.title,
            'body': self.body,
            'notification_type': self.notification_type,
            'type': self.notification_type,
            'message': self.body,
            'reference_id': self.reference_id,
            'is_read': self.is_read,
            'created_at': iso(self.created_at)
        }
