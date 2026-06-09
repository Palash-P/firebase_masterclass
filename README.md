# Firebase Masterclass

A Flutter app covering all Firebase services from scratch.

## Firebase Setup (Required)

This repo excludes Firebase config files for security.
To run this project:

1. Create a Firebase project at console.firebase.google.com
2. Run `flutterfire configure` in the project root
3. Select your Firebase project
4. This generates `lib/firebase_options.dart` and `android/app/google-services.json` automatically

## Services Covered
- Firebase Auth (Email/Password, Google Sign-In)
- Cloud Firestore
- Firebase Storage
- FCM Push Notifications
- Crashlytics
- Analytics
- Remote Config