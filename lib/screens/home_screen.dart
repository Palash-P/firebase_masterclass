import 'package:firebase_masterclass/screens/posts_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import 'dart:io';
import '../services/storage_service.dart';
import '../services/fcm_service.dart';
import '../services/crashlytics_service.dart';
import '../services/analytics_service.dart';
import '../services/remote_config_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final RemoteConfigService _remoteConfig = RemoteConfigService();

  double _uploadProgress = 0;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    // Initialize FCM when home screen loads
    // This is after login — user is authenticated
    // So we can save token to their Firestore document
    FCMService().initialize();
    // Set user identifier so crashes are linked to this user
    CrashlyticsService().setUserIdentifier();
    // Log breadcrumb — user reached home screen
    CrashlyticsService().log('User opened HomeScreen');
    // Set current screen for crash context
    CrashlyticsService().setCustomKeys(screenName: 'HomeScreen');

    // Analytics
    AnalyticsService().logScreenView('HomeScreen');
    AnalyticsService().setUserProperties();

    // Listen for Remote Config changes in real-time
    // When you change a value in Firebase Console,
    // UI rebuilds automatically without app restart
    _remoteConfig.listenForUpdates(() {
      if (mounted) setState(() {});
    });
  }

  // Show bottom sheet to pick image source
  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _uploadProfilePicture(fromCamera: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take a Photo'),
              onTap: () {
                Navigator.pop(context);
                _uploadProfilePicture(fromCamera: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadProfilePicture({required bool fromCamera}) async {
    // Step 1 — pick image
    File? imageFile = fromCamera
        ? await _storageService.pickImageFromCamera()
        : await _storageService.pickImageFromGallery();

    if (imageFile == null) return; // user cancelled

    final user = FirebaseAuth.instance.currentUser!;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
    });

    try {
      // Step 2 — upload to Storage with progress tracking
      String downloadUrl = await _storageService.uploadProfilePicture(
        uid: user.uid,
        imageFile: imageFile,
        onProgress: (progress) {
          setState(() => _uploadProgress = progress);
        },
      );

      // Step 3 — save download URL to Firestore
      await _firestoreService.updateProfilePicture(
        uid: user.uid,
        photoURL: downloadUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated ✅')),
        );
      }
      // After saveUserProfile call — add this line
      AnalyticsService().logProfilePictureUpdated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0;
        });
      }
    }
  }

  Future<void> _reloadUser() async {
    await FirebaseAuth.instance.currentUser?.reload();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final User user = FirebaseAuth.instance.currentUser!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reloadUser,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async { 
              await _authService.signOut();
              AnalyticsService().logLogout();
             },
          ),
        ],
      ),
      body:  _remoteConfig.maintenanceMode
    // If maintenance mode is ON — show maintenance screen
    // Can be toggled from Firebase Console instantly
    // No app update needed
    ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.build, size: 64, color: Colors.orange),
            SizedBox(height: 16),
            Text(
              'App is under maintenance',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text('Please check back later'),
          ],
        ),
      )
    : SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // Banner — controlled by Remote Config
            // show_banner: false → hidden
            // show_banner: true → visible instantly
            if (_remoteConfig.showBanner)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info, color: Colors.blue),
                    const SizedBox(width: 8),
                    Expanded(
                      // Text comes from Remote Config
                      // Change it in Console without app update
                      child: Text(
                        _remoteConfig.bannerText,
                        style: const TextStyle(color: Colors.blue),
                      ),
                    ),
                  ],
                ),
              ),

            // Rest of existing home screen content
            StreamBuilder<DocumentSnapshot>(
              stream: _firestoreService.getUserProfileStream(
                  FirebaseAuth.instance.currentUser!.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const CircularProgressIndicator();
                }
                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return const Text('No profile found');
                }
                final data =
                    snapshot.data!.data() as Map<String, dynamic>;
                final String photoURL = data['photoURL'] ?? '';
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 50,
                              backgroundImage: photoURL.isNotEmpty
                                  ? NetworkImage(photoURL)
                                  : null,
                              child: photoURL.isEmpty
                                  ? const Icon(Icons.person, size: 50)
                                  : null,
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: GestureDetector(
                                onTap: _showImageSourceSheet,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_isUploading) ...[
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                              value: _uploadProgress),
                          Text(
                              '${(_uploadProgress * 100).toStringAsFixed(0)}%'),
                        ],
                        const SizedBox(height: 16),
                        Text('Profile (Live)',
                            style:
                                Theme.of(context).textTheme.titleLarge),
                        const Divider(),
                        Text('Email: ${data['email']}'),
                        Text(
                            'Name: ${data['displayName'] == '' ? 'Not set' : data['displayName']}'),
                        Text('Verified: ${data['emailVerified']}'),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => _showEditNameDialog(
                            context,
                            FirebaseAuth.instance.currentUser!.uid,
                            data['displayName'] ?? '',
                          ),
                          child: const Text('Edit Name'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 24),

            if (!FirebaseAuth.instance.currentUser!.emailVerified) ...[
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Text('Email Not Verified ❌'),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () async {
                          await _authService.sendEmailVerification();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('Verification email sent!')),
                            );
                          }
                        },
                        child: const Text('Send Verification Email'),
                      ),
                      TextButton(
                        onPressed: _reloadUser,
                        child: const Text(
                            'Already verified? Refresh'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PostsScreen(
                      userId:
                          FirebaseAuth.instance.currentUser!.uid,
                    ),
                  ),
                ),
                icon: const Icon(Icons.article),
                label: const Text('My Posts'),
              ),
            ),

            // Temporary test crash button
            const SizedBox(height: 24),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red),
              onPressed: () {
                CrashlyticsService()
                    .log('User tapped test crash button');
                CrashlyticsService().testCrash();
              },
              child: const Text(
                  'Test Crash (Remove in Production)'),
            ),
          ],
        ),
      ),
    );
  }

  // Dialog to edit display name
  void _showEditNameDialog(
    BuildContext context,
    String uid,
    String currentName,
  ) {
    final controller = TextEditingController(text: currentName);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Name'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Display Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _firestoreService.updateUserProfile(
                uid: uid,
                data: {'displayName': controller.text.trim()},
              );
              // Log analytics event
              AnalyticsService().logProfileNameUpdated();
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}