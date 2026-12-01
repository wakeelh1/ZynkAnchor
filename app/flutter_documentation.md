# Workshop Flutter Frontend — Technical Documentation

## 1. Project Overview & Architecture

**Workshop** is a cross-platform Classroom & Video Meetings client built with Flutter. Originally scaffolded to connect to a Python REST backend (migrating from Flask to FastAPI), it provides role-based classroom management, assignments and grading, Jitsi Meet video conferencing, real-time notifications, and an administrative dashboard.

### Tech Stack & Dependencies (`pubspec.yaml`)
* **Framework:** Flutter SDK (`>=3.0.0 <4.0.0`, updated for Flutter 3.47+ standalone `material_ui`)
* **UI System:** `material_ui` (Material 3 enabled with dynamic Light & Dark themes seeded from `#6C63FF`)
* **State Management:** `provider` (`ChangeNotifier` via `AuthService`)
* **Networking:** `http` REST client with centralized header injection and error handling (`ApiService`)
* **Authentication & Storage:** JWT Bearer tokens persisted via `flutter_secure_storage` (`shared_preferences` also included in dependencies)
* **External Integrations:** `url_launcher` for opening Jitsi Meet rooms in external browsers/apps
* **Utilities:** `intl` for date/time formatting

### Project Directory Structure
```text
workshop_app/
├── lib/
│   ├── main.dart                                # App entry point, MultiProvider, Light/Dark ThemeData
│   ├── models/
│   │   ├── user.dart                            # User model & role helpers (student, teacher, admin)
│   │   └── classroom.dart                       # Classroom, Assignment, Meeting, AppNotification models
│   ├── services/
│   │   ├── api_service.dart                     # HTTP wrapper (GET/POST/PUT/DELETE), JWT headers, ApiException
│   │   └── auth_service.dart                    # Login, register, auto-login, profile & theme state
│   ├── widgets/
│   │   └── loading_overlay.dart                 # Reusable modal loading spinner overlay
│   └── screens/
│       ├── home_screen.dart                     # Bottom NavigationBar + IndexedStack shell (4 or 5 tabs)
│       ├── notifications_screen.dart            # User alerts feed with mark-as-read actions
│       ├── settings_screen.dart                 # Profile card, Dark Mode switch, password reset, logout
│       ├── auth/
│       │   ├── login_screen.dart                # Email/password login form with validation
│       │   └── register_screen.dart             # Account creation with Student/Teacher role selector
│       ├── classroom/
│       │   ├── classrooms_screen.dart           # Classroom list, create classroom (teacher), join via code
│       │   └── classroom_detail_screen.dart     # 4-tab view: Info/Announcements, Work, Meet, People
│       ├── assignment/
│       │   ├── assignments_screen.dart          # Classroom assignment list & creation modal (teacher)
│       │   └── assignment_detail_screen.dart    # Student text submission & teacher grading modal
│       ├── meeting/
│       │   ├── meetings_overview_screen.dart    # Cross-classroom aggregator for active/live meetings
│       │   └── meetings_screen.dart             # Per-classroom instant & scheduled Jitsi meetings
│       └── admin/
│           └── admin_screen.dart                # 3-tab Admin Dashboard: Overview stats, Users, Classes
└── test/
    └── widget_test.dart                         # Widget tests with mocked flutter_secure_storage
```

### Role-Based Access Control (RBAC)
User permissions are governed by `User.role` (`student`, `teacher`, or `admin`):
* **Student (`isStudent`):** Join classrooms via 6-character join codes, view announcements, submit text-based assignments, view grades/feedback, and join active Jitsi meetings.
* **Teacher (`isTeacher`):** All student capabilities plus creating classrooms, posting announcements, creating assignments, grading student submissions, and launching instant or scheduled meetings.
* **Admin (`isAdmin`):** Unlocks a 5th **Admin** tab in `HomeScreen` featuring platform-wide analytics, user account activation/deactivation, user role reassignment, and a global classroom directory.

---

## 2. Component, Model & Screen Breakdown

### Data Models (`lib/models/`)
* **`User` (`user.dart`):** Stores `id`, `email`, `name`, `role`, `theme`, `defaultMeetingDuration`, `isActive`, and `createdAt`. Exposes getters `isTeacher`, `isAdmin`, and `isStudent`.
* **`Classroom` (`classroom.dart`):** Stores `id`, `name`, `description`, `joinCode`, `createdBy`, `creatorName`, `startDate`, `endDate`, `createdAt`, `memberCount`, and `role`.
* **`Assignment` (`classroom.dart`):** Stores `id`, `classroomId`, `title`, `description`, `dueDate`, `maxPoints`, `createdAt`, `status` (mapped from `submission_status`), `grade`, and `feedback`.
* **`Meeting` (`classroom.dart`):** Stores `id`, `classroomId`, `title`, `scheduledAt`, `duration` (defaults to `60`), `jitsiRoomName`, `jitsiUrl`, `isActive`, `createdAt`, and `creatorName`.
* **`AppNotification` (`classroom.dart`):** Stores `id`, `type` (`assignment`, `meeting`, `grade`, `announcement`), `title`, `message`, `isRead`, and `createdAt`.

