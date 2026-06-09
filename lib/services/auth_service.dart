import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_masterclass/services/fcm_service.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'firestore_service.dart';

class AuthService {
  // Singleton pattern — only one instance exists in the entire app
  // Every time you write AuthService() you get the SAME instance
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> initializeGoogleSignIn() async {
    await _googleSignIn.initialize();
  }

  Future<UserCredential?> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      // Save profile to Firestore immediately after signup
      await FirestoreService().saveUserProfile(result.user!);
      return result;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  Future<UserCredential?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      // Save profile to Firestore immediately after login
      await FirestoreService().saveUserProfile(result.user!);
      return result;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount googleUser =
          await _googleSignIn.authenticate();

      final String? idToken = googleUser.authentication.idToken;

      final GoogleSignInClientAuthorization? authorization =
          await googleUser.authorizationClient
              .authorizationForScopes(['email', 'profile']);

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: authorization?.accessToken,
      );

      UserCredential result = await _auth.signInWithCredential(credential);
      // Save/update profile for Google users too
      await FirestoreService().saveUserProfile(result.user!);
      return result;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  // Send verification email to current user
  Future<void> sendEmailVerification() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  Future<void> signOut() async {
    // Delete FCM token before signing out
    await FCMService().deleteToken();
    await _auth.signOut();
  }
}