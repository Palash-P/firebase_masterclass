import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  // Singleton pattern
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  // ── Pick Image from Gallery ────────────────────────────────
  Future<File?> pickImageFromGallery() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      // Compress image before upload — important for performance
      // imageQuality 0-100, 80 is good balance of quality vs size
      imageQuality: 80,
      // Limit dimensions — no need for full resolution profile pics
      maxWidth: 512,
      maxHeight: 512,
    );

    if (pickedFile == null) return null; // user cancelled picker
    return File(pickedFile.path);
  }

  // ── Pick Image from Camera ─────────────────────────────────
  Future<File?> pickImageFromCamera() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
      maxWidth: 512,
      maxHeight: 512,
    );

    if (pickedFile == null) return null;
    return File(pickedFile.path);
  }

  // ── Upload Profile Picture ─────────────────────────────────
  // Returns download URL after successful upload
  // onProgress callback — lets UI show upload percentage
  Future<String> uploadProfilePicture({
    required String uid,
    required File imageFile,
    Function(double)? onProgress,
  }) async {
    // Storage path — users/uid/profile.jpg
    // Using fixed filename 'profile.jpg' means uploading a new photo
    // automatically overwrites the old one — no orphaned files
    final Reference ref = _storage
        .ref()
        .child('users')
        .child(uid)
        .child('profile.jpg');

    // UploadTask — represents the ongoing upload
    // We use putFile for uploading a File object from device
    final UploadTask uploadTask = ref.putFile(
      imageFile,
      // Metadata tells Storage what kind of file this is
      // Important for browser/app to render it correctly
      SettableMetadata(contentType: 'image/jpeg'),
    );

    // Listen to upload progress
    // TaskSnapshot gives bytes transferred vs total bytes
    uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
      if (onProgress != null) {
        double progress =
            snapshot.bytesTransferred / snapshot.totalBytes;
        onProgress(progress); // 0.0 to 1.0
      }
    });

    // Wait for upload to complete
    final TaskSnapshot completedTask = await uploadTask;

    // Get the public download URL
    // This is what you save to Firestore and use in NetworkImage
    final String downloadUrl =
        await completedTask.ref.getDownloadURL();

    return downloadUrl;
  }

  // ── Delete Profile Picture ─────────────────────────────────
  Future<void> deleteProfilePicture(String uid) async {
    try {
      await _storage
          .ref()
          .child('users')
          .child(uid)
          .child('profile.jpg')
          .delete();
    } catch (e) {
      // File might not exist — ignore error
      // This happens when user never uploaded a profile picture
    }
  }
}