"""Demo data. Runs on startup when SEED_DEMO=1 and the database has no users."""
from datetime import datetime, timedelta
import bcrypt
from backend.models import (db, User, Classroom, ClassroomMember,
                            Announcement, Assignment)

DEMO_PASSWORD = 'Demo@1234'


def _hash(pw):
    return bcrypt.hashpw(pw.encode(), bcrypt.gensalt()).decode()


def seed_demo():
    if User.query.first():
        return

    admin = User(name='Admin User', email='admin@workshop.app',
                 password_hash=_hash(DEMO_PASSWORD), role='admin')
    teacher = User(name='Teacher Demo', email='teacher@workshop.app',
                   password_hash=_hash(DEMO_PASSWORD), role='teacher')
    student = User(name='Student Demo', email='student@workshop.app',
                   password_hash=_hash(DEMO_PASSWORD), role='student')
    db.session.add_all([admin, teacher, student])
    db.session.commit()

    classroom = Classroom(title='Software Project Management',
                          description='Demo classroom', owner_id=teacher.id,
                          code='DEMO01')
    db.session.add(classroom)
    db.session.commit()

    db.session.add_all([
        ClassroomMember(classroom_id=classroom.id, user_id=teacher.id, role='teacher'),
        ClassroomMember(classroom_id=classroom.id, user_id=student.id, role='student'),
        Announcement(classroom_id=classroom.id, title='Welcome to the class!',
                     body='Welcome to the class!', created_by=teacher.id),
        Assignment(classroom_id=classroom.id, title='Assignment 01',
                   description='Write a short report on your project idea.',
                   due_at=datetime.utcnow() + timedelta(days=7),
                   max_points=100, created_by=teacher.id),
    ])
    db.session.commit()
