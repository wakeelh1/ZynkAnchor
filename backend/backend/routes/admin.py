from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required
from backend.utils import get_jwt_identity, parse_dt
from backend.models import db, User, Classroom, ClassroomMember, Assignment, Submission, Meeting, Attendance
from datetime import datetime, timedelta

admin_bp = Blueprint('admin', __name__)

def require_admin(user_id):
    user = User.query.get(user_id)
    return user and user.role == 'admin'

@admin_bp.route('/users', methods=['GET'])
@jwt_required()
def get_users():
    user_id = get_jwt_identity()
    if not require_admin(user_id):
        return jsonify({'error': 'Admin access required'}), 403

    role_filter = request.args.get('role')
    active_filter = request.args.get('active')

    query = User.query

    if role_filter:
        query = query.filter_by(role=role_filter)
    if active_filter is not None:
        is_active = active_filter.lower() == 'true'
        query = query.filter_by(is_active=is_active)

    users = query.all()

    return jsonify({'users': [u.to_dict() for u in users]}), 200

@admin_bp.route('/users/<int:target_user_id>', methods=['PUT'])
@jwt_required()
def update_user(target_user_id):
    user_id = get_jwt_identity()
    if not require_admin(user_id):
        return jsonify({'error': 'Admin access required'}), 403

    user = User.query.get(target_user_id)
    if not user:
        return jsonify({'error': 'User not found'}), 404

    data = request.get_json()

    if 'is_active' in data:
        user.is_active = data['is_active']
    if 'role' in data and data['role'] in ['student', 'teacher', 'admin']:
        user.role = data['role']

    db.session.commit()

    return jsonify({'user': user.to_dict()}), 200

@admin_bp.route('/users/<int:target_user_id>', methods=['DELETE'])
@jwt_required()
def delete_user(target_user_id):
    user_id = get_jwt_identity()
    if not require_admin(user_id):
        return jsonify({'error': 'Admin access required'}), 403

    user = User.query.get(target_user_id)
    if not user:
        return jsonify({'error': 'User not found'}), 404

    if target_user_id == user_id:
        return jsonify({'error': 'Cannot delete yourself'}), 400

    ClassroomMember.query.filter_by(user_id=target_user_id).delete()
    Submission.query.filter_by(student_id=target_user_id).delete()
    Attendance.query.filter_by(user_id=target_user_id).delete()

    db.session.delete(user)
    db.session.commit()

    return jsonify({'message': 'User deleted'}), 200

@admin_bp.route('/classrooms', methods=['GET'])
@jwt_required()
def get_all_classrooms():
    user_id = get_jwt_identity()
    if not require_admin(user_id):
        return jsonify({'error': 'Admin access required'}), 403

    classrooms = Classroom.query.all()

    result = []
    for classroom in classrooms:
        data = classroom.to_dict()
        data['member_count'] = ClassroomMember.query.filter_by(classroom_id=classroom.id).count()
        result.append(data)

    return jsonify({'classrooms': result}), 200

@admin_bp.route('/analytics', methods=['GET'])
@jwt_required()
def get_analytics():
    user_id = get_jwt_identity()
    if not require_admin(user_id):
        return jsonify({'error': 'Admin access required'}), 403

    total_users = User.query.count()
    active_users = User.query.filter_by(is_active=True).count()
    total_students = User.query.filter_by(role='student').count()
    total_teachers = User.query.filter_by(role='teacher').count()
    total_classrooms = Classroom.query.count()
    active_classrooms = Classroom.query.filter_by(is_archived=False).count()
    total_assignments = Assignment.query.count()
    total_submissions = Submission.query.count()
    graded_submissions = Submission.query.filter_by(status='graded').count()
    total_meetings = Meeting.query.count()

    week_ago = datetime.utcnow() - timedelta(days=7)
    new_users_week = User.query.filter(User.created_at >= week_ago).count()

    analytics = {
            'total_users': total_users,
            'students': total_students,
            'teachers': total_teachers,
            'active_users': active_users,
            'total_students': total_students,
            'total_teachers': total_teachers,
            'total_classrooms': total_classrooms,
            'active_classrooms': active_classrooms,
            'total_assignments': total_assignments,
            'total_submissions': total_submissions,
            'graded_submissions': graded_submissions,
            'total_meetings': total_meetings,
            'new_users_this_week': new_users_week
    }
    return jsonify({**analytics, 'analytics': analytics}), 200

@admin_bp.route('/analytics/classroom/<int:classroom_id>', methods=['GET'])
@jwt_required()
def get_classroom_analytics(classroom_id):
    user_id = get_jwt_identity()
    user = User.query.get(user_id)

    if user.role not in ['teacher', 'admin']:
        return jsonify({'error': 'Access denied'}), 403

    classroom = Classroom.query.get(classroom_id)
    if not classroom:
        return jsonify({'error': 'Classroom not found'}), 404

    member_count = ClassroomMember.query.filter_by(classroom_id=classroom_id).count()
    student_count = ClassroomMember.query.filter_by(classroom_id=classroom_id, role='student').count()

    assignments = Assignment.query.filter_by(classroom_id=classroom_id).all()
    total_assignments = len(assignments)

    submission_stats = {
        'total': 0,
        'submitted': 0,
        'late': 0,
        'graded': 0,
        'not_submitted': 0
    }

    for assignment in assignments:
        submissions = Submission.query.filter_by(assignment_id=assignment.id).all()
        submission_stats['total'] += len(submissions)
        for sub in submissions:
            if sub.status == 'submitted':
                submission_stats['submitted'] += 1
            elif sub.status == 'late':
                submission_stats['late'] += 1
            elif sub.status == 'graded':
                submission_stats['graded'] += 1
            else:
                submission_stats['not_submitted'] += 1

    meetings = Meeting.query.filter_by(classroom_id=classroom_id).all()
    meeting_stats = []
    for meeting in meetings:
        attendance_count = Attendance.query.filter_by(meeting_id=meeting.id).count()
        meeting_stats.append({
            'meeting_id': meeting.id,
            'title': meeting.title,
            'start_at': meeting.start_at.isoformat() if meeting.start_at else None,
            'attendance_count': attendance_count
        })

    return jsonify({
        'analytics': {
            'member_count': member_count,
            'student_count': student_count,
            'total_assignments': total_assignments,
            'submissions': submission_stats,
            'meetings': meeting_stats
        }
    }), 200
