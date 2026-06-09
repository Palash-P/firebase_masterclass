import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CrashlyticsService {
  // Singleton
  static final CrashlyticsService _instance =
      CrashlyticsService._internal();
  factory CrashlyticsService() => _instance;
  CrashlyticsService._internal();

  final FirebaseCrashlytics _crashlytics = FirebaseCrashlytics.instance;

  // ── Set User Identifier ────────────────────────────────────
  // Links crashes to specific users in Crashlytics dashboard
  // Never set PII like email — use uid only
  Future<void> setUserIdentifier() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await _crashlytics.setUserIdentifier(user.uid);
    }
  }

  // ── Custom Keys ────────────────────────────────────────────
  // Metadata attached to crash reports
  // Helps understand app state when crash happened
  Future<void> setCustomKeys({
    required String screenName,
    String? extraInfo,
  }) async {
    await _crashlytics.setCustomKey('screen_name', screenName);
    await _crashlytics.setCustomKey('app_version', '1.0.0');
    if (extraInfo != null) {
      await _crashlytics.setCustomKey('extra_info', extraInfo);
    }
  }

  // ── Custom Logs ────────────────────────────────────────────
  // Breadcrumbs — trail of what user did before crash
  // Shows in Crashlytics dashboard under the crash report
  void log(String message) {
    _crashlytics.log(message);
  }

  // ── Record Non-Fatal Error ─────────────────────────────────
  // Use this in catch blocks for errors that don't crash the app
  // e.g. API failures, Firestore errors, parsing errors
  Future<void> recordError(
    dynamic exception,
    StackTrace? stackTrace, {
    String? reason,
    bool fatal = false,
  }) async {
    await _crashlytics.recordError(
      exception,
      stackTrace,
      reason: reason,
      fatal: fatal,
    );
  }

  // ── Test Crash ─────────────────────────────────────────────
  // Forces a crash to test Crashlytics is working
  // NEVER call this in production — only for testing
  void testCrash() {
    _crashlytics.crash();
  }
}