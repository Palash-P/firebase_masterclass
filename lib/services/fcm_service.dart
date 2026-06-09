import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FCMService {
  // Singleton pattern
  static final FCMService _instance = FCMService._internal();
  factory FCMService() => _instance;
  FCMService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  // flutter_local_notifications plugin instance
  // Used to show notifications when app is in foreground
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // ── Initialize everything ──────────────────────────────────
  Future<void> initialize() async {
    // Step 1 — request permission (required iOS, Android 13+)
    await _requestPermission();

    // Step 2 — setup local notifications for foreground display
    await _setupLocalNotifications();

    // Step 3 — get and save FCM token
    await _initializeToken();

    // Step 4 — listen for token refresh
    _listenForTokenRefresh();

    // Step 5 — handle foreground messages
    _handleForegroundMessages();

    // Step 6 — handle notification taps when app in background
    _handleBackgroundNotificationTap();

    // Step 7 — handle notification tap when app was terminated
    await _handleTerminatedNotificationTap();
  }

  // ── Step 1 — Request Permission ───────────────────────────
  Future<void> _requestPermission() async {
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    print('FCM Permission: ${settings.authorizationStatus}');
    // authorizationStatus values:
    // authorized — user allowed
    // denied — user denied
    // notDetermined — not asked yet (iOS only)
    // provisional — quiet notifications (iOS only)
  }

  // ── Step 2 — Setup Local Notifications ────────────────────
  Future<void> _setupLocalNotifications() async {
      // Android initialization settings
      // '@mipmap/ic_launcher' is the app icon shown in notification
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // iOS initialization settings
      const DarwinInitializationSettings iosSettings =
          DarwinInitializationSettings(
        requestAlertPermission: false, // we handle permission separately
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _localNotifications.initialize(
        settings: initSettings,
        // Called when user taps a local notification
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          print('Local notification tapped: ${response.payload}');
          // payload contains data you passed when showing notification
          // Use this to navigate to specific screen
        },
      );

      // Create Android notification channel
      // Required for Android 8+ — controls notification behaviour
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'high_importance_channel', // must match AndroidManifest.xml
        'High Importance Notifications', // shown in device settings
        description: 'Used for important notifications',
        importance: Importance.high, // shows as heads-up banner
        playSound: true,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }

  // ── Step 3 — Get and Save Token ───────────────────────────
  Future<void> _initializeToken() async {
    String? token = await _messaging.getToken();
    print('FCM Token: $token');

    if (token != null) {
      await _saveTokenToFirestore(token);
    }
  }

  // Save token to Firestore under user's document
  // users/uid/fcmTokens/token (subcollection)
  // Why subcollection: one user can have multiple devices
  // each device has its own token
  Future<void> _saveTokenToFirestore(String token) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Save token in a subcollection — supports multiple devices
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('fcmTokens')
        .doc(token) // use token as document ID — prevents duplicates
        .set({
      'token': token,
      'createdAt': FieldValue.serverTimestamp(),
      'platform': 'android', // hardcoded for now
    });

    print('FCM Token saved to Firestore');
  }

  // ── Step 4 — Listen for Token Refresh ─────────────────────
  void _listenForTokenRefresh() {
    _messaging.onTokenRefresh.listen((newToken) async {
      print('FCM Token refreshed: $newToken');
      // Save new token — old token is now invalid
      await _saveTokenToFirestore(newToken);
    });
  }

  // ── Step 5 — Handle Foreground Messages ───────────────────
  void _handleForegroundMessages() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('Foreground message received: ${message.messageId}');
      print('Title: ${message.notification?.title}');
      print('Body: ${message.notification?.body}');
      print('Data: ${message.data}');

      // Show local notification manually
      // Because FCM doesn't auto-show when app is open
      _showLocalNotification(message);
    });
  }

  // Show local notification for foreground messages
  Future<void> _showLocalNotification(RemoteMessage message) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'high_importance_channel', // must match channel created above
      'High Importance Notifications',
      channelDescription: 'Used for important notifications',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    await _localNotifications.show(
      // Notification ID — use hashCode for unique ID per message
      id: message.hashCode,
      // Title and body from FCM message
      title: message.notification?.title ?? 'New Notification',
      body: message.notification?.body ?? '',
      notificationDetails: notificationDetails,
      // Payload — pass data as string for navigation on tap
      payload: message.data.toString(), 
    );
  }

  // ── Step 6 — Background Notification Tap ──────────────────
  void _handleBackgroundNotificationTap() {
    // Fires when user taps notification while app is in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('Notification tapped from background: ${message.data}');
      // TODO: Navigate to specific screen based on message.data
      // e.g. if data contains orderId, navigate to order screen
    });
  }

  // ── Step 7 — Terminated Notification Tap ──────────────────
  Future<void> _handleTerminatedNotificationTap() async {
    // getInitialMessage() returns the notification that
    // opened the app from terminated state
    // Returns null if app was opened normally
    RemoteMessage? message =
        await _messaging.getInitialMessage();

    if (message != null) {
      print('App opened from terminated via notification: ${message.data}');
      // TODO: Navigate to specific screen
    }
  }

  // ── Delete Token on Logout ─────────────────────────────────
  // Call this when user logs out
  Future<void> deleteToken() async {
    final User? user = FirebaseAuth.instance.currentUser;
    String? token = await _messaging.getToken();

    if (user != null && token != null) {
      // Remove from Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('fcmTokens')
          .doc(token)
          .delete();
    }

    // Delete from Firebase — token becomes invalid
    await _messaging.deleteToken();
    print('FCM Token deleted');
  }
}