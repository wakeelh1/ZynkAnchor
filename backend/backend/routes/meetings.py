from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required
from backend.utils import get_jwt_identity, parse_dt
from backend.models import db, Meeting, Attendance, Classroom, ClassroomMember, User, Notification
from datetime import datetime
import re
import secrets
from backend.jaas import room_base_url, join_info

meetings_bp = Blueprint('meetings', __name__)

def generate_jitsi_link(meeting_id):
    room_name = f"workshop-{meeting_id}-{secrets.token_hex(4)}"
    return f"{room_base_url()}/{room_name}"

def check_classroom_access(classroom_id, user_id):
    user = User.query.get(user_id)
    if user.role == 'admin':
        return True

    classroom = Classroom.query.get(classroom_id)
    if not classroom:
        return False

    if classroom.owner_id == user_id:
        return True

    membership = ClassroomMember.query.filter_by(
        classroom_id=classroom_id, user_id=user_id
    ).first()
    return membership is not None

@meetings_bp.route('/classroom/<int:classroom_id>', methods=['GET'])
@jwt_required()
def get_meetings(classroom_id):
    user_id = get_jwt_identity()

    if not check_classroom_access(classroom_id, user_id):
        return jsonify({'error': 'Not authorized to access this classroom'}), 403

    meetings = Meeting.query.filter_by(
        classroom_id=classroom_id
    ).order_by(Meeting.start_at.desc()).all()

    result = []
    for meeting in meetings:
        data = meeting.to_dict()
        data['attendance_count'] = Attendance.query.filter_by(meeting_id=meeting.id).count()
        result.append(data)

    return jsonify({'meetings': result}), 200

@meetings_bp.route('/<int:meeting_id>', methods=['GET'])
@jwt_required()
def get_meeting(meeting_id):
    user_id = get_jwt_identity()
    meeting = Meeting.query.get(meeting_id)

    if not meeting:
        return jsonify({'error': 'Meeting not found'}), 404

    if not check_classroom_access(meeting.classroom_id, user_id):
        return jsonify({'error': 'Not authorized to access this meeting'}), 403

    data = meeting.to_dict()
    attendances = Attendance.query.filter_by(meeting_id=meeting_id).all()
    data['attendances'] = []
    for attendance in attendances:
        user = User.query.get(attendance.user_id)
        data['attendances'].append({
            'user_id': attendance.user_id,
            'user_name': user.name if user else 'Unknown',
            'joined_at': attendance.joined_at.isoformat() if attendance.joined_at else None,
            'left_at': attendance.left_at.isoformat() if attendance.left_at else None
        })

    return jsonify({'meeting': data}), 200

@meetings_bp.route('', methods=['POST'])
@jwt_required()
def create_meeting():
    user_id = get_jwt_identity()
    user = User.query.get(user_id)

    if user.role not in ['teacher', 'admin']:
        return jsonify({'error': 'Only teachers can create meetings'}), 403

    data = request.get_json()

    if not data.get('classroom_id') or not data.get('title'):
        return jsonify({'error': 'Classroom ID and title are required'}), 400

    classroom = Classroom.query.get(data['classroom_id'])
    if not classroom:
        return jsonify({'error': 'Classroom not found'}), 404

    if not check_classroom_access(data['classroom_id'], user_id):
        return jsonify({'error': 'Not authorized for this classroom'}), 403

    is_instant = data.get('is_instant', False)
    start_at = datetime.utcnow() if is_instant else (parse_dt(data.get('scheduled_at') or data.get('start_at')) or datetime.utcnow())

    meeting = Meeting(
        classroom_id=data['classroom_id'],
        title=data['title'],
        start_at=start_at,
        duration_minutes=data.get('duration_minutes', user.default_meeting_duration),
        is_instant=is_instant,
        created_by=user_id
    )

    db.session.add(meeting)
    db.session.flush()

    meeting.link = generate_jitsi_link(meeting.id)
    db.session.commit()

    members = ClassroomMember.query.filter_by(classroom_id=data['classroom_id']).all()
    notification_title = 'Meeting Started' if is_instant else 'New Meeting Scheduled'
    notification_body = f'{"Join now: " if is_instant else ""}{meeting.title} in {classroom.title}'

    for member in members:
        if member.user_id != user_id:
            notification = Notification(
                user_id=member.user_id,
                title=notification_title,
                body=notification_body,
                notification_type='meeting',
                reference_id=meeting.id
            )
            db.session.add(notification)

    db.session.commit()

    info = join_info(meeting, user)
    return jsonify({'meeting': meeting.to_dict(), 'jitsi': info, 'code': meeting.to_dict()['code']}), 201

