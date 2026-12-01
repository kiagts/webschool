import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart'; // Added for Get.find
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart'; // Added for School Settings
import 'package:skulhub/features/backend/payment/offline/receipt_pdf_helper.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart'; // Ensure this is imported
import 'package:skulhub/utils/ui/app_snackbar.dart'; // For error showing
import 'package:loading_animation_widget/loading_animation_widget.dart';

class TransactionDetailModal extends StatefulWidget {
  final TransactionModel transaction;
  final UserModel? user;
  final InstitutionInvoiceModel? invoice;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final Future<TransactionModel?> Function()? onVerify;

  const TransactionDetailModal({
    super.key,
    required this.transaction,
    this.user,
    this.invoice,
    this.onApprove,
    this.onReject,
    this.onVerify,
  });

  @override
  State<TransactionDetailModal> createState() => _TransactionDetailModalState();
}

class _TransactionDetailModalState extends State<TransactionDetailModal> {
  late TransactionModel _transaction;
  String? _verifierName;
  bool _isGeneratingPdf = false; // State for PDF loading

  @override
  void initState() {
    super.initState();
    _transaction = widget.transaction;
    _fetchVerifierName();
  }

  // 2. Tambahkan akses ke Setting Controller
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  // 3. Helper untuk memformat waktu secara konsisten ke waktu sekolah
  String _formatToSchoolTime(Timestamp? timestamp) {
    if (timestamp == null) return '-';

    // Ambil offset dari setting institusi (default 7 jika null)
    final int schoolGmtOffset = _settingController.schoolSetting.value?.gmtOffset ?? 7;

    // Konversi Timestamp ke UTC, lalu tambahkan offset sekolah
    final DateTime schoolTime = timestamp.toDate().toUtc().add(Duration(hours: schoolGmtOffset));

    // Format tanpa mengikuti timezone device (unaware format)
    return DateFormat('dd MMM yyyy, HH:mm:ss').format(schoolTime);
  }

  // Helper untuk ISO String (misal dari metadata)
  String _formatIsoDate(String? isoDate) {
    if (isoDate == null) return '-';
    try {
      final DateTime parsed = DateTime.parse(isoDate).toUtc();
      final int schoolGmtOffset = _settingController.schoolSetting.value?.gmtOffset ?? 7;
      final DateTime schoolTime = parsed.add(Duration(hours: schoolGmtOffset));
      return DateFormat('dd MMM yyyy, HH:mm:ss').format(schoolTime);
    } catch (e) {
      return isoDate;
    }
  }

  // --- 1. Fetch Verifier Name Logic ---
  Future<void> _fetchVerifierName() async {
    final metadata = _transaction.gatewayMetadata;
    final verifiedById = metadata['verified_by'];

    if (verifiedById != null && verifiedById is String && verifiedById.isNotEmpty) {
      try {
        final user = await UserService.getUserById(verifiedById);
        if (mounted && user != null) {
          setState(() {
            _verifierName = user.name;
          });
        }
      } catch (e) {
        debugPrint("Error fetching verifier name: $e");
      }
    }
  }

