import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class ReceiptPdfHelper {
  static Future<void> generateAndDownload({
    required TransactionModel transaction,
    required InstitutionSettingModel? schoolSettings,
    required String studentName,
    required String payerName,
    required String invoiceTitle,
    required String invoiceRef,
  }) async {
    debugPrint("--- PDF DEBUG START ---");
    try {
      // DEBUG: Check potential Logo crash
      pw.ImageProvider? logoImage;
      final logoUrl = schoolSettings?.logo;
      debugPrint("   - Logo URL: $logoUrl");

      if (logoUrl != null && logoUrl.isNotEmpty) {
        try {
          debugPrint("2. Fetching Logo...");
          logoImage = await networkImage(logoUrl);
          debugPrint("   - Logo fetched successfully.");
        } catch (e) {
          debugPrint("   - Error fetching logo (non-fatal): $e");
        }
      }

      final doc = pw.Document();

      debugPrint("3. Loading Fonts...");
      final fontRegular = await PdfGoogleFonts.openSansRegular();
      final fontBold = await PdfGoogleFonts.openSansBold();
      final fontItalic = await PdfGoogleFonts.openSansItalic();

      debugPrint("4. Adding Page...");
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(0),
          build: (pw.Context context) {
            debugPrint("5. Building Layout (inside build)...");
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

      debugPrint("6. Triggering Print/Save...");
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => doc.save(),
        name: 'Receipt-${transaction.id}',
      );
      debugPrint("--- PDF SUCCESS ---");
    } catch (e, stack) {
      debugPrint("!!! PDF CRITICAL ERROR: $e");
      debugPrint(stack.toString());
    }
  }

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
    debugPrint("   > Inside _buildSecureLayout");

    // DEBUG: Check Amount
    debugPrint("   > Transaction Amount: ${transaction.amount}");
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: (transaction.currency ?? 'IDR') == 'IDR' ? 'Rp ' : '${transaction.currency} ',
      decimalDigits: 0,
    );

    // DEBUG: Check Date (Likely suspect for "Null check operator")
    debugPrint("   > Checking CreatedAt: ${transaction.createdAt}");
    DateTime transactionDate;
    try {
      // Safely handle timestamp
      transactionDate = (transaction.createdAt as dynamic)?.toDate() ?? DateTime.now();
    } catch (e) {
      debugPrint("   > ! Error converting date: $e");
      transactionDate = DateTime.now();
    }
    final dateStr = DateFormat('dd MMM yyyy, HH:mm').format(transactionDate);

    final primaryColor = PdfColors.indigo900;
    final accentColor = PdfColors.blueGrey100;
    final schoolName = schoolSettings?.name ?? "School Administration";

    // DEBUG: Check Metadata
    final metadata = transaction.gatewayMetadata ?? {};
    final String? digitalSignature = metadata['digital_signature'];
    final String? verifiedAt = metadata['verified_at'];
    final bool isDigitallySigned = digitalSignature != null && digitalSignature.isNotEmpty;

    debugPrint("   > Digital Sig: $digitalSignature");
    debugPrint("   > Is Signed: $isDigitallySigned");

    final int gmtOffset = schoolSettings?.gmtOffset ?? 7;

    return pw.Stack(
      children: [
        // if (logoImage != null)
        //   pw.Positioned.fill(
        //     child: pw.Center(
        //       child: pw.Opacity(
        //         opacity: 0.05,
        //         child: pw.Image(logoImage, width: 350),
        //       ),
        //     ),
        //   ),
        pw.Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: pw.Container(width: 8, color: primaryColor),
        ),

        pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(40, 40, 40, 40),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // --- Header ---
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // if (logoImage != null)
                  //   pw.Container(
                  //     width: 50,
                  //     height: 50,
                  //     margin: const pw.EdgeInsets.only(right: 15),
                  //     child: pw.Image(logoImage),
                  //   ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          schoolName.toUpperCase(),
                          style: pw.TextStyle(font: fontBold, fontSize: 13, color: primaryColor),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          schoolSettings?.address ?? AppHelper.translate("administration_office"),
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
                          AppHelper.translate("official_receipt"),
                          style: pw.TextStyle(font: fontBold, fontSize: 10, color: primaryColor),
                        ),
                        pw.SizedBox(height: 2),
                        // SAFE SUBSTRING
                        pw.Text(
                          AppHelper.translate("transaction_id_format", args: [(transaction.id.length > 8 ? transaction.id.substring(0, 8) : transaction.id).toUpperCase().toString()]),
                          style: pw.TextStyle(font: fontBold, fontSize: 13),
                        ),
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
                          AppHelper.translate("received_from"),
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
                          AppHelper.translate("payment_method"),
                          style: pw.TextStyle(font: fontBold, fontSize: 8, color: PdfColors.grey600),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(AppHelper.translate("cash_offline_settlement"), style: pw.TextStyle(font: fontBold, fontSize: 11)),
                        pw.Text(
                          AppHelper.translate("date_format_str", args: [dateStr.toString()]),
                          style: pw.TextStyle(font: fontRegular, fontSize: 9),
                        ),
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
                            child: pw.Text(AppHelper.translate("description_label"), style: pw.TextStyle(font: fontBold, fontSize: 9)),
                          ),
                          pw.Text(AppHelper.translate("amount_label"), style: pw.TextStyle(font: fontBold, fontSize: 9)),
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
                          pw.Text(currencyFormat.format(transaction.amount ?? 0), style: pw.TextStyle(font: fontRegular, fontSize: 10)),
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
                    pw.Text(AppHelper.translate("total_paid"), style: pw.TextStyle(font: fontBold, fontSize: 12)),
                    pw.SizedBox(width: 15),
                    pw.Text(
                      currencyFormat.format(transaction.amount ?? 0),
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
                  pw.Column(
                    children: [
                      pw.Container(
                        width: 60,
                        height: 60,
                        child: pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: transaction.id,
                          drawText: false,
                          color: PdfColors.black,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        AppHelper.translate("scan_id"),
                        style: pw.TextStyle(font: fontRegular, fontSize: 6, color: PdfColors.grey600),
                      ),
                    ],
                  ),

                  pw.SizedBox(width: 15),

                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (isDigitallySigned) ...[
                          pw.Text(AppHelper.translate("digital_validation"), style: pw.TextStyle(font: fontBold, fontSize: 8)),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            AppHelper.translate("receipt_digitally_signed"),
                            style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                          ),
                          if (verifiedAt != null)
                            pw.Text(
                              "Timestamp: ${_formatDate(verifiedAt, gmtOffset)}",
                              style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                            ),
                        ] else ...[
                          pw.Text(AppHelper.translate("notes_label"), style: pw.TextStyle(font: fontBold, fontSize: 8)),
                          pw.Text(
                            AppHelper.translate("thank_you_for_payment"),
                            style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                          ),
                        ],
                      ],
                    ),
                  ),

                  pw.SizedBox(width: 20),

                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      if (isDigitallySigned)
                        pw.Container(
                          width: 60,
                          height: 60,
                          child: pw.BarcodeWidget(
                            barcode: pw.Barcode.qrCode(),
                            data: digitalSignature!,
                            drawText: false,
                            color: primaryColor,
                          ),
                        )
                      else
                        pw.Container(width: 120, height: 1, color: PdfColors.grey400),

                      pw.SizedBox(height: 4),
                      pw.Text(AppHelper.translate("authorized_signature"), style: pw.TextStyle(font: fontBold, fontSize: 8)),
                      pw.Text(
                        isDigitallySigned ? "(Digitally Signed)" : AppHelper.translate("finance_department"),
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
                AppHelper.translate("terms_conditions_receipt"),
                style: pw.TextStyle(font: fontRegular, fontSize: 6, color: PdfColors.grey500),
                textAlign: pw.TextAlign.justify,
              ),
            ],
          ),
        ),

        if (transaction.status == TransactionStatus.succeeded)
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
                  AppHelper.translate("paid_caps"),
                  style: pw.TextStyle(
                    fontSize: 44,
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

  static String _formatDate(String isoDate, int gmtOffset) {
    try {
      // Parse ISO string ke UTC murni
      final DateTime parsed = DateTime.parse(isoDate).toUtc();

      // Tambahkan offset sekolah
      final DateTime schoolTime = parsed.add(Duration(hours: gmtOffset));

      // Format ke string
      return DateFormat('dd MMM yyyy HH:mm:ss').format(schoolTime);
    } catch (_) {
      return isoDate;
    }
  }
}
