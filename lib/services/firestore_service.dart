import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  // Singleton pattern — same as AuthService
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  // FirebaseFirestore.instance is itself a singleton
  // We store it for convenience
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Reference to users collection
  // CollectionReference is just a pointer — no network call yet
  CollectionReference get _usersCollection => _db.collection('users');

  // ─── CREATE ────────────────────────────────────────────────

  // Save user profile after signup/login
  // Called every time user signs in — uses merge:true so existing
  // data is not overwritten, only new fields are added
  Future<void> saveUserProfile(User user) async {
    await _usersCollection.doc(user.uid).set(
      {
        'uid': user.uid,
        'email': user.email,
        'displayName': user.displayName ?? '',
        'photoURL': user.photoURL ?? '',
        'emailVerified': user.emailVerified,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
      },
      // merge: true — if document exists, only update provided fields
      // if document doesn't exist, create it
      // Without this, every login would OVERWRITE the entire document
      SetOptions(merge: true),
    );
  }

  // Add a new post for current user
  // addDoc auto-generates a unique document ID
  Future<DocumentReference> addPost({
    required String userId,
    required String title,
    required String content,
  }) async {
    return await _db.collection('posts').add({
      'userId': userId,
      'title': title,
      'content': content,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ─── READ ──────────────────────────────────────────────────

  // Get user profile ONCE — Future based
  // Use this when you just need to display profile data
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    DocumentSnapshot doc = await _usersCollection.doc(uid).get();

    // doc.exists — false if document not found
    if (!doc.exists) return null;

    // doc.data() returns dynamic — cast to Map
    return doc.data() as Map<String, dynamic>?;
  }

  // Get user profile as STREAM — real-time updates
  // Use this when profile changes should reflect immediately in UI
  Stream<DocumentSnapshot> getUserProfileStream(String uid) {
    return _usersCollection.doc(uid).snapshots();
  }

  // Get all posts by a specific user — ordered by date
  Stream<QuerySnapshot> getUserPostsStream(String userId) {
    return _db
        .collection('posts')
        .where('userId', isEqualTo: userId) // filter by user
        .orderBy('createdAt', descending: true) // newest first
        .snapshots();
  }

  // ─── UPDATE ────────────────────────────────────────────────

  // Update specific fields only — does not touch other fields
  // update() vs set(merge:true):
  // update() — fails if document doesn't exist
  // set(merge:true) — creates document if it doesn't exist
  Future<void> updateUserProfile({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    // Always add updatedAt when updating
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _usersCollection.doc(uid).update(data);
  }

  // Update a post
  Future<void> updatePost({
    required String postId,
    required String title,
    required String content,
  }) async {
    await _db.collection('posts').doc(postId).update({
      'title': title,
      'content': content,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ─── DELETE ────────────────────────────────────────────────

  // Delete a post
  Future<void> deletePost(String postId) async {
    await _db.collection('posts').doc(postId).delete();
  }

  // ─── QUERIES ───────────────────────────────────────────────

  // Get all posts with a limit — pagination
  Future<QuerySnapshot> getRecentPosts({int limit = 10}) async {
    return await _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(limit) // never fetch unlimited data in production
        .get();
  }

  // Update profile picture URL in Firestore
  Future<void> updateProfilePicture({
    required String uid,
    required String photoURL,
  }) async {
    await _usersCollection.doc(uid).update({
      'photoURL': photoURL,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}