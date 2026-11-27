import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

import '../models/user_model.dart';
import 'event_service.dart';

class MultipleAccountsException implements Exception {
  final String email;
  final List<Map<String, dynamic>> accounts;
  MultipleAccountsException({required this.email, required this.accounts});

  @override
  String toString() => 'Multiple accounts found for $email';
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  FirebaseAuth get auth => _auth;
  User? get currentUser => _auth.currentUser;

  /// Check in real-time whether a username is available.
  Future<bool> isUsernameAvailable(String username) async {
    final cleanUsername = username.trim().toLowerCase();
    if (cleanUsername.length < 3 || cleanUsername.length > 20) {
      return false;
    }
    // Only alphanumeric and underscores allowed
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(cleanUsername)) {
      return false;
    }

    final doc = await _db.collection('usernames').doc(cleanUsername).get();
    return !doc.exists;
  }

  /// Get all accounts registered with a specific email.
  Future<List<Map<String, dynamic>>> getAccountsForEmail(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    final query = await _db
        .collection('usernames')
        .where('email', isEqualTo: cleanEmail)
        .get();

    return query.docs.map((doc) => doc.data()).toList();
  }

  /// Generates sub-addressed auth email to allow multiple accounts on the same email.
  String generateAuthEmail(String email, String username) {
    final cleanEmail = email.trim().toLowerCase();
    final cleanUsername = username.trim().toLowerCase();

    if (!cleanEmail.contains('@')) {
      return '$cleanUsername@campussports.internal';
    }

    final parts = cleanEmail.split('@');
    final localPart = parts[0].split('+')[0]; // strip existing + tag if any
    final domainPart = parts[1];

    return '$localPart+$cleanUsername@$domainPart';
  }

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
    String name = '',
    required String studentId,
    required String department,
    String phoneNumber = '',
    String? photoUrl,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No authenticated user is available.');
    }

    final updateData = <String, dynamic>{
      'name': name.trim(),
      'studentId': studentId.trim(),
      'department': department.trim(),
      'phoneNumber': phoneNumber.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (photoUrl != null && photoUrl.isNotEmpty) {
      updateData['photoUrl'] = photoUrl;
    }

    await _db
        .collection('users')
        .doc(user.uid)
        .set(updateData, SetOptions(merge: true));

    // Also update FirebaseAuth displayName and photoURL if possible
    try {
      if (name.trim().isNotEmpty) {
        await user.updateDisplayName(name.trim());
      }
      if (photoUrl != null && photoUrl.isNotEmpty) {
        await user.updatePhotoURL(photoUrl);
      }
    } catch (_) {}
  }

  Future<String> uploadProfileImage(File imageFile) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No authenticated user is available.');
    }

    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images')
          .child('${user.uid}.jpg');

      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {'userId': user.uid},
      );

      final uploadTask = await storageRef.putFile(imageFile, metadata);
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      return downloadUrl;
    } on FirebaseException catch (e) {
      debugPrint(
        'Firebase Storage error: ${e.message}. Attempting fallback upload...',
      );
      try {
        final fallbackUrl = await EventService().uploadEventImage(imageFile);
        if (fallbackUrl != null && fallbackUrl.isNotEmpty) {
          return fallbackUrl;
        }
      } catch (_) {}
      rethrow;
    } catch (e) {
      debugPrint('Upload error: $e. Attempting fallback upload...');
      final fallbackUrl = await EventService().uploadEventImage(imageFile);
      if (fallbackUrl != null && fallbackUrl.isNotEmpty) {
        return fallbackUrl;
      }
      rethrow;
    }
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

  /// Sends a verification email to current user
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  /// Reloads current user state from Firebase Auth
  Future<void> reloadUser() async {
    await _auth.currentUser?.reload();
  }

  /// Sign Up with unique username and email (supports multiple accounts per email)
  Future<UserCredential?> signUpWithUsernameAndEmail({
    required String username,
    required String email,
    required String password,
    required String studentId,
    required String department,
    String name = '',
    String phoneNumber = '',
  }) async {
    final cleanUsername = username.trim().toLowerCase();
    final cleanEmail = email.trim().toLowerCase();

    // Check username availability
    final isAvailable = await isUsernameAvailable(cleanUsername);
    if (!isAvailable) {
      throw StateError('The username "@$cleanUsername" is already taken.');
    }

    final authEmail = generateAuthEmail(cleanEmail, cleanUsername);

    try {
      final res = await _auth.createUserWithEmailAndPassword(
        email: authEmail,
        password: password,
      );

      if (res.user != null) {
        // 1. Record username mapping
        await _db.collection('usernames').doc(cleanUsername).set({
          'username': cleanUsername,
          'uid': res.user!.uid,
          'email': cleanEmail,
          'authEmail': authEmail,
          'studentId': studentId.trim(),
          'department': department.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });

        // 2. Record full user document
        final newUser = UserModel(
          uid: res.user!.uid,
          username: cleanUsername,
          name: name.trim(),
          studentId: studentId.trim(),
          department: department.trim(),
          emailOrPhone: cleanEmail,
          phoneNumber: phoneNumber.trim(),
          authEmail: authEmail,
        );

        await _db.collection('users').doc(res.user!.uid).set(newUser.toMap());

        // 3. Send email verification
        try {
          await res.user!.sendEmailVerification();
        } catch (e) {
          debugPrint('Could not auto-send verification email: $e');
        }
      }

      return res;
    } catch (e) {
      rethrow;
    }
  }

  // Backwards-compatible Sign Up with Email
  Future<UserCredential?> signUpWithEmail({
    required String email,
    required String password,
    required String studentId,
    required String department,
    String name = '',
    String phoneNumber = '',
  }) async {
    // Generate a default username from studentId or email local part
    final defaultUsername = studentId.trim().isNotEmpty
        ? studentId.trim().toLowerCase()
        : email.split('@')[0].toLowerCase();

    return signUpWithUsernameAndEmail(
      username: defaultUsername,
      email: email,
      password: password,
      studentId: studentId,
      department: department,
      name: name,
      phoneNumber: phoneNumber,
    );
  }

  /// Sign In with Username or Email (supports multi-account resolution)
  Future<UserCredential?> signInWithUsernameOrEmail({
    required String identifier,
    required String password,
    String? selectedUsername,
  }) async {
    final cleanInput = identifier.trim();

    // 1. If user explicitly picked an account from the multi-account list:
    if (selectedUsername != null && selectedUsername.isNotEmpty) {
      final doc = await _db
          .collection('usernames')
          .doc(selectedUsername.toLowerCase())
          .get();
      if (doc.exists) {
        final authEmail = doc.data()?['authEmail'] ?? doc.data()?['email'];
        return await _auth.signInWithEmailAndPassword(
          email: authEmail,
          password: password,
        );
      }
    }

    // 2. If identifier does NOT contain '@', it's a username!
    if (!cleanInput.contains('@')) {
      final doc = await _db
          .collection('usernames')
          .doc(cleanInput.toLowerCase())
          .get();
      if (doc.exists) {
        final authEmail = doc.data()?['authEmail'] ?? doc.data()?['email'];
        return await _auth.signInWithEmailAndPassword(
          email: authEmail,
          password: password,
        );
      } else {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'No account found with username "@$cleanInput".',
        );
      }
    }

    // 3. Identifier contains '@', so it is an Email:
    final cleanEmail = cleanInput.toLowerCase();
    final accounts = await getAccountsForEmail(cleanEmail);

    if (accounts.length > 1) {
      // Multiple accounts found for this email!
      throw MultipleAccountsException(email: cleanEmail, accounts: accounts);
    } else if (accounts.length == 1) {
      final authEmail =
          accounts.first['authEmail'] as String? ?? cleanEmail;
      return await _auth.signInWithEmailAndPassword(
        email: authEmail,
        password: password,
      );
    } else {
      // 0 username docs found - fallback to direct email login (legacy account)
      return await _auth.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
    }
  }

  // Backwards-compatible Sign In with Email
  Future<UserCredential?> signInWithEmail(String email, String password) async {
    return signInWithUsernameOrEmail(
      identifier: email,
      password: password,
    );
  }

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Sign Out
  Future<void> signOut() async {
    debugPrint('AuthService: Signing out user ${_auth.currentUser?.uid}');
    await _auth.signOut();
    debugPrint('AuthService: User signed out successfully.');
  }

  /// Prompts for confirmation and properly clears/destroys the session.
  Future<bool> confirmAndSignOut(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.logout, color: Colors.red),
            SizedBox(width: 8),
            Text('Log Out'),
          ],
        ),
        content: const Text(
          'Are you sure you want to log out of your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await signOut();
      return true;
    }
    return false;
  }
}
