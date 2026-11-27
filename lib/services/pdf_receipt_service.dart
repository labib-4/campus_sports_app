import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/receipt_model.dart';

class PdfReceiptService {
  static final PdfReceiptService _instance = PdfReceiptService._internal();
  factory PdfReceiptService() => _instance;
  PdfReceiptService._internal();

  /// Generates the raw PDF bytes for an event registration receipt.
  Future<Uint8List> generateReceiptPdfBytes(ReceiptModel receipt) async {
    final pdf = pw.Document(
      title: 'Receipt_${receipt.receiptId}',
      author: 'Campus Sports Portal',
    );

    final primaryColor = PdfColor.fromHex('#4F46E5'); // Brand Indigo 600
    final secondaryColor = PdfColor.fromHex('#0D9488'); // Brand Teal 600
    final surfaceColor = PdfColor.fromHex('#F8FAFC'); // Slate 50
    final borderColor = PdfColor.fromHex('#E2E8F0'); // Slate 200
    final textColor = PdfColor.fromHex('#0F172A'); // Slate 900
    final textMutedColor = PdfColor.fromHex('#64748B'); // Slate 500

    final fontRegular = pw.Font.helvetica();
    final fontBold = pw.Font.helveticaBold();
    final fontOblique = pw.Font.helveticaOblique();

    String formatDate(DateTime dt) {
      final months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final minute = dt.minute.toString().padLeft(2, '0');
      final period = dt.hour >= 12 ? 'PM' : 'AM';
      return '${months[dt.month - 1]} ${dt.day}, ${dt.year} | $hour:$minute $period';
    }

    final formattedEventDate = receipt.eventDate != null
        ? formatDate(receipt.eventDate!)
        : 'To be announced by tournament committee';
    final formattedRegDate = formatDate(receipt.registeredAt);

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        theme: pw.ThemeData.withFont(
          base: fontRegular,
          bold: fontBold,
          italic: fontOblique,
        ),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Top Brand Header Banner
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: pw.BoxDecoration(
                  color: primaryColor,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'CAMPUS SPORTS PORTAL',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Official Athlete Event Registration Pass',
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.white,
                        borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
                      ),
                      child: pw.Text(
                        'STATUS: CONFIRMED',
                        style: pw.TextStyle(
                          color: secondaryColor,
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 18),

              // Receipt Meta Row
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: surfaceColor,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  border: pw.Border.all(color: borderColor),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'RECEIPT REFERENCE',
                          style: pw.TextStyle(
                            color: textMutedColor,
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          receipt.receiptId,
                          style: pw.TextStyle(
                            color: primaryColor,
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'ISSUED ON',
                          style: pw.TextStyle(
                            color: textMutedColor,
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          formattedRegDate,
                          style: pw.TextStyle(
                            color: textColor,
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 18),

              // Two Column Section: Event Information & Athlete Details
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Left: Event Details
                  pw.Expanded(
                    flex: 6,
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(14),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: borderColor),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'EVENT DETAILS',
                            style: pw.TextStyle(
                              color: primaryColor,
                              fontSize: 11,
                              fontWeight: pw.FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          pw.Divider(color: borderColor, height: 12),
                          _buildPdfRow('Event Name', receipt.eventTitle, isBold: true),
                          pw.SizedBox(height: 6),
                          _buildPdfRow('Category', receipt.eventCategory),
                          pw.SizedBox(height: 6),
                          _buildPdfRow('Venue / Location', receipt.eventVenue),
                          pw.SizedBox(height: 6),
                          _buildPdfRow('Event Schedule', formattedEventDate),
                          pw.SizedBox(height: 6),
                          _buildPdfRow('Event ID', receipt.eventId),
                        ],
                      ),
                    ),
                  ),

                  pw.SizedBox(width: 14),

                  // Right: Athlete Details
                  pw.Expanded(
                    flex: 5,
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(14),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: borderColor),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'ATHLETE INFORMATION',
                            style: pw.TextStyle(
                              color: secondaryColor,
                              fontSize: 11,
                              fontWeight: pw.FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          pw.Divider(color: borderColor, height: 12),
                          _buildPdfRow('Student Name', receipt.userName, isBold: true),
                          pw.SizedBox(height: 6),
                          _buildPdfRow('Student ID', receipt.studentId, isBold: true),
                          pw.SizedBox(height: 6),
                          _buildPdfRow('Department', receipt.department),
                          pw.SizedBox(height: 6),
                          _buildPdfRow('Registered Email', receipt.userEmail),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 18),

              // Verification QR Code & Security Pass Box
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: surfaceColor,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  border: pw.Border.all(color: borderColor),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: 'CAMPUS-SPORT-REC|${receipt.receiptId}|${receipt.eventId}|${receipt.studentId}',
                      width: 72,
                      height: 72,
                    ),
                    pw.SizedBox(width: 14),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Digital Check-In QR Pass',
                            style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'Scan this QR code at the campus sports facility registration desk for instant athlete credential verification and roster check-in.',
                            style: pw.TextStyle(
                              fontSize: 9.5,
                              color: textMutedColor,
                              lineSpacing: 1.4,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'Security Hash: ${receipt.receiptId.hashCode.abs().toRadixString(16).toUpperCase()}',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              color: primaryColor,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              pw.Spacer(),

              // Terms & Conditions / Footer
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 8),
                decoration: pw.BoxDecoration(
                  border: pw.Border(top: pw.BorderSide(color: borderColor)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'IMPORTANT INSTRUCTIONS FOR PARTICIPANTS:',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '1. Bring a valid university student ID card along with this electronic or printed receipt.\n'
                      '2. Report to the venue official at least 15 minutes before the scheduled start.\n'
                      '3. Proper athletic attire and required safety gear are mandatory for tournament participation.',
                      style: pw.TextStyle(
                        fontSize: 8,
                        color: textMutedColor,
                        lineSpacing: 1.3,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'Campus Sports Directorate | Student Affairs Division',
                          style: pw.TextStyle(fontSize: 8, color: textMutedColor),
                        ),
                        pw.Text(
                          'Page 1 of 1 | System Generated',
                          style: pw.TextStyle(fontSize: 8, color: textMutedColor),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildPdfRow(String label, String value, {bool isBold = false}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label.toUpperCase(),
          style: pw.TextStyle(
            fontSize: 7.5,
            color: PdfColor.fromHex('#64748B'),
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 1.5),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 9.5,
            color: PdfColor.fromHex('#0F172A'),
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  /// Saves the receipt PDF to local device storage and returns the created File.
  Future<File> saveReceiptPdf(ReceiptModel receipt) async {
    final bytes = await generateReceiptPdfBytes(receipt);

    Directory baseDir;
    try {
      if (Platform.isAndroid) {
        baseDir = (await getExternalStorageDirectory()) ??
            await getApplicationDocumentsDirectory();
      } else {
        baseDir = await getApplicationDocumentsDirectory();
      }
    } catch (_) {
      baseDir = await getApplicationDocumentsDirectory();
    }

    final receiptsDir = Directory('${baseDir.path}/receipts');
    if (!await receiptsDir.exists()) {
      await receiptsDir.create(recursive: true);
    }

    final sanitizedId = receipt.receiptId.replaceAll(RegExp(r'[^\w-]'), '_');
    final filePath = '${receiptsDir.path}/Receipt_$sanitizedId.pdf';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Downloads (saves) the receipt PDF and attempts to open it via open_filex.
  /// Falls back to Printing.sharePdf if third party reader is not installed.
  Future<void> downloadAndOpenReceipt({
    required BuildContext context,
    required ReceiptModel receipt,
  }) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Generating PDF for ${receipt.eventTitle}...'),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );

      final file = await saveReceiptPdf(receipt);

      final result = await OpenFilex.open(file.path);

      if (result.type != ResultType.done) {
        // Fallback: Use Printing.sharePdf so user can preview/save/print directly
        final bytes = await file.readAsBytes();
        await Printing.sharePdf(
          bytes: bytes,
          filename: 'Receipt_${receipt.receiptId}.pdf',
        );
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Receipt saved: ${file.path.split('/').last}'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[PdfReceiptService] Open error, attempting fallback: $e');
      try {
        final bytes = await generateReceiptPdfBytes(receipt);
        await Printing.sharePdf(
          bytes: bytes,
          filename: 'Receipt_${receipt.receiptId}.pdf',
        );
      } catch (fallbackError) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not open PDF: $fallbackError'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}
