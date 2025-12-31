import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:intl/intl.dart';

class BankTransferAdminScreen extends StatefulWidget {
  final String schoolId;

  const BankTransferAdminScreen({super.key, required this.schoolId});

  @override
  State<BankTransferAdminScreen> createState() => _BankTransferAdminScreenState();
}

class _BankTransferAdminScreenState extends State<BankTransferAdminScreen> {
  // Helper to format currency - replace with your app's formatter
  final currencyFormat = NumberFormat.simpleCurrency();

  Future<void> _approveTransaction(String transactionId) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: LoadingAnimationWidget()),
      );

      final result = await FirebaseFunctions.instanceFor(region: 'asia-southeast2').httpsCallable('approveBankTransfer').call({
        'schoolId': widget.schoolId,
        'transactionId': transactionId,
      });

      if (mounted) Navigator.pop(context); // Close loading

      final data = result.data as Map<String, dynamic>;
      if (data['success'] == true) {
        if (mounted) AppSnackbar.success(context, "Transaction Approved & Ledger Updated!");
      } else {
        throw data['error'] ?? "Unknown error";
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading
        AppSnackbar.error(context, "Approval Failed: $e");
      }
    }
  }

  Future<void> _rejectTransaction(String transactionId) async {
    final reasonController = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Reject Transaction"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Are you sure you want to reject this payment?"),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: "Reason for rejection",
                hintText: "e.g. Funds not received",
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("Reject"),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: LoadingAnimationWidget()),
      );

      final result = await FirebaseFunctions.instanceFor(region: 'asia-southeast2').httpsCallable('rejectBankTransfer').call({
        'schoolId': widget.schoolId,
        'transactionId': transactionId,
        'reason': reasonController.text.trim(),
      });

      if (mounted) Navigator.pop(context);

      final data = result.data as Map<String, dynamic>;
      if (data['success'] == true) {
        if (mounted) AppSnackbar.success(context, "Transaction Rejected.");
      } else {
        throw data['error'];
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        AppSnackbar.error(context, "Rejection Failed: $e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Pending Bank Transfers")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('school').doc(widget.schoolId).collection('transactions').where('status', isEqualTo: 'verification_pending').where('gateway', isEqualTo: 'bank_transfer').orderBy('updated_at', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: LoadingAnimationWidget());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  const Text("No pending transfers", style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(kSpacing),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final id = docs[index].id;

              // Safe data extraction
              final amount = data['amount'] ?? 0;
              final currency = data['currency'] ?? 'IDR';
              final notes = data['description'] ?? 'No notes';
              final userMeta = data['gateway_metadata'] ?? {};
              final userNotes = userMeta['user_notes'] ?? notes;
              final timestamp = (data['updated_at'] as Timestamp?)?.toDate();

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CustomCardWidget(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.orange),
                            ),
                            child: const Text(
                              "Needs Verification",
                              style: TextStyle(fontSize: 12, color: Colors.orange, fontWeight: FontWeight.bold),
                            ),
                          ),
                          Text(
                            timestamp != null ? DateFormat('MMM dd, HH:mm').format(timestamp) : '-',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.blue[50],
                            child: const Icon(Icons.person, color: Colors.blue),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Transaction ID: ${id.substring(0, 8)}...",
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text("User Notes: $userNotes", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                          Text(
                            "$currency $amount",
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _rejectTransaction(id),
                            icon: const Icon(Icons.close, size: 16),
                            label: const Text("Reject"),
                            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            onPressed: () => _approveTransaction(id),
                            icon: const Icon(Icons.check, size: 16),
                            label: const Text("Approve"),
                            style: FilledButton.styleFrom(backgroundColor: Colors.green),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
