from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required
from backend.utils import get_jwt_identity, parse_dt
from backend.models import db, Classroom, ClassroomMember, User, Announcement, Assignment, Submission, Notification
from datetime import datetime

classrooms_bp = Blueprint('classrooms', __name__)

def get_user_role(user_id):
    user = User.query.get(user_id)
    return user.role if user else None

@classrooms_bp.route('', methods=['GET'])
@jwt_required()
def get_classrooms():
    user_id = get_jwt_identity()
    user = User.query.get(user_id)

    if user.role == 'admin':
        classrooms = Classroom.query.filter_by(is_archived=False).all()
    else:
        memberships = ClassroomMember.query.filter_by(user_id=user_id).all()
        classroom_ids = [m.classroom_id for m in memberships]
        owned_classrooms = Classroom.query.filter_by(owner_id=user_id, is_archived=False).all()
        classrooms = Classroom.query.filter(
            Classroom.id.in_(classroom_ids),
            Classroom.is_archived == False
        ).all()
        classrooms = list(set(classrooms + owned_classrooms))

    result = []
    for classroom in classrooms:
        data = classroom.to_dict()
        data['member_count'] = ClassroomMember.query.filter_by(classroom_id=classroom.id).count()
        result.append(data)

    return jsonify({'classrooms': result}), 200

@classrooms_bp.route('', methods=['POST'])
@jwt_required()
def create_classroom():
    user_id = get_jwt_identity()
    user = User.query.get(user_id)

    if user.role not in ['teacher', 'admin']:
        return jsonify({'error': 'Only teachers and admins can create classrooms'}), 403

    data = request.get_json()

    title = data.get('title') or data.get('name')
    if not title:
        return jsonify({'error': 'Title is required'}), 400

    classroom = Classroom(
        title=title,
        description=data.get('description', ''),
        start_date=parse_dt(data.get('start_date')),
        end_date=parse_dt(data.get('end_date')),
        owner_id=user_id
    )

    db.session.add(classroom)
    db.session.commit()

    member = ClassroomMember(
        classroom_id=classroom.id,
        user_id=user_id,
        role='teacher'
    )
    db.session.add(member)
    db.session.commit()

    return jsonify({'classroom': classroom.to_dict()}), 201

@classrooms_bp.route('/overview', methods=['GET'])
@jwt_required()
def classes_overview():
    """Teacher summary per classroom: students, work waiting to be graded, meetings."""
    from backend.models import Meeting
    user_id = get_jwt_identity()
    user = User.query.get(user_id)
    if user.role not in ['teacher', 'admin']:
        return jsonify({'error': 'Teachers only'}), 403

    if user.role == 'admin':
        classrooms = Classroom.query.filter_by(is_archived=False).all()
    else:
        classrooms = Classroom.query.filter_by(owner_id=user_id, is_archived=False).all()

    now = datetime.utcnow()
    result = []
    for c in classrooms:
        students = ClassroomMember.query.filter_by(classroom_id=c.id, role='student').count()
        assignment_ids = [a.id for a in Assignment.query.filter_by(classroom_id=c.id).all()]
        pending = 0
        if assignment_ids:
            pending = Submission.query.filter(
                Submission.assignment_id.in_(assignment_ids),
                Submission.status.in_(['submitted', 'late'])
            ).count()
        meetings = Meeting.query.filter_by(classroom_id=c.id).all()
        live = [m for m in meetings if m.is_active]
        upcoming = sorted([m for m in meetings if m.start_at and m.start_at > now],
                          key=lambda m: m.start_at)
        nxt = upcoming[0] if upcoming else None
        result.append({
            'classroom_id': c.id,
            'students': students,
            'assignments': len(assignment_ids),
            'pending_to_grade': pending,
            'meetings_total': len(meetings),
            'live_now': len(live) > 0,
            'next_meeting_title': nxt.title if nxt else None,
            'next_meeting_at': nxt.start_at.isoformat() + 'Z' if nxt else None,
        })
    return jsonify({'overview': result}), 200

@classrooms_bp.route('/<int:classroom_id>', methods=['GET'])
@jwt_required()
def get_classroom(classroom_id):
    user_id = get_jwt_identity()
    classroom = Classroom.query.get(classroom_id)

    if not classroom:
        return jsonify({'error': 'Classroom not found'}), 404

    user = User.query.get(user_id)
    if user.role != 'admin':
        is_member = ClassroomMember.query.filter_by(
            classroom_id=classroom_id, user_id=user_id
        ).first()
        if not is_member and classroom.owner_id != user_id:
            return jsonify({'error': 'Not authorized'}), 403

    data = classroom.to_dict()
    data['member_count'] = ClassroomMember.query.filter_by(classroom_id=classroom.id).count()

    return jsonify({'classroom': data}), 200

