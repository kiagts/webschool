import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

class TransactionDetailModal extends StatefulWidget {
  final TransactionModel transaction;
  final UserModel? user;
  final InstitutionInvoiceModel? invoice;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  // Changed to return Future<TransactionModel?> for local update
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

  @override
  void initState() {
    super.initState();
    _transaction = widget.transaction;
  }

  @override
  Widget build(BuildContext context) {
    // Use local _transaction state
    final isBankTransfer = ['bank_transfer', 'manual', 'manual_bank_transfer'].contains(_transaction.gateway);
    final isVerifiable = ['midtrans', 'paypal', 'stripe', 'xendit', 'paystack'].contains(_transaction.gateway);

    final metadata = _transaction.gatewayMetadata;
    final proofUrl = metadata['proof_of_payment_url'] ?? metadata['proof_url'] ?? metadata['proofUrl'];
    final senderName = metadata['sender_name'] ?? metadata['senderName'] ?? '-';
    final notes = metadata['user_notes'] ?? metadata['notes'] ?? _transaction.description ?? '-';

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
                        const Text(
                          "Transaction Details",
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
                                    "Processed on ${DateFormat('dd MMM yyyy, HH:mm').format(_transaction.completedAt!.toDate())}",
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
                            const SizedBox(height: 16),
                            _SectionLabel("ATTACHMENT"),
                            if (proofUrl != null)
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
                              const Text(
                                "No proof attached",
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
            // Only show actions if status is pending
            if (_transaction.status == TransactionStatus.pending)
              Column(
                children: [
                  Divider(height: 1, color: Theme.of(context).dividerColor),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Bank Transfer: Approve / Reject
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
                              label: const Text("Reject", style: TextStyle(color: Colors.red)),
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
                              builder: (loading) => const Text("Approve", style: TextStyle(color: Colors.white, fontSize: 13)),
                            ),
                        ],

                        // Auto Gateways: Verify
                        if (isVerifiable && widget.onVerify != null)
                          DynamicButton(
                            backgroundColor: Colors.blueAccent,
                            onTap: () async {
                              // Execute passed onVerify function
                              final updatedTx = await widget.onVerify!();
                              // If success (returned not null), update local state
                              if (updatedTx != null) {
                                setState(() {
                                  _transaction = updatedTx;
                                });
                              }
                            },
                            builder: (hover) => Row(
                              children: [
                                Icon(EvaIcons.shieldOutline, color: Colors.white, size: 16),
                                const SizedBox(width: 8),
                                const Text("Verify Payment", style: TextStyle(color: Colors.white, fontSize: 13)),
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
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: confirmColor),
            onPressed: () {
              Navigator.pop(ctx); // Close dialog
              Navigator.pop(context); // Close modal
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

// ... Keep _SectionLabel and _InfoRow classes as they were ...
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
