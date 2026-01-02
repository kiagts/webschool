import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart'; // Ensure this is imported
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:url_launcher/url_launcher_string.dart';

class TransactionDetailModal extends StatelessWidget {
  final TransactionModel transaction;
  final UserModel? user;
  final InstitutionInvoiceModel? invoice;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const TransactionDetailModal({
    super.key,
    required this.transaction,
    this.user,
    this.invoice,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isBankTransfer = transaction.gateway == 'bank_transfer' || transaction.gateway == 'manual' || transaction.gateway == 'manual_bank_transfer';

    final metadata = transaction.gatewayMetadata;

    // Mapping keys
    final proofUrl = metadata['proof_of_payment_url'] ?? metadata['proof_url'] ?? metadata['proofUrl'];
    final senderName = metadata['sender_name'] ?? metadata['senderName'] ?? '-';
    final notes = metadata['user_notes'] ?? metadata['notes'] ?? transaction.description ?? '-';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: EdgeInsets.all(10),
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
                          "Ref: ${transaction.referenceId ?? transaction.id}",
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
                        color: _getStatusColor(transaction.status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _getStatusColor(transaction.status).withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          Icon(_getStatusIcon(transaction.status), color: _getStatusColor(transaction.status)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Status: ${transaction.status.name.toUpperCase()}",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: _getStatusColor(transaction.status),
                                  ),
                                ),
                                if (transaction.completedAt != null)
                                  Text(
                                    "Processed on ${DateFormat('dd MMM yyyy, HH:mm').format(transaction.completedAt!.toDate())}",
                                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- Responsive Layout for Info ---
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // If width is small (Mobile), use Column. If wide (Desktop), use Row.
                        bool isMobile = constraints.maxWidth < 500;

                        Widget leftColumn = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SectionLabel("PAYER INFO"),
                            _InfoRow(label: "Name", value: user?.name ?? "Unknown"),
                            _InfoRow(label: "Email", value: user?.email ?? "-"),
                            const SizedBox(height: 16),
                            _SectionLabel("PAYMENT INFO"),
                            _InfoRow(label: "Amount", value: AppHelper.formatCurrency(transaction.amount, transaction.currency)),
                            _InfoRow(label: "Gateway", value: transaction.gateway.replaceAll('_', ' ').toUpperCase()),
                            _InfoRow(label: "Invoice", value: invoice?.title ?? "-"),
                          ],
                        );

                        Widget rightColumn = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isMobile) const SizedBox(height: 16), // Spacing for mobile stack
                            _SectionLabel("TRANSFER DETAILS"),
                            _InfoRow(label: "Sender", value: senderName, isBold: true),
                            _InfoRow(label: "Notes", value: notes),
                            const SizedBox(height: 16),
                            _SectionLabel("ATTACHMENT"),
                            if (proofUrl != null)
                              GestureDetector(
                                onTap: () => launchUrlString(proofUrl),
                                child: Container(
                                  height: 150,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.grey[300]!),
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Image.network(
                                            proofUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (c, o, s) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 8,
                                        right: 8,
                                        child: Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.6),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.open_in_new, color: Colors.white, size: 16),
                                        ),
                                      ),
                                    ],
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
                          // Mobile: Stack vertically
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              leftColumn,
                              if (isBankTransfer) ...[
                                Divider(height: 32, color: Theme.of(context).dividerColor),
                                rightColumn,
                              ],
                            ],
                          );
                        } else {
                          // Desktop: Side-by-side
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: leftColumn),
                              if (isBankTransfer) ...[
                                const SizedBox(width: 24),
                                Expanded(child: rightColumn),
                              ],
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
            if (transaction.status == TransactionStatus.pending && (onApprove != null || onReject != null))
              Column(
                children: [
                  Divider(height: 1, color: Theme.of(context).dividerColor),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (onReject != null)
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              onReject!();
                            },
                            icon: const Icon(EvaIcons.closeCircleOutline, color: Colors.red),
                            label: const Text("Reject", style: TextStyle(color: Colors.red)),
                          ),
                        const SizedBox(width: 12),
                        if (onApprove != null)
                          DynamicButton(
                            backgroundColor: Colors.green,
                            onTap: () async {
                              Navigator.pop(context);
                              onApprove!();
                            },
                            builder: (loading) => Text(
                              "Approve",
                              style: TextStyle(color: Colors.white, fontSize: 13),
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

extension StringExtension on String {
  String get capitalize {
    if (isEmpty) return this;
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
