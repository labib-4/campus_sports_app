import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<UserModel> getCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No authenticated user is available.');
    }

    final document = await _db.collection('users').doc(user.uid).get();
    final data = document.data();
    if (!document.exists || data == null) {
      throw StateError('The current user profile could not be found.');
    }

    return UserModel.fromMap(data);
  }

  Future<void> updateCurrentUserProfile({
    required String studentId,
    required String department,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No authenticated user is available.');
    }

    await _db.collection('users').doc(user.uid).update({
      'studentId': studentId.trim(),
      'department': department.trim(),
    });
  }

  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null ||
        email == null ||
        !user.providerData.any(
          (provider) => provider.providerId == EmailAuthProvider.PROVIDER_ID,
        )) {
      throw FirebaseAuthException(code: 'provider-not-supported');
    }

    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: currentPassword),
    );
    await user.updatePassword(newPassword);
  }

  // Sign Up with Email
  Future<UserCredential?> signUpWithEmail({
    required String email,
    required String password,
    required String studentId,
    required String department,
  }) async {
    try {
      UserCredential res = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (res.user != null) {
        UserModel newUser = UserModel(
          uid: res.user!.uid,
          studentId: studentId,
          department: department,
          emailOrPhone: email,
        );

        // Save user info in Firestore database
        await _db.collection('users').doc(res.user!.uid).set(newUser.toMap());
      }
      return res;
    } catch (e) {
      rethrow;
    }
  }

  // Sign In with Email
  Future<UserCredential?> signInWithEmail(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      rethrow;
    }
  }

  // Sign Out
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