  // --- 2. PDF Generation Logic ---
  Future<void> _downloadReceipt() async {
    setState(() => _isGeneratingPdf = true);
    try {
      // Access School Settings via GetX
      final settingController = Get.find<InstitutionSettingController>();

      // Determine names (Fallback to 'Unknown' if widget.user is null)
      final studentName = widget.user?.name ?? "Student";

      // Check if metadata contains a specific sender name, otherwise use student name
      final metadata = _transaction.gatewayMetadata;
      final senderName = metadata['sender_name'] ?? metadata['senderName'] ?? studentName;

      await ReceiptPdfHelper.generateAndDownload(
        transaction: _transaction,
        schoolSettings: settingController.schoolSetting.value,
        studentName: studentName,
        payerName: senderName,
        invoiceTitle: widget.invoice?.title ?? "Payment Transaction",
        invoiceRef: _transaction.referenceId ?? _transaction.id,
      );
    } catch (e) {
      debugPrint("PDF Error: $e");
      if (mounted) AppSnackbar.error(context, "Failed to generate receipt.");
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBankTransfer = ['bank_transfer', 'manual', 'manual_bank_transfer'].contains(_transaction.gateway);
    final isOffline = _transaction.gateway == 'offline';
    final isVerifiable = ['midtrans', 'paypal', 'stripe', 'xendit', 'paystack', 'offline'].contains(_transaction.gateway);

    final metadata = _transaction.gatewayMetadata;
    final proofUrl = metadata['proof_of_payment_url'] ?? metadata['proof_url'] ?? metadata['proofUrl'];
    final senderName = metadata['sender_name'] ?? metadata['senderName'] ?? '-';
    final notes = metadata['user_notes'] ?? metadata['notes'] ?? _transaction.description ?? '-';

    // --- Extract Verification Data ---
    final String? digitalSignature = metadata['digital_signature'];
    final String? verifiedBy = metadata['verified_by'];
    final String? verifiedAt = metadata['verified_at'];
    final String? verificationMethod = metadata['verification_method'];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.all(10),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
          maxWidth: 700,
        ),
        child: Column(
          children: [
            // --- Header ---
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  const Icon(EvaIcons.fileTextOutline),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("transaction_details_title"),
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          "Ref: ${_transaction.referenceId ?? _transaction.id}",
                          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(EvaIcons.close),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Theme.of(context).dividerColor),

            // --- Scrollable Content ---
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Status Banner
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _getStatusColor(_transaction.status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _getStatusColor(_transaction.status).withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          Icon(_getStatusIcon(_transaction.status), color: _getStatusColor(_transaction.status)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Status: ${_transaction.status.name.toUpperCase()}",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: _getStatusColor(_transaction.status),
                                  ),
                                ),
                                if (_transaction.completedAt != null)
                                  Text(
                                    "Processed on ${_formatToSchoolTime(_transaction.completedAt)}", // Gunakan helper baru
                                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- Info Layout ---
                    LayoutBuilder(
                      builder: (context, constraints) {
                        bool isMobile = constraints.maxWidth < 500;

                        Widget leftColumn = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SectionLabel("PAYER INFO"),
                            _InfoRow(label: "Name", value: widget.user?.name ?? "Unknown"),
                            _InfoRow(label: "Email", value: widget.user?.email ?? "-"),
                            const SizedBox(height: 16),
                            _SectionLabel("PAYMENT INFO"),
                            _InfoRow(label: "Amount", value: AppHelper.formatCurrency(_transaction.amount, _transaction.currency)),
                            _InfoRow(label: "Gateway", value: _transaction.gateway.replaceAll('_', ' ').toUpperCase()),
                            _InfoRow(label: "Invoice", value: widget.invoice?.title ?? "-"),
                          ],
                        );

                        Widget rightColumn = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isMobile) const SizedBox(height: 16),
                            _SectionLabel("TRANSFER DETAILS"),
                            _InfoRow(label: "Sender", value: senderName, isBold: true),
                            _InfoRow(label: "Notes", value: notes),

                            // --- Verification Proof Section ---
                            if (digitalSignature != null) ...[
                              const SizedBox(height: 16),
                              _SectionLabel("VERIFICATION PROOF"),
                              if (verificationMethod != null) _InfoRow(label: "Method", value: verificationMethod.replaceAll('_', ' ').toUpperCase()),

                              // UPDATED: Show Actual Name if fetched, otherwise fall back to ID
                              if (verifiedBy != null)
                                _InfoRow(
                                  label: "Verified By",
                                  value: _verifierName ?? verifiedBy, // Uses name if fetched
                                ),

                              if (verifiedAt != null) _InfoRow(label: "Verified At", value: _formatIsoDate(verifiedAt)),

                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(AppHelper.translate("digital_signature"), style: TextStyle(fontSize: 11, color: Colors.grey)),
                                    SelectableText(
                                      digitalSignature,
                                      style: const TextStyle(fontSize: 10, fontFamily: 'monospace', color: Colors.blueGrey),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 16),
                            _SectionLabel("ATTACHMENT"),

                            // --- UPDATED: PDF for Offline, Image for others ---
                            if (isOffline)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: _isGeneratingPdf
                                    ? Row(
                                        children: [
                                          LoadingAnimationWidget.staggeredDotsWave(color: Colors.blue, size: 20),
                                          const SizedBox(width: 8),
                                          Text(AppHelper.translate("generating_pdf"), style: TextStyle(color: Colors.grey, fontSize: 13)),
                                        ],
                                      )
                                    : DynamicButton(
                                        onTap: _downloadReceipt,
                                        builder: (_) => Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(EvaIcons.downloadOutline, size: 16),
                                            SizedBox(width: 8),
                                            Text(AppHelper.translate("download_official_receipt"), style: TextStyle(fontSize: 13)),
                                          ],
                                        ),
                                      ),
                              )
                            else if (proofUrl != null)
                              Container(
                                height: 250,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey[300]!),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: PhotoViewerImage(
                                    placeholder: (p0, p1) {
                                      return Center(child: LoadingAnimationWidget.staggeredDotsWave(color: Colors.grey, size: 30));
                                    },
                                    imageUrl: proofUrl,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              )
                            else
                              Text(
                                AppHelper.translate("no_proof_attached"),
                                style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
                              ),
                          ],
                        );

                        if (isMobile) {
                          return Column(
                            children: [
                              leftColumn,
                              Divider(height: 32, color: Theme.of(context).dividerColor),
                              rightColumn,
                            ],
                          );
                        } else {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: leftColumn),
                              const SizedBox(width: 24),
                              Expanded(child: rightColumn),
                            ],
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            // --- Footer Actions ---
            if (_transaction.status == TransactionStatus.pending)
              Column(
                children: [
                  Divider(height: 1, color: Theme.of(context).dividerColor),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (isBankTransfer) ...[
                          if (widget.onReject != null)
                            TextButton.icon(
                              onPressed: () => _showConfirmation(
                                context,
                                title: "Reject Transaction",
                                content: "Are you sure you want to reject this payment?",
                                confirmText: "Reject",
                                confirmColor: Colors.red,
                                onConfirm: widget.onReject!,
                              ),
                              icon: const Icon(EvaIcons.closeCircleOutline, color: Colors.red),
                              label: Text(AppHelper.translate("reject"), style: TextStyle(color: Colors.red)),
                            ),
                          const SizedBox(width: 12),
                          if (widget.onApprove != null)
                            DynamicButton(
                              backgroundColor: Colors.green,
                              onTap: () async {
                                _showConfirmation(
                                  context,
                                  title: "Approve Transaction",
                                  content: "Are you sure you want to approve this payment?",
                                  confirmText: "Approve",
                                  confirmColor: Colors.green,
                                  onConfirm: widget.onApprove!,
                                );
                              },
                              builder: (loading) => Text(AppHelper.translate("approve"), style: TextStyle(color: Colors.white, fontSize: 13)),
                            ),
                        ],

                        if (isVerifiable && widget.onVerify != null)
                          DynamicButton(
                            backgroundColor: Colors.blueAccent,
                            onTap: () async {
                              final updatedTx = await widget.onVerify!();
                              if (updatedTx != null) {
                                setState(() {
                                  _transaction = updatedTx;
                                });
                                // Fetch verifier name again after verification success
                                _fetchVerifierName();
                              }
                            },
                            builder: (hover) => Row(
                              children: [
                                const Icon(EvaIcons.shieldOutline, color: Colors.white, size: 16),
                                const SizedBox(width: 8),
                                Text(_transaction.gateway == 'offline' ? "Secure Verify" : "Verify Payment", style: const TextStyle(color: Colors.white, fontSize: 13)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // ... (Keep _showConfirmation, _getStatusColor, _getStatusIcon, _SectionLabel, and _InfoRow)
  // [Code Omitted for brevity: Assume _showConfirmation and helper classes exist as in previous file]

  void _showConfirmation(
    BuildContext context, {
    required String title,
    required String content,
    required String confirmText,
    required Color confirmColor,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: confirmColor),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
              onConfirm();
            },
            child: Text(confirmText, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(TransactionStatus status) {
    switch (status) {
      case TransactionStatus.succeeded:
        return Colors.green;
      case TransactionStatus.pending:
        return Colors.orange;
      case TransactionStatus.failed:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(TransactionStatus status) {
    switch (status) {
      case TransactionStatus.succeeded:
        return EvaIcons.checkmarkCircle2;
      case TransactionStatus.pending:
        return EvaIcons.clockOutline;
      case TransactionStatus.failed:
        return EvaIcons.alertCircle;
      default:
        return EvaIcons.questionMarkCircle;
    }
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
          color: Theme.of(context).hintColor,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  const _InfoRow({required this.label, required this.value, this.isBold = false});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
