# Valarmathi Industries - Billing Software

```
valarmathi_industries/
  backend/    Node.js + Express + PostgreSQL API   (port 5001)
  frontend/   Flutter app (go_router)              (Chrome / Android / Windows)
```

## 1. Backend (start this first)

```bash
cd backend
createdb valarmathi
psql -d valarmathi -f database/schema.sql
cp .env.example .env          # set DATABASE_URL and JWT_SECRET
npm install
npm run seed                  # demo users
npm run dev                   # check: http://localhost:5001/api/health
```

## 2. Frontend

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

* Android emulator reaches the PC automatically (10.0.2.2:5001).
* Another PC / phone:  `flutter run --dart-define=API_BASE_URL=http://<PC-IP>:5001/api`
* Without backend (old mock data):  `flutter run -d chrome --dart-define=USE_BACKEND=false`

## Demo logins (username or mobile number, not email)

| Role | Username | Mobile | Password |
|---|---|---|---|
| Owner | owner | 9000000001 | owner123 |
| Sub Admin | subadmin | 9000000002 | sub123 |
| Billing Staff | billing | 9000000003 | bill123 |

Backend details: `backend/README.md`
