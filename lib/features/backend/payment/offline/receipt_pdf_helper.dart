import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';

class ReceiptPdfHelper {
  /// Main method to generate and trigger the download/print of the PDF
  static Future<void> generateAndDownload({
    required TransactionModel transaction,
    required InstitutionSettingModel? schoolSettings,
    required String studentName,
    required String payerName,
    required String invoiceTitle,
    required String invoiceRef,
  }) async {
    final doc = pw.Document();

    // 1. Load Resources (Fonts & Logo)
    final fontRegular = await PdfGoogleFonts.openSansRegular();
    final fontBold = await PdfGoogleFonts.openSansBold();
    final fontItalic = await PdfGoogleFonts.openSansItalic();

    pw.ImageProvider? logoImage;
    if (schoolSettings?.logo != null && schoolSettings!.logo!.isNotEmpty) {
      try {
        logoImage = await networkImage(schoolSettings.logo!);
      } catch (e) {
        debugPrint("Error loading logo for PDF: $e");
      }
    }

    // 2. Add Page
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(0), // Full bleed for design elements
        build: (pw.Context context) {
          return _buildSecureLayout(
            context: context,
            transaction: transaction,
            schoolSettings: schoolSettings,
            studentName: studentName,
            payerName: payerName,
            invoiceTitle: invoiceTitle,
            invoiceRef: invoiceRef,
            fontRegular: fontRegular,
            fontBold: fontBold,
            fontItalic: fontItalic,
            logoImage: logoImage,
          );
        },
      ),
    );

    // 3. Trigger Print/Save
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Receipt-${transaction.id}',
    );
  }

  /// Internal method to build the UI layout
  static pw.Widget _buildSecureLayout({
    required pw.Context context,
    required TransactionModel transaction,
    required InstitutionSettingModel? schoolSettings,
    required String studentName,
    required String payerName,
    required String invoiceTitle,
    required String invoiceRef,
    required pw.Font fontRegular,
    required pw.Font fontBold,
    required pw.Font fontItalic,
    required pw.ImageProvider? logoImage,
  }) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: transaction.currency == 'IDR' ? 'Rp ' : '${transaction.currency} ',
      decimalDigits: 0,
    );

    final dateStr = DateFormat('dd MMM yyyy, HH:mm').format(transaction.createdAt.toDate());
    final primaryColor = PdfColors.indigo900;
    final accentColor = PdfColors.blueGrey100;
    final schoolName = schoolSettings?.name ?? "School Administration";

    // Extract Metadata for Verification
    final metadata = transaction.gatewayMetadata ?? {};
    final String? digitalSignature = metadata['digital_signature'];
    final String? verifiedAt = metadata['verified_at'];

    final bool isDigitallySigned = digitalSignature != null && digitalSignature.isNotEmpty;

    return pw.Stack(
      children: [
        // 1. Watermark
        if (logoImage != null)
          pw.Positioned.fill(
            child: pw.Center(
              child: pw.Opacity(
                opacity: 0.05,
                child: pw.Image(logoImage, width: 350),
              ),
            ),
          ),

        // 2. Colored Side Strip
        pw.Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: pw.Container(width: 8, color: primaryColor),
        ),

        // 3. Main Content
        pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(40, 40, 40, 40),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // --- Header ---
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logoImage != null)
                    pw.Container(
                      width: 50,
                      height: 50,
                      margin: const pw.EdgeInsets.only(right: 15),
                      child: pw.Image(logoImage),
                    ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          schoolName.toUpperCase(),
                          style: pw.TextStyle(font: fontBold, fontSize: 14, color: primaryColor),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          schoolSettings?.address ?? "Administration Office",
                          style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey700),
                        ),
                        pw.Text(
                          "${schoolSettings?.phone ?? ''} | ${schoolSettings?.email ?? ''}",
                          style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey700),
                        ),
                      ],
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: primaryColor, width: 1),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          "OFFICIAL RECEIPT",
                          style: pw.TextStyle(font: fontBold, fontSize: 10, color: primaryColor),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text("#${transaction.id.substring(0, 8).toUpperCase()}", style: pw.TextStyle(font: fontBold, fontSize: 14)),
                      ],
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 30),
              pw.Divider(thickness: 1, color: accentColor),
              pw.SizedBox(height: 20),

              // --- Info Grid ---
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          "RECEIVED FROM",
                          style: pw.TextStyle(font: fontBold, fontSize: 8, color: PdfColors.grey600),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(payerName, style: pw.TextStyle(font: fontBold, fontSize: 11)),
                        pw.Text(
                          "(On behalf of Student: $studentName)",
                          style: pw.TextStyle(font: fontItalic, fontSize: 9, color: PdfColors.grey700),
                        ),
                      ],
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          "PAYMENT METHOD",
                          style: pw.TextStyle(font: fontBold, fontSize: 8, color: PdfColors.grey600),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text("CASH / OFFLINE SETTLEMENT", style: pw.TextStyle(font: fontBold, fontSize: 11)),
                        pw.Text("Date: $dateStr", style: pw.TextStyle(font: fontRegular, fontSize: 9)),
                      ],
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 30),

              // --- Table ---
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: accentColor),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  children: [
                    pw.Container(
                      color: PdfColors.grey100,
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Text("DESCRIPTION", style: pw.TextStyle(font: fontBold, fontSize: 9)),
                          ),
                          pw.Text("AMOUNT", style: pw.TextStyle(font: fontBold, fontSize: 9)),
                        ],
                      ),
                    ),
                    pw.Divider(thickness: 1, color: accentColor, height: 1),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(invoiceTitle, style: pw.TextStyle(font: fontBold, fontSize: 10)),
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  "Ref: $invoiceRef",
                                  style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey600),
                                ),
                              ],
                            ),
                          ),
                          pw.Text(currencyFormat.format(transaction.amount), style: pw.TextStyle(font: fontRegular, fontSize: 10)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // --- Total ---
              pw.Container(
                alignment: pw.Alignment.centerRight,
                padding: const pw.EdgeInsets.only(top: 15),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Text("TOTAL PAID:", style: pw.TextStyle(font: fontBold, fontSize: 12)),
                    pw.SizedBox(width: 15),
                    pw.Text(
                      currencyFormat.format(transaction.amount),
                      style: pw.TextStyle(font: fontBold, fontSize: 16, color: primaryColor),
                    ),
                  ],
                ),
              ),

              pw.Spacer(),

              // --- Footer Section ---
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  // LEFT SIDE: QR Code for Transaction ID (Admin Verification)
                  pw.Column(
                    children: [
                      pw.Container(
                        width: 60,
                        height: 60,
                        child: pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: transaction.id, // Just the ID for admin lookup
                          drawText: false,
                          color: PdfColors.black,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Scan ID",
                        style: pw.TextStyle(font: fontRegular, fontSize: 6, color: PdfColors.grey600),
                      ),
                    ],
                  ),

                  pw.SizedBox(width: 15),

                  // MIDDLE: Text Details
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (isDigitallySigned) ...[
                          pw.Text("DIGITAL VALIDATION", style: pw.TextStyle(font: fontBold, fontSize: 8)),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            "This receipt is digitally signed and valid without a wet signature.",
                            style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                          ),
                          if (verifiedAt != null)
                            pw.Text(
                              "Timestamp: ${_formatDate(verifiedAt)}",
                              style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                            ),
                        ] else ...[
                          pw.Text("NOTES", style: pw.TextStyle(font: fontBold, fontSize: 8)),
                          pw.Text(
                            "Thank you for your payment.",
                            style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                          ),
                        ],
                      ],
                    ),
                  ),

                  pw.SizedBox(width: 20),

                  // RIGHT SIDE: Authorized Signature (Dynamic)
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      // IF SIGNED: Show Digital Signature QR
                      // IF NOT SIGNED: Show Line
                      if (isDigitallySigned)
                        pw.Container(
                          width: 60,
                          height: 60,
                          child: pw.BarcodeWidget(
                            barcode: pw.Barcode.qrCode(),
                            data: digitalSignature!, // The signature hash
                            drawText: false,
                            color: primaryColor,
                          ),
                        )
                      else
                        pw.Container(width: 120, height: 1, color: PdfColors.grey400),

                      pw.SizedBox(height: 4),
                      pw.Text("Authorized Signature", style: pw.TextStyle(font: fontBold, fontSize: 8)),
                      pw.Text(
                        isDigitallySigned ? "(Digitally Signed)" : "Finance Department",
                        style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                      ),
                    ],
                  ),
                ],
              ),

              pw.SizedBox(height: 20),
              pw.Divider(thickness: 1, color: accentColor),
              pw.SizedBox(height: 5),
              pw.Text(
                "TERMS & CONDITIONS: This receipt acts as proof of payment. For any discrepancies, please contact the school administration.",
                style: pw.TextStyle(font: fontRegular, fontSize: 6, color: PdfColors.grey500),
                textAlign: pw.TextAlign.justify,
              ),
            ],
          ),
        ),

        // 4. PAID STAMP (Top Right)
        pw.Positioned(
          right: 30,
          top: 110,
          child: pw.Transform.rotate(
            angle: -0.3,
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.red, width: 3),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Text(
                "PAID",
                style: pw.TextStyle(
                  fontSize: 24,
                  font: fontBold,
                  color: PdfColors.red,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _formatDate(String isoDate) {
    try {
      final date = DateTime.parse(isoDate).toLocal();
      return DateFormat('dd MMM yyyy HH:mm:ss').format(date);
    } catch (_) {
      return isoDate;
    }
  }
}
