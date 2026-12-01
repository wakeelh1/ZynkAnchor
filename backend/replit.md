# Workshop Classroom & Meetings App

## Overview
A comprehensive educational platform combining classroom management with video meeting capabilities. Built with Flask backend and Progressive Web App frontend.

## Technology Stack
- **Backend**: Flask REST API with SQLAlchemy ORM
- **Database**: PostgreSQL (Replit built-in - same as Supabase uses)
- **Authentication**: JWT-based authentication (replaces Firebase Auth)
- **Video Meetings**: Jitsi Meet integration
- **Frontend**: Progressive Web App (works on mobile browsers)

## Architecture Notes
- Uses PostgreSQL directly with SQLAlchemy ORM (Supabase uses PostgreSQL under the hood)
- JWT authentication provides secure, stateless auth tokens
- All classroom-scoped endpoints include membership authorization checks
- Jitsi provides video conferencing without custom WebRTC implementation

## Project Structure
```
backend/
├── app.py              # Main Flask application
├── models/
│   └── __init__.py     # SQLAlchemy models (User, Classroom, Assignment, etc.)
├── routes/
│   ├── auth.py         # Authentication endpoints
│   ├── classrooms.py   # Classroom management
│   ├── assignments.py  # Assignment & submission handling
│   ├── meetings.py     # Meeting scheduling & Jitsi integration
│   ├── admin.py        # Admin dashboard & analytics
│   └── notifications.py# Notification system
├── static/
│   ├── css/style.css   # Application styles
│   └── js/
│       ├── api.js      # API client
│       └── app.js      # Frontend application logic
└── templates/
    └── index.html      # Main HTML template
```

## Features
- **User Roles**: Student, Teacher, Admin with role-based access control
- **Classrooms**: Create, join with codes, manage members
- **Assignments**: Create, submit, grade with feedback
- **Meetings**: Schedule or instant meetings via Jitsi
- **Notifications**: In-app notification system
- **Admin Dashboard**: User management, analytics
- **Dark/Light Theme**: User preference support

## API Endpoints
- `/api/auth/*` - Authentication (register, login, profile)
- `/api/classrooms/*` - Classroom CRUD operations
- `/api/assignments/*` - Assignment management
- `/api/meetings/*` - Meeting scheduling
- `/api/notifications/*` - Notification handling
- `/api/admin/*` - Admin operations

## User Preferences
- Theme preference stored per user
- Notification preferences configurable
- Default meeting duration for teachers

## Running the App
The app runs on port 5000 with the Flask development server.

## Recent Changes
- Feb 2026: Initial implementation
- Using PostgreSQL with SQLAlchemy (equivalent to Supabase database)
- JWT authentication (equivalent to Supabase Auth)
- Added classroom membership authorization checks
- Jitsi Meet for video conferencing
