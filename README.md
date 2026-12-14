# FitHub

A role-based Flutter app for managing gym members, trainers, attendance, and fitness progress.

## Features

- Role-specific experiences for administrators, trainers, and clients.
- Member management, fees, payment history, and announcements for administrators.
- Assigned-client management, workout and diet planning, and body-progress logging for trainers.
- Daily workout and attendance progress tracking for clients.
- QR-based check-in and Firebase Cloud Messaging notifications.

## Tech stack

- Flutter and Dart
- Firebase Authentication
- Cloud Firestore
- Firebase Cloud Messaging

## Screenshots

| Admin sign-in | Client sign-in |
| --- | --- |
| ![Admin sign-in screen](docs/screenshots/admin-login.png) | ![Client sign-in screen](docs/screenshots/client-login.png) |

## Run locally

1. Install the [Flutter SDK](https://docs.flutter.dev/get-started/install) and set up an Android emulator or physical Android device.
2. Create a Firebase project and enable Email/Password Authentication, Cloud Firestore, and Cloud Messaging.
3. Download your Firebase Android configuration file and place it at `android/app/google-services.json`. This local file is intentionally ignored by Git.
4. Install dependencies:

   ```bash
   flutter pub get
   ```

5. Start the app:

   ```bash
   flutter run
   ```

> Do not commit Firebase configuration, `.env` files, service-account keys, signing keys, or real user credentials. Restrict Firebase API keys and protect Firestore with appropriate security rules before deploying.
