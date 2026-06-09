import 'package:firebase_remote_config/firebase_remote_config.dart';

class RemoteConfigService {
  // Singleton
  static final RemoteConfigService _instance =
      RemoteConfigService._internal();
  factory RemoteConfigService() => _instance;
  RemoteConfigService._internal();

  final FirebaseRemoteConfig _remoteConfig = FirebaseRemoteConfig.instance;

  // ── Initialize ─────────────────────────────────────────────
  Future<void> initialize() async {
    // Set config settings
    await _remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        // In development — fetch immediately, no cache
        // In production — change to Duration(hours: 12)
        fetchTimeout: const Duration(minutes: 1),
        minimumFetchInterval: Duration.zero,
        // Duration.zero = always fetch fresh — development only
        // Never use Duration.zero in production
        // Production: const Duration(hours: 12)
      ),
    );

    // Set default values — used when Firebase unreachable
    // Keys must match exactly what you created in Firebase Console
    await _remoteConfig.setDefaults({
      'show_banner': false,
      'banner_text': 'Welcome to Firebase Masterclass!',
      'max_posts': 10,
      'maintenance_mode': false,
    });

    // Fetch and activate latest values from Firebase
    await fetchAndActivate();
  }

  // ── Fetch and Activate ─────────────────────────────────────
  Future<void> fetchAndActivate() async {
    try {
      // fetchAndActivate returns true if new values were fetched
      // returns false if values were already up to date
      bool updated = await _remoteConfig.fetchAndActivate();
      print('Remote Config updated: $updated');
    } catch (e) {
      // If fetch fails — app continues with last cached or default values
      // Never throw here — Remote Config failure should never crash app
      print('Remote Config fetch failed: $e');
    }
  }

  // ── Getters ────────────────────────────────────────────────
  // These read from locally cached values — no network call
  // Always fast, always available

  bool get showBanner => _remoteConfig.getBool('show_banner');

  String get bannerText => _remoteConfig.getString('banner_text');

  int get maxPosts => _remoteConfig.getInt('max_posts');

  bool get maintenanceMode => _remoteConfig.getBool('maintenance_mode');

  // ── Listen for real-time updates ───────────────────────────
  // onConfigUpdated stream fires when Console values change
  // No need to restart app — changes apply instantly
  void listenForUpdates(Function() onUpdate) {
    _remoteConfig.onConfigUpdated.listen((event) async {
      // Activate the new values
      await _remoteConfig.activate();
      print('Remote Config updated in real-time');
      // Notify caller to rebuild UI
      onUpdate();
    });
  }
}