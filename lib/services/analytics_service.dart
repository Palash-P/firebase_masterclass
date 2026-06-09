import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AnalyticsService {
  // Singleton
  static final AnalyticsService _instance = AnalyticsService._internal();
  factory AnalyticsService() => _instance;
  AnalyticsService._internal();

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  // FirebaseAnalyticsObserver — automatically tracks screen views
  // Pass this to MaterialApp's navigatorObservers
  FirebaseAnalyticsObserver get observer =>
      FirebaseAnalyticsObserver(analytics: _analytics);

  // ── User Properties ────────────────────────────────────────
  // Set once after login — persists across sessions
  Future<void> setUserProperties() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Set user ID — links all events to this user
    await _analytics.setUserId(id: user.uid);

    // Custom user property — account type
    await _analytics.setUserProperty(
      name: 'account_type',
      value: 'free', // change to 'premium' when user upgrades
    );

    // Sign in method — useful for understanding auth preferences
    await _analytics.setUserProperty(
      name: 'sign_in_method',
      value: user.providerData.first.providerId,
      // providerId values:
      // 'password' — email/password
      // 'google.com' — Google Sign-In
      // 'phone' — Phone OTP
    );
  }

  // ── Screen Tracking ────────────────────────────────────────
  // Call this in initState of each screen
  // Gives you data on which screens users visit most
  Future<void> logScreenView(String screenName) async {
    await _analytics.logScreenView(
      screenName: screenName,
      screenClass: screenName,
    );
  }

  // ── Auth Events ────────────────────────────────────────────
  Future<void> logSignUp(String method) async {
    // Firebase has a built-in sign_up event
    await _analytics.logSignUp(signUpMethod: method);
  }

  Future<void> logLogin(String method) async {
    // Firebase has a built-in login event
    await _analytics.logLogin(loginMethod: method);
  }

  Future<void> logLogout() async {
    await _analytics.logEvent(name: 'logout');
  }

  // ── Post Events ────────────────────────────────────────────
  Future<void> logPostCreated({required int contentLength}) async {
    await _analytics.logEvent(
      name: 'post_created',
      parameters: {
        'content_length': contentLength,
        // parameters must be String or int — no booleans, no doubles
      },
    );
  }

  Future<void> logPostDeleted() async {
    await _analytics.logEvent(name: 'post_deleted');
  }

  Future<void> logPostUpdated() async {
    await _analytics.logEvent(name: 'post_updated');
  }

  // ── Profile Events ─────────────────────────────────────────
  Future<void> logProfilePictureUpdated() async {
    await _analytics.logEvent(name: 'profile_picture_updated');
  }

  Future<void> logProfileNameUpdated() async {
    await _analytics.logEvent(name: 'profile_name_updated');
  }

  // ── Search Event ───────────────────────────────────────────
  // Firebase has built-in search event
  Future<void> logSearch(String searchTerm) async {
    await _analytics.logSearch(searchTerm: searchTerm);
  }

  // ── Custom Event with Parameters ───────────────────────────
  // Generic method for any custom event
  Future<void> logCustomEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    await _analytics.logEvent(
      name: name,
      parameters: parameters,
    );
  }
}