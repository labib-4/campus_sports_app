import 'package:cloud_firestore/cloud_firestore.dart';

class ReceiptModel {
  final String receiptId;
  final String eventId;
  final String eventTitle;
  final String eventCategory;
  final String eventVenue;
  final DateTime? eventDate;
  final String userId;
  final String userName;
  final String userEmail;
  final String studentId;
  final String department;
  final DateTime registeredAt;
  final String status;

  const ReceiptModel({
    required this.receiptId,
    required this.eventId,
    required this.eventTitle,
    required this.eventCategory,
    this.eventVenue = 'University Sports Complex',
    this.eventDate,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.studentId,
    required this.department,
    required this.registeredAt,
    this.status = 'Confirmed',
  });

  Map<String, dynamic> toMap() {
    return {
      'receiptId': receiptId,
      'eventId': eventId,
      'eventTitle': eventTitle,
      'eventCategory': eventCategory,
      'eventVenue': eventVenue,
      'eventDate': eventDate != null ? Timestamp.fromDate(eventDate!) : null,
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'studentId': studentId,
      'department': department,
      'registeredAt': Timestamp.fromDate(registeredAt),
      'status': status,
    };
  }

  factory ReceiptModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ReceiptModel.fromMap(data, id: doc.id);
  }

  factory ReceiptModel.fromMap(Map<String, dynamic> data, {String? id}) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return ReceiptModel(
      receiptId: (data['receiptId'] as String?)?.isNotEmpty == true
          ? data['receiptId'] as String
          : id ?? 'REC-UNKNOWN',
      eventId: data['eventId'] as String? ?? '',
      eventTitle: data['eventTitle'] as String? ?? 'Campus Sports Event',
      eventCategory: data['eventCategory'] as String? ?? 'General',
      eventVenue: data['eventVenue'] as String? ?? 'University Sports Ground',
      eventDate: data['eventDate'] != null ? parseDate(data['eventDate']) : null,
      userId: data['userId'] as String? ?? '',
      userName: data['userName'] as String? ?? 'Student Athlete',
      userEmail: data['userEmail'] as String? ?? '',
      studentId: data['studentId'] as String? ?? '',
      department: data['department'] as String? ?? 'General Department',
      registeredAt: parseDate(data['registeredAt']),
      status: data['status'] as String? ?? 'Confirmed',
    );
  }
}
