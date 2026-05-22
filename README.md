# sezim_app

A new Flutter project.

## Backend and Cloud MongoDB

Flutter app must connect only to the backend API. Do not put MongoDB credentials
into the mobile app.

1. Create a MongoDB Atlas cluster.
2. Create a database user with a strong password.
3. In Atlas Network Access, allow the IP address of the machine/server that runs
   `backend/server.js`.
4. Copy `backend/.env.example` to `backend/.env` and fill `MONGODB_URI`,
   `JWT_SECRET`, SMTP variables, and optional `CORS_ORIGIN`.
5. Run the backend:

```bash
cd backend
npm install
npm start
```

6. Run Flutter with the backend URL:

```bash
flutter run --dart-define=API_BASE_URL=https://your-api.example.com
```

For local Android emulator development, the app defaults to
`http://10.0.2.2:5050`. For iOS simulator and desktop it defaults to
`http://127.0.0.1:5050`.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## iPhone LAN Run (No Cable After Pairing)

1. Start backend:

```bash
./scripts/start_backend_lan.sh
```

2. In another terminal, verify LAN health:

```bash
./scripts/check_lan_backend.sh
```

3. Open the printed `http://<mac-ip>:5050/api/health/ping` URL in iPhone Safari.

4. Run Flutter on iPhone:

```bash
./scripts/run_iphone_lan.sh <device_id>
```

If `device_id` is omitted, script tries to pick the first iPhone from `flutter devices`.
