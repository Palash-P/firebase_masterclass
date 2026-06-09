import 'dart:ui';
import 'services/analytics_service.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'services/remote_config_service.dart';

// Must be a top-level function — not inside any class
// FCM calls this in a separate isolate when app is terminated
// Cannot use setState, Navigator, or any UI here
// Can only do background work — save to local DB, update Firestore
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  print('Background message: ${message.messageId}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ── Crashlytics Setup ──────────────────────────────────────

  // Pass all uncaught Flutter framework errors to Crashlytics
  // These are errors in widget build methods, gesture handlers etc.
  // Without this, Flutter catches these errors itself and they
  // never reach Crashlytics
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;

  // Pass all uncaught async errors outside Flutter framework to Crashlytics
  // These are errors in Future, Stream, isolates etc.
  // PlatformDispatcher catches everything Flutter misses
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true; // true = error is handled, don't propagate further
  };


  // Register background handler BEFORE runApp
  // Must be called early — before any other Firebase calls
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  // Initialize Remote Config before app starts
  // So values are ready when first screen builds
  await RemoteConfigService().initialize();

  await AuthService().initializeGoogleSignIn();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Firebase Masterclass',
      debugShowCheckedModeBanner: false,
        // Add this — automatically tracks screen views via Navigator
      navigatorObservers: [
        AnalyticsService().observer,
      ],  
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasData) {
            return HomeScreen();
          }
          return const LoginScreen();
        },
      ),
    );
  }
}