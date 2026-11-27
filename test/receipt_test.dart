import 'package:flutter_test/flutter_test.dart';
import 'package:campus_sports_app/models/receipt_model.dart';
import 'package:campus_sports_app/services/pdf_receipt_service.dart';

void main() {
  group('ReceiptModel and PDF Generation Tests', () {
    test('ReceiptModel serialization and deserialization', () {
      final now = DateTime.now();
      final receipt = ReceiptModel(
        receiptId: 'REC-TEST-123',
        eventId: 'event-456',
        eventTitle: 'Inter-Department Football Championship',
        eventCategory: 'Football',
        eventVenue: 'Central University Stadium',
        eventDate: now.add(const Duration(days: 3)),
        userId: 'user-789',
        userName: 'Alex Smith',
        userEmail: 'alex@campus.edu',
        studentId: '21701042',
        department: 'Computer Science & Engineering',
        registeredAt: now,
        status: 'Confirmed',
      );

      final map = receipt.toMap();
      expect(map['receiptId'], 'REC-TEST-123');
      expect(map['eventId'], 'event-456');
      expect(map['eventTitle'], 'Inter-Department Football Championship');
      expect(map['eventCategory'], 'Football');
      expect(map['userName'], 'Alex Smith');
      expect(map['studentId'], '21701042');

      final reconstructed = ReceiptModel.fromMap(map, id: 'REC-TEST-123');
      expect(reconstructed.receiptId, 'REC-TEST-123');
      expect(reconstructed.eventTitle, receipt.eventTitle);
      expect(reconstructed.studentId, '21701042');
      expect(reconstructed.status, 'Confirmed');
    });

    test('PdfReceiptService generates valid PDF document bytes', () async {
      final now = DateTime.now();
      final receipt = ReceiptModel(
        receiptId: 'REC-PDF-TEST-001',
        eventId: 'event-999',
        eventTitle: 'Campus Cricket League 2026',
        eventCategory: 'Cricket',
        eventVenue: 'Main Cricket Oval',
        eventDate: now.add(const Duration(days: 5)),
        userId: 'user-001',
        userName: 'Jordan Lee',
        userEmail: 'jordan@campus.edu',
        studentId: '21701099',
        department: 'Electrical & Electronic Engineering',
        registeredAt: now,
        status: 'Confirmed',
      );

      final bytes = await PdfReceiptService().generateReceiptPdfBytes(receipt);
      expect(bytes.isNotEmpty, true);
      // PDF documents start with %PDF-
      final header = String.fromCharCodes(bytes.take(5));
      expect(header.startsWith('%PDF-'), true);
    });
  });
}