### Core Services (`lib/services/`)
* **`ApiService` (`api_service.dart`):**
  * Manages JWT persistence under key `'auth_token'` in `FlutterSecureStorage`.
  * Attaches `Content-Type: application/json` and `Authorization: Bearer <token>` to authenticated requests.
  * Exposes static `get`, `post`, `put`, and `delete` helpers returning `Map<String, dynamic>` and throwing `ApiException(message, statusCode)` on non-2xx responses.
* **`AuthService` (`auth_service.dart`):**
  * Automatically checks for a stored JWT on initialization (`_tryAutoLogin`) and fetches `/api/auth/profile`.
  * Syncs dark/light theme preference (`_isDarkMode`) both locally and remotely via `PUT /api/auth/profile`.

### UI Screens & Widgets (`lib/screens/` & `lib/widgets/`)
* **`HomeScreen`:** Uses `IndexedStack` to preserve tab state across **Classes**, **Meetings**, **Alerts**, **Settings**, and (for admins) **Admin**.
* **`ClassroomsScreen` & `ClassroomDetailScreen`:** Lists enrolled/created classes. Inside a class, provides tabs for **Info** (join code copy + announcements), **Work** (`AssignmentsScreen`), **Meet** (`MeetingsScreen`), and **People** (member roster).
* **`AssignmentsScreen` & `AssignmentDetailScreen`:** Displays assignment status badges (`graded`, `submitted`, or pending). Students submit text responses; teachers grade ungraded submissions with points and feedback.
* **`MeetingsOverviewScreen` & `MeetingsScreen`:** `MeetingsOverviewScreen` polls `/api/classrooms` and `/api/meetings/classroom/:id` to surface all live meetings (`is_active == true`). `MeetingsScreen` lets teachers start instant meetings or schedule future ones and launches `jitsi_url` externally.
* **`NotificationsScreen` & `SettingsScreen`:** Displays typed notification cards with single/bulk read actions; Settings handles theme toggling, password updates, and logout.
* **`AdminScreen`:** Displays 6 KPI cards (`total_users`, `students`, `teachers`, `total_classrooms`, `total_assignments`, `total_meetings`), user management actions, and classroom stats.
* **`LoadingOverlay`:** Reusable `Stack` widget rendering a semi-transparent barrier and centered `CircularProgressIndicator`.

---

## 3. FastAPI Backend Integration Contract

When connecting the FastAPI backend, ensure all endpoints accept/return JSON matching the exact keys expected by the Flutter models and screens:

| Domain | Method | Endpoint | Request Body | Expected JSON Response |
| :--- | :--- | :--- | :--- | :--- |
| **Auth** | `POST` | `/api/auth/login` | `{"email", "password"}` | `{"token": "...", "user": {...}}` |
| **Auth** | `POST` | `/api/auth/register` | `{"name", "email", "password", "role"}` | `{"token": "...", "user": {...}}` |
| **Auth** | `GET` | `/api/auth/profile` | *None (Bearer Token)* | `{"user": {...}}` or `{...user fields...}` |
| **Auth** | `PUT` | `/api/auth/profile` | `{"theme": "dark" \| "light"}` | `{"user": {...}}` |
| **Auth** | `POST` | `/api/auth/change-password` | `{"old_password", "new_password"}` | `{"message": "..."}` (200 OK) |
| **Classrooms** | `GET` | `/api/classrooms` | *None* | `{"classrooms": [Classroom...]}` |
| **Classrooms** | `POST` | `/api/classrooms` | `{"name", "description"}` | `{"classroom": {...}}` |
| **Classrooms** | `POST` | `/api/classrooms/join` | `{"join_code"}` | `{"classroom": {...}}` |
| **Classrooms** | `GET` | `/api/classrooms/{id}/members` | *None* | `{"members": [{"id", "name", "email", "role"}]}` |
| **Classrooms** | `GET` | `/api/classrooms/{id}/announcements` | *None* | `{"announcements": [{"id", "content", "author_name", "created_at"}]}` |
| **Classrooms** | `POST` | `/api/classrooms/{id}/announcements` | `{"content"}` | `{"announcement": {...}}` |
| **Assignments** | `GET` | `/api/assignments/classroom/{id}` | *None* | `{"assignments": [Assignment...]}` |
| **Assignments** | `POST` | `/api/assignments` | `{"classroom_id", "title", "description", "max_points", "due_date?"}` | `{"assignment": {...}}` |
| **Assignments** | `GET` | `/api/assignments/{id}/submissions` | *None* | `{"submissions": [{"id", "student_name", "content", "grade", "feedback"}]}` |
| **Assignments** | `POST` | `/api/assignments/{id}/submit` | `{"content"}` | `{"submission": {...}}` |
| **Assignments** | `POST` | `/api/assignments/grade/{submissionId}` | `{"grade": int, "feedback": str}` | `{"submission": {...}}` |
| **Meetings** | `GET` | `/api/meetings/classroom/{id}` | *None* | `{"meetings": [Meeting...]}` |
| **Meetings** | `POST` | `/api/meetings` | `{"classroom_id", "title", "is_instant?", "scheduled_at?"}` | `{"meeting": {"jitsi_url": "...", ...}}` |
| **Meetings** | `POST` | `/api/meetings/{id}/join` | `{}` | `{"jitsi_url": "..."}` |
| **Notifications** | `GET` | `/api/notifications` | *None* | `{"notifications": [AppNotification...]}` |
| **Notifications** | `POST` | `/api/notifications/{id}/read` | `{}` | `{"status": "ok"}` |