@classrooms_bp.route('/<int:classroom_id>', methods=['PUT'])
@jwt_required()
def update_classroom(classroom_id):
    user_id = get_jwt_identity()
    classroom = Classroom.query.get(classroom_id)

    if not classroom:
        return jsonify({'error': 'Classroom not found'}), 404

    user = User.query.get(user_id)
    if classroom.owner_id != user_id and user.role != 'admin':
        return jsonify({'error': 'Not authorized'}), 403

    data = request.get_json()

    if 'title' in data:
        classroom.title = data['title']
    if 'description' in data:
        classroom.description = data['description']
    if 'start_date' in data:
        classroom.start_date = parse_dt(data['start_date'])
    if 'end_date' in data:
        classroom.end_date = parse_dt(data['end_date'])
    if 'is_archived' in data:
        classroom.is_archived = data['is_archived']

    db.session.commit()

    return jsonify({'classroom': classroom.to_dict()}), 200

@classrooms_bp.route('/<int:classroom_id>', methods=['DELETE'])
@jwt_required()
def delete_classroom(classroom_id):
    user_id = get_jwt_identity()
    classroom = Classroom.query.get(classroom_id)

    if not classroom:
        return jsonify({'error': 'Classroom not found'}), 404

    user = User.query.get(user_id)
    if classroom.owner_id != user_id and user.role != 'admin':
        return jsonify({'error': 'Not authorized'}), 403

    ClassroomMember.query.filter_by(classroom_id=classroom_id).delete()
    Announcement.query.filter_by(classroom_id=classroom_id).delete()

    assignments = Assignment.query.filter_by(classroom_id=classroom_id).all()
    for assignment in assignments:
        Submission.query.filter_by(assignment_id=assignment.id).delete()
    Assignment.query.filter_by(classroom_id=classroom_id).delete()

    db.session.delete(classroom)
    db.session.commit()

    return jsonify({'message': 'Classroom deleted'}), 200

@classrooms_bp.route('/join', methods=['POST'])
@jwt_required()
def join_classroom():
    user_id = get_jwt_identity()
    data = request.get_json()

    code = data.get('code') or data.get('join_code')
    if not code:
        return jsonify({'error': 'Classroom code is required'}), 400

    classroom = Classroom.query.filter_by(code=code.upper()).first()
    if not classroom:
        return jsonify({'error': 'Invalid classroom code'}), 404

    if classroom.is_archived:
        return jsonify({'error': 'This classroom is archived'}), 400

    existing = ClassroomMember.query.filter_by(
        classroom_id=classroom.id, user_id=user_id
    ).first()

    if existing:
        return jsonify({'error': 'Already a member of this classroom'}), 400

    member = ClassroomMember(
        classroom_id=classroom.id,
        user_id=user_id,
        role='student'
    )
    db.session.add(member)
    db.session.commit()

    return jsonify({'message': 'Joined classroom', 'classroom': classroom.to_dict()}), 200

@classrooms_bp.route('/<int:classroom_id>/members', methods=['GET'])
@jwt_required()
def get_classroom_members(classroom_id):
    user_id = get_jwt_identity()
    classroom = Classroom.query.get(classroom_id)

    if not classroom:
        return jsonify({'error': 'Classroom not found'}), 404

    members = ClassroomMember.query.filter_by(classroom_id=classroom_id).all()
    result = []
    for member in members:
        user = User.query.get(member.user_id)
        if user:
            result.append({
                'id': member.id,
                'user_id': user.id,
                'name': user.name,
                'email': user.email,
                'role': member.role,
                'joined_at': member.joined_at.isoformat() if member.joined_at else None
            })

    return jsonify({'members': result}), 200

@classrooms_bp.route('/<int:classroom_id>/announcements', methods=['GET'])
@jwt_required()
def get_announcements(classroom_id):
    announcements = Announcement.query.filter_by(
        classroom_id=classroom_id
    ).order_by(Announcement.created_at.desc()).all()

    return jsonify({'announcements': [a.to_dict() for a in announcements]}), 200

@classrooms_bp.route('/<int:classroom_id>/announcements', methods=['POST'])
@jwt_required()
def create_announcement(classroom_id):
    user_id = get_jwt_identity()
    classroom = Classroom.query.get(classroom_id)

    if not classroom:
        return jsonify({'error': 'Classroom not found'}), 404

    user = User.query.get(user_id)
    if classroom.owner_id != user_id and user.role not in ['teacher', 'admin']:
        member = ClassroomMember.query.filter_by(
            classroom_id=classroom_id, user_id=user_id, role='teacher'
        ).first()
        if not member:
            return jsonify({'error': 'Not authorized'}), 403

    data = request.get_json()

    content = data.get('content')
    title = data.get('title') or (content or '')[:150]
    if not title:
        return jsonify({'error': 'Content is required'}), 400

    announcement = Announcement(
        classroom_id=classroom_id,
        title=title,
        body=data.get('body') or content or '',
        attachments=data.get('attachments', []),
        created_by=user_id
    )

    db.session.add(announcement)
    db.session.commit()

    classroom = Classroom.query.get(classroom_id)
    for member in ClassroomMember.query.filter_by(classroom_id=classroom_id).all():
        if member.user_id != user_id:
            db.session.add(Notification(
                user_id=member.user_id,
                title='New Announcement',
                body=f'{title[:120]} ({classroom.title})',
                notification_type='announcement',
                reference_id=announcement.id
            ))
    db.session.commit()

    return jsonify({'announcement': announcement.to_dict()}), 201