@meetings_bp.route('/join-by-code', methods=['POST'])
@jwt_required()
def join_by_code():
    user_id = get_jwt_identity()
    user = User.query.get(user_id)
    data = request.get_json() or {}
    code = re.sub(r'[^0-9a-zA-Z]', '', str(data.get('code', ''))).lower()
    if len(code) != 8:
        return jsonify({'error': 'Enter the 8 character meeting code'}), 400

    meeting = Meeting.query.filter(Meeting.link.ilike(f'%-{code}')).first()
    if not meeting:
        return jsonify({'error': 'No meeting found with this code'}), 404

    existing = Attendance.query.filter_by(meeting_id=meeting.id, user_id=user_id, left_at=None).first()
    if not existing:
        db.session.add(Attendance(meeting_id=meeting.id, user_id=user_id))
        db.session.commit()

    info = join_info(meeting, user)
    return jsonify({'meeting': meeting.to_dict(), 'jitsi': info, 'jitsi_url': info['url']}), 200

@meetings_bp.route('/<int:meeting_id>/attendance', methods=['GET'])
@jwt_required()
def get_attendance(meeting_id):
    user_id = get_jwt_identity()
    user = User.query.get(user_id)
    meeting = Meeting.query.get_or_404(meeting_id)
    classroom = Classroom.query.get(meeting.classroom_id)

    allowed = user.role == 'admin' or meeting.created_by == user_id or (
        classroom is not None and classroom.owner_id == user_id)
    if not allowed:
        return jsonify({'error': 'Only the teacher can view attendance'}), 403

    people = {}
    rows = Attendance.query.filter_by(meeting_id=meeting_id).order_by(Attendance.joined_at).all()
    for a in rows:
        p = people.get(a.user_id)
        if p is None:
            people[a.user_id] = {
                'user_id': a.user_id,
                'name': a.user.name if a.user else 'Unknown',
                'role': a.user.role if a.user else None,
                'joined_at': a.joined_at.isoformat() + 'Z' if a.joined_at else None,
                'left_at': a.left_at.isoformat() + 'Z' if a.left_at else None,
                'times_joined': 1,
            }
        else:
            p['times_joined'] += 1
            p['left_at'] = a.left_at.isoformat() + 'Z' if a.left_at else None

    attendees = list(people.values())
    return jsonify({
        'meeting': meeting.to_dict(),
        'attendees': attendees,
        'unique_count': len(attendees),
    }), 200

@meetings_bp.route('/<int:meeting_id>', methods=['PUT'])
@jwt_required()
def update_meeting(meeting_id):
    user_id = get_jwt_identity()
    meeting = Meeting.query.get(meeting_id)

    if not meeting:
        return jsonify({'error': 'Meeting not found'}), 404

    user = User.query.get(user_id)
    if meeting.created_by != user_id and user.role != 'admin':
        return jsonify({'error': 'Not authorized'}), 403

    data = request.get_json()

    if 'title' in data:
        meeting.title = data['title']
    if 'start_at' in data:
        meeting.start_at = parse_dt(data['start_at'])
    if 'duration_minutes' in data:
        meeting.duration_minutes = data['duration_minutes']

    db.session.commit()

    return jsonify({'meeting': meeting.to_dict()}), 200

@meetings_bp.route('/<int:meeting_id>', methods=['DELETE'])
@jwt_required()
def delete_meeting(meeting_id):
    user_id = get_jwt_identity()
    meeting = Meeting.query.get(meeting_id)

    if not meeting:
        return jsonify({'error': 'Meeting not found'}), 404

    user = User.query.get(user_id)
    if meeting.created_by != user_id and user.role != 'admin':
        return jsonify({'error': 'Not authorized'}), 403

    Attendance.query.filter_by(meeting_id=meeting_id).delete()
    db.session.delete(meeting)
    db.session.commit()

    return jsonify({'message': 'Meeting deleted'}), 200

@meetings_bp.route('/<int:meeting_id>/join', methods=['POST'])
@jwt_required()
def join_meeting(meeting_id):
    user_id = get_jwt_identity()
    meeting = Meeting.query.get(meeting_id)

    if not meeting:
        return jsonify({'error': 'Meeting not found'}), 404

    if not check_classroom_access(meeting.classroom_id, user_id):
        return jsonify({'error': 'Not authorized to join this meeting'}), 403

    user = User.query.get(user_id)
    info = join_info(meeting, user)

    existing = Attendance.query.filter_by(
        meeting_id=meeting_id, user_id=user_id, left_at=None
    ).first()

    if existing:
        return jsonify({'meeting': meeting.to_dict(), 'jitsi': info, 'jitsi_url': info['url'], 'already_joined': True}), 200

    attendance = Attendance(
        meeting_id=meeting_id,
        user_id=user_id
    )
    db.session.add(attendance)
    db.session.commit()

    return jsonify({'meeting': meeting.to_dict(), 'jitsi': info, 'jitsi_url': info['url'], 'joined': True}), 200

@meetings_bp.route('/<int:meeting_id>/leave', methods=['POST'])
@jwt_required()
def leave_meeting(meeting_id):
    user_id = get_jwt_identity()

    attendance = Attendance.query.filter_by(
        meeting_id=meeting_id, user_id=user_id, left_at=None
    ).first()

    if attendance:
        attendance.left_at = datetime.utcnow()
        db.session.commit()

    return jsonify({'message': 'Left meeting'}), 200
