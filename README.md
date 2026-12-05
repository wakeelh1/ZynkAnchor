# ZynkAnchor

A mobile app for running a class online. Teachers create classrooms, post announcements, set and grade assignments, and start live video meetings. Students join with a code, submit work, see grades, and join meetings with a short meeting code.

Built with **Flutter** (app) and **Flask** (backend API), with **PostgreSQL** for data and **JaaS** (Jitsi as a Service) for video calls.

Author: Wakeel Hussain

## Features

- Student, teacher and admin roles, with login that stays saved on the phone
- Classrooms with 6-character join codes, member lists and announcements
- Assignments with due dates, submissions, late marking, grades and feedback
- Live video meetings inside the app. The teacher starts a meeting and gets an 8-character code. Students enter the code to join. The teacher joins as moderator, with no browser login.
- Meeting attendance list for teachers
- Class overview for teachers (students, work to grade, live meetings)
- In-app alerts that refresh every 20 seconds, with an unread badge
- Admin dashboard to manage users and classrooms
- Dark mode, splash screen

## Project structure

```
ZynkAnchor/
  app/        Flutter app (lib/screens, lib/services, lib/models, lib/widgets)
  backend/    Flask API
    backend/  Python package: app.py, models, routes, jaas.py, seed.py
    smoke_test.py
    requirements.txt
```

More detail, including every screen, table and API endpoint, is in `ZynkAnchor_Documentation.md`.

## Requirements

- Python 3.12 (3.11 or newer should also work)
- Flutter 3.38 or newer, with the Android SDK (run `flutter doctor`)
- A phone with USB debugging, an emulator, or Chrome

## 1. Run the backend

```bash
cd backend
python -m venv venv
# Windows PowerShell:
venv\Scripts\activate
# Mac or Linux:
# source venv/bin/activate
python -m pip install -r requirements.txt
```

Start the server with demo data. It uses a local SQLite file when `DATABASE_URL` is not set.

```powershell
# Windows PowerShell
$env:SEED_DEMO="1"
python -m backend.app
```

```bash
# Mac or Linux
SEED_DEMO=1 python -m backend.app
```

Open http://localhost:5000/api/health. It should show `healthy`.

Run the tests (they use a temporary database):

```bash
python smoke_test.py
```

It should end with `ALL PASSED`.

### Environment variables

| Name | Meaning |
|---|---|
| `DATABASE_URL` | PostgreSQL address. If missing, a local SQLite file is used. |
| `SESSION_SECRET` | Secret that signs login tokens. Set a long random value on any real server. |
| `SEED_DEMO` | Set to `1` to create demo users when the database is empty. |
| `JAAS_APP_ID` | JaaS App ID (optional, see below). |
| `JAAS_KID` | JaaS Key ID (optional). |
| `JAAS_PRIVATE_KEY` | JaaS private key, PEM text (optional). |
| `PORT` | Port for `python -m backend.app`. Default 5000. |

## 2. Run the Flutter app

```bash
cd app
flutter pub get
```

Chrome:

```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:5000
```

Android emulator (it reaches your computer at `10.0.2.2`):

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

Real phone: use the live server. Without `--dart-define`, the app uses the default address set in `app/lib/services/api_service.dart`.

```bash
flutter run --release --target-platform android-arm64
```

The in-app video call works on Android and iOS. On Chrome, Join opens the call in a browser tab.

## Demo accounts

When the server starts with `SEED_DEMO=1` and an empty database, it creates:

| Email | Password | Role |
|---|---|---|
| teacher@workshop.app | Demo@1234 | Teacher |
| student@workshop.app | Demo@1234 | Student |

There is also a demo classroom with the join code `DEMO01`. You can register your own accounts as well.

## 3. Video meetings with JaaS (optional)

Without JaaS, meetings use the public meet.jit.si server, where the first person has to log in through a browser. With JaaS, the teacher joins as moderator straight away.

1. Create a free account at https://jaas.8x8.vc (free plan: 25 monthly active users).
2. Make a key pair (`python -m pip install cryptography` first):

```bash
python -c "from cryptography.hazmat.primitives.asymmetric import rsa; from cryptography.hazmat.primitives import serialization as s; k=rsa.generate_private_key(public_exponent=65537,key_size=2048); open('jaas_private.pem','wb').write(k.private_bytes(s.Encoding.PEM,s.PrivateFormat.PKCS8,s.NoEncryption())); open('jaas_public.pem','wb').write(k.public_key().public_bytes(s.Encoding.PEM,s.PublicFormat.SubjectPublicKeyInfo))"
```

3. In the JaaS console, add the contents of `jaas_public.pem` under API Keys. Copy the App ID and the Key ID.
4. Set `JAAS_APP_ID`, `JAAS_KID` and `JAAS_PRIVATE_KEY` (the whole `jaas_private.pem` text) on the server and restart it.
5. Start a new meeting. Never commit or share the `.pem` files.

## 4. Build the Android APK

```bash
cd app
flutter build apk --release --target-platform android-arm64
```

The APK is at `app/build/app/outputs/flutter-apk/app-release.apk`. The app name on the phone is set in `app/android/app/src/main/AndroidManifest.xml`.

Build notes:

- On a computer with little RAM, Gradle may crash. Lower the memory in `app/android/gradle.properties` (for example `-Xmx3G`) and close other programs.
- If the build says a package was "compiled against android-34", change `compileSdk 34` to `35` in the `android/build.gradle` of the `jitsi_meet_flutter_sdk` package inside your Flutter pub cache. This is outside the project, so repeat it on each computer.
- ProGuard rules are in `app/android/app/proguard-rules.pro`.
- If the in-app call crashes, set `_inAppSupported` to `false` in `app/lib/services/jitsi_service.dart` to open meetings in the browser instead.

## 5. Deployment (free tier)

- **Database:** Neon (PostgreSQL). Copy the connection string that ends with `?sslmode=require`.
- **Backend:** Render web service. Root Directory `backend`, Build Command `pip install -r requirements.txt`, Start Command `gunicorn backend.app:app`. Add the environment variables above.
- **App:** set the default server address in `app/lib/services/api_service.dart` to your Render address and rebuild the APK.

The free Render service sleeps after 15 idle minutes, so the first request can take about a minute.

## Known limitations

- No real push notifications. Alerts appear inside the app and refresh every 20 seconds.
- No login rate limiting. Anyone can register as a teacher.
- Meeting codes are not secret. Anyone with a code can join that meeting.
- Free hosting limits: Render sleeps when idle, JaaS free plan allows 25 monthly active users.

## Security notes

- Never commit `.env` files, the JaaS `.pem` keys or the database connection string.
- Change the demo passwords before using the app with real people.