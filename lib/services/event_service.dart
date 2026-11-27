import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/event_model.dart';
import '../models/receipt_model.dart';

class RegistrationOutcome {
  final bool isSuccess;
  final bool isAlreadyRegistered;
  final ReceiptModel receipt;
  final String message;

  const RegistrationOutcome({
    required this.isSuccess,
    required this.isAlreadyRegistered,
    required this.receipt,
    required this.message,
  });
}

class EventService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> createEvent(EventModel event) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null || event.userId != currentUserId) {
      throw StateError('You must be signed in to create an event.');
    }
    await _db.collection('events').add(event.toMap());
  }

  Future<void> updateEvent({
    required String eventId,
    required String title,
    required String category,
    required String description,
  }) async {
    await _requireEventOwner(eventId);
    await _db.collection('events').doc(eventId).update({
      'title': title,
      'category': category,
      'description': description,
    });
  }

  Future<void> deleteEvent(String eventId) async {
    await _requireEventOwner(eventId);
    await _db.collection('events').doc(eventId).delete();
  }

  Future<void> _requireEventOwner(String eventId) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      throw StateError('You must be signed in to manage an event.');
    }

    final eventSnapshot = await _db.collection('events').doc(eventId).get();
    if (!eventSnapshot.exists) {
      throw StateError('This event no longer exists.');
    }
    if (eventSnapshot.data()?['userId'] != currentUserId) {
      throw StateError('Only the event author can edit or delete this event.');
    }
  }

  static const String _defaultImgBbApiKey =
      '84585e7efb01296a1b5cfd8f4e348a88';

  Future<String?> uploadEventImage(File imageFile) async {
    try {
      const apiKey = String.fromEnvironment(
        'IMGBB_API_KEY',
        defaultValue: _defaultImgBbApiKey,
      );

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.imgbb.com/1/upload?key=$apiKey'),
      );

      // Only attach the image file, no additional fields
      request.files.add(
        await http.MultipartFile.fromPath('image', imageFile.path),
      );

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        var jsonResponse = jsonDecode(response.body);
        return jsonResponse['data']['url'];
      } else {
        throw Exception(
          'Upload Failed (${response.statusCode}):${response.body}',
        );
      }
    } catch (e) {
      debugPrint("Image Upload Error: $e");
      rethrow;
    }
  }

  // ২. লাইভ ইভেন্ট ফিড
  Stream<List<EventModel>> getEvents() {
    return _db.collection('events').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => EventModel.fromFirestore(doc)).toList();
    });
  }

  Future<List<EventModel>> getPaginatedEvents({
    DocumentSnapshot? startAfterDocument,
    int limit = 3,
  }) async {
    Query<Map<String, dynamic>> query = _db
        .collection('events')
        .orderBy('createdAt', descending: true)
        .limit(limit);
    if (startAfterDocument != null) {
      query = query.startAfterDocument(startAfterDocument);
    }

    final snapshot = await query.get();
    return snapshot.docs.map(EventModel.fromFirestore).toList();
  }

  // ৩. প্লেয়ার রেজিস্ট্রেশন ও রসিদ তৈরি (Check duplicate, save to users/{uid}/receipts)
  Future<RegistrationOutcome> registerForEvent({
    required String eventId,
    required String userId,
    required String studentId,
    required String department,
    String? userName,
    String? userEmail,
    String? eventTitle,
    String? eventCategory,
    String? eventVenue,
    DateTime? eventDate,
  }) async {
    // 1. Check if user is already registered for this event
    final existingRegistration = await _db
        .collection('events')
        .doc(eventId)
        .collection('registrations')
        .doc(userId)
        .get();

    if (existingRegistration.exists) {
      // Check for saved receipt in user profile
      final existingReceipt = await getReceiptForEvent(eventId, userId);
      if (existingReceipt != null) {
        return RegistrationOutcome(
          isSuccess: false,
          isAlreadyRegistered: true,
          receipt: existingReceipt,
          message: 'You are already registered for this event.',
        );
      }
    }

    // 2. Fetch event metadata if not passed directly
    String resolvedTitle = eventTitle ?? 'Campus Sports Event';
    String resolvedCategory = eventCategory ?? 'General';
    String resolvedVenue = eventVenue ?? 'University Sports Ground';
    DateTime? resolvedEventDate = eventDate;

    if (eventTitle == null || eventCategory == null) {
      try {
        final eventDoc = await _db.collection('events').doc(eventId).get();
        if (eventDoc.exists) {
          final eventData = eventDoc.data() ?? {};
          resolvedTitle = eventData['title'] as String? ?? resolvedTitle;
          resolvedCategory = eventData['category'] as String? ?? resolvedCategory;
          final dateVal = eventData['eventDate'];
          if (dateVal is Timestamp) {
            resolvedEventDate = dateVal.toDate();
          }
        }
      } catch (_) {}
    }

    // 3. Generate unique Receipt ID
    final now = DateTime.now();
    final userSuffix = userId.length >= 4 ? userId.substring(0, 4).toUpperCase() : userId.toUpperCase();
    final receiptId = 'REC-${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase()}-$userSuffix';

    final resolvedEmail = userEmail?.isNotEmpty == true
        ? userEmail!
        : FirebaseAuth.instance.currentUser?.email ?? 'student@campus.edu';
    final resolvedName = userName?.isNotEmpty == true
        ? userName!
        : FirebaseAuth.instance.currentUser?.displayName ?? 'Student Athlete';

    final receipt = ReceiptModel(
      receiptId: receiptId,
      eventId: eventId,
      eventTitle: resolvedTitle,
      eventCategory: resolvedCategory,
      eventVenue: resolvedVenue,
      eventDate: resolvedEventDate,
      userId: userId,
      userName: resolvedName,
      userEmail: resolvedEmail,
      studentId: studentId,
      department: department,
      registeredAt: now,
      status: 'Confirmed',
    );

    // 4. Batch commit: event registration record + user receipt document
    final batch = _db.batch();

    final eventRegRef = _db
        .collection('events')
        .doc(eventId)
        .collection('registrations')
        .doc(userId);
    batch.set(eventRegRef, {
      'studentId': studentId,
      'department': department,
      'receiptId': receiptId,
      'registeredAt': FieldValue.serverTimestamp(),
    });

    final userReceiptRef = _db
        .collection('users')
        .doc(userId)
        .collection('receipts')
        .doc(receiptId);
    batch.set(userReceiptRef, receipt.toMap());

    await batch.commit();

    return RegistrationOutcome(
      isSuccess: true,
      isAlreadyRegistered: false,
      receipt: receipt,
      message: 'Successfully registered for $resolvedTitle!',
    );
  }

  // ৪. ইউজারের সমস্ত রসিদ স্ট্রিম
  Stream<List<ReceiptModel>> getUserReceipts(String userId) {
    return _db
        .collection('users')
        .doc(userId)
        .collection('receipts')
        .orderBy('registeredAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map(ReceiptModel.fromFirestore).toList());
  }

  // ৫. নির্দিষ্ট ইভেন্টের রসিদ অনুসন্ধান
  Future<ReceiptModel?> getReceiptForEvent(String eventId, String userId) async {
    try {
      final query = await _db
          .collection('users')
          .doc(userId)
          .collection('receipts')
          .where('eventId', isEqualTo: eventId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        return ReceiptModel.fromFirestore(query.docs.first);
      }
    } catch (e) {
      debugPrint('[EventService] getReceiptForEvent error: $e');
    }
    return null;
  }

  // ৪. ইভেন্টে লাইক / আনলাইক (Toggle Like)
  Future<void> toggleLike(String eventId, String userId) async {
    await _toggleReaction(eventId, userId, 'likes', 'dislikes');
  }

  Future<void> toggleDislike(String eventId, String userId) async {
    await _toggleReaction(eventId, userId, 'dislikes', 'likes');
  }

  Future<void> _toggleReaction(
    String eventId,
    String userId,
    String reactionField,
    String oppositeField,
  ) async {
    final eventRef = _db.collection('events').doc(eventId);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(eventRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? <String, dynamic>{};
      List<String> userIds(String field) {
        final values = data[field];
        if (values is! Iterable) return <String>[];
        return values.whereType<String>().toList();
      }

      final reactions = userIds(reactionField);
      final oppositeReactions = userIds(oppositeField)..remove(userId);
      if (reactions.contains(userId)) {
        reactions.remove(userId);
      } else {
        reactions.add(userId);
      }

      transaction.update(eventRef, {
        reactionField: reactions,
        oppositeField: oppositeReactions,
      });
    });
  }

  Future<void> rateEvent(String eventId, String userId, double rating) async {
    if (!rating.isFinite || rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating', 'Must be between 1 and 5.');
    }

    await _db.collection('events').doc(eventId).update({
      FieldPath(['ratings', userId]): rating,
    });
  }

  Future<void> removeRating(String eventId, String userId) async {
    await _db.collection('events').doc(eventId).update({
      FieldPath(['ratings', userId]): FieldValue.delete(),
    });
  }

  // ৫. ইভেন্টে কমেন্ট করা
  Future<void> addComment({
    required String eventId,
    required String studentId,
    required String text,
  }) async {
    await _db.collection('events').doc(eventId).collection('comments').add({
      'studentId': studentId,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteComment(String eventId, String commentId) async {
    await _db
        .collection('events')
        .doc(eventId)
        .collection('comments')
        .doc(commentId)
        .delete();
  }
}
