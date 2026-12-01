import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class BankTransferPaymentStatusScreen extends StatefulWidget {
  final String orderId;

  const BankTransferPaymentStatusScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<BankTransferPaymentStatusScreen> createState() => _BankTransferPaymentStatusScreenState();
}

class _BankTransferPaymentStatusScreenState extends State<BankTransferPaymentStatusScreen> {
  // Dependencies
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // State
  bool _isLoading = true;
  bool _isUploading = false;
  TransactionModel? _transaction;

  // Inputs
  XFile? _selectedImage;
  late TextEditingController _senderNameController;
  late TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _senderNameController = TextEditingController();
    _notesController = TextEditingController();
    _fetchTransaction();
  }

  @override
  void dispose() {
    _senderNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _fetchTransaction() async {
    setState(() => _isLoading = true);
    try {
      final doc = await dbRefs.transactionsRef.doc(widget.orderId).get();
      if (doc.exists) {
        _transaction = TransactionModel.fromFirestore(doc);

        // Pre-fill controllers with existing metadata
        final meta = _transaction!.gatewayMetadata;
        _senderNameController.text = meta['sender_name'] ?? '';
        _notesController.text = meta['user_notes'] ?? '';
      }
    } catch (e) {
      debugPrint("Error fetching transaction: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    try {
      final pickedFile = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
      );
      if (pickedFile != null) {
        setState(() {
          _selectedImage = pickedFile;
        });
      }
    } catch (e) {
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_pick_image"));
    }
  }

  Future<void> _cancelTransaction() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppHelper.translate("cancel_transaction")),
        content: Text(AppHelper.translate("cancel_transaction_confirm")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppHelper.translate("no_keep_it")),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppHelper.translate("yes_cancel"), style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    try {
      await dbRefs.transactionsRef.doc(widget.orderId).update({'status': 'cancelled'});

      if (mounted) {
        AppSnackbar.success(context, "Transaction cancelled successfully");
        await _fetchTransaction();
      }
    } catch (e) {
      debugPrint("Cancel error: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_cancel_transaction"));
      setState(() => _isLoading = false);
    }
  }

  Future<void> _submitUpdate() async {
    if (_transaction == null) return;

    setState(() => _isUploading = true);
    try {
      String? downloadUrl;

      if (_selectedImage != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final storagePath = 'schools/${_transaction!.schoolId}/transactions/${_transaction!.id}/proof_$timestamp.jpg';

        final task = await StorageService.uploadFile(path: storagePath, file: _selectedImage!);

        if (task != null) {
          downloadUrl = await task.ref.getDownloadURL();
        } else {
          throw AppHelper.translate("failed_upload_receipt_image");
        }
      }

      final Map<String, dynamic> updateData = {
        'gateway_metadata.sender_name': _senderNameController.text.trim(),
        'gateway_metadata.user_notes': _notesController.text.trim(),
        'gateway_metadata.user_confirmed_at': Timestamp.now(),
      };

      if (downloadUrl != null) {
        updateData['gateway_metadata.proof_of_payment_url'] = downloadUrl;
      }

      await dbRefs.transactionsRef.doc(_transaction!.id).update(updateData);

      if (mounted) {
        AppSnackbar.success(context, "Transaction details updated successfully");
        setState(() {
          _selectedImage = null;
        });
        await _fetchTransaction();
      }
    } catch (e) {
      debugPrint("Update error: $e");
      if (mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_update_details_try_again"));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Background color for the screen
    final backgroundColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);

    return Scaffold(
      backgroundColor: backgroundColor,

      body: _isLoading
          ? const Center(child: LoadingAnimationWidget())
          : _transaction == null
          ? _buildNotFound(context)
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500), // Limits width on desktop
                    child: Column(
                      children: [
                        _buildReceiptCard(context, isDark),
                        const SizedBox(height: 24),
                        _buildBottomActions(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildNotFound(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(AppHelper.translate("transaction_not_found"), style: TextStyle(color: Colors.grey[600], fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildReceiptCard(BuildContext context, bool isDark) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 32),
          // 1. Status Notification (Large Icon Style)
          _buildStatusHeader(context, isDark),

          const SizedBox(height: 24),

          // 2. Amount Display
          Center(
            child: Text(
              AppHelper.formatCurrency(_transaction!.amount, _transaction!.currency),
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),

          const SizedBox(height: 32),
          _buildDashedDivider(context, isDark),
          const SizedBox(height: 32),

          // 3. Details Form
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: _buildDetailsContent(context, isDark),
          ),

          const SizedBox(height: 24),
          _buildDashedDivider(context, isDark),
          const SizedBox(height: 24),

          // 4. Proof Section & Buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: _buildProofSection(context, isDark),
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // --- Restored "Previous Style" Status Notification ---
  Widget _buildStatusHeader(BuildContext context, bool isDark) {
    Color color;
    IconData icon;
    String title;
    String message;

    switch (_transaction!.status) {
      case TransactionStatus.succeeded:
        color = Colors.green;
        icon = Icons.check_circle_outline;
        title = "Payment Successful";
        message = "We have received your payment. Thank you!";
        break;
      case TransactionStatus.failed:
        color = Colors.red;
        icon = Icons.error_outline;
        title = "Payment Failed";
        message = "The transaction was rejected or failed.";
        break;
      case TransactionStatus.cancelled:
        color = Colors.grey;
        icon = Icons.cancel_outlined;
        title = "Cancelled";
        message = "You have cancelled this transaction.";
        break;
      case TransactionStatus.pending:
      default:
        color = Colors.orange;
        icon = Icons.access_time;
        title = AppHelper.translate("awaiting_confirmation");
        message = "Your transfer is being reviewed.";
        break;
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 50, color: color),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildDetailsContent(BuildContext context, bool isDark) {
    final meta = _transaction!.gatewayMetadata;
    final confirmedAt = meta['user_confirmed_at'] is Timestamp ? (meta['user_confirmed_at'] as Timestamp).toDate() : null;

    final currentUser = userController.userData.value;
    final isSender = currentUser?.id != null && currentUser!.id == _transaction!.senderId;
    final isPending = _transaction!.status == TransactionStatus.pending;
    final canEdit = isSender && isPending;

    return Column(
      children: [
        _buildInfoRow(context, "Order ID", _transaction!.referenceId ?? _transaction!.id, isMono: true),
        const SizedBox(height: 16),
        _buildInfoRow(context, "Date", DateFormat('dd MMM yyyy, HH:mm').format(_transaction!.createdAt.toDate())),
        if (confirmedAt != null) ...[
          const SizedBox(height: 16),
          _buildInfoRow(context, AppHelper.translate("confirmed_at"), DateFormat('dd MMM yyyy, HH:mm').format(confirmedAt)),
        ],

        const SizedBox(height: 24),

        if (canEdit) ...[
          _buildEditableField(context, controller: _senderNameController, label: "Sender Name", isDark: isDark),
          const SizedBox(height: 16),
          _buildEditableField(context, controller: _notesController, label: "Notes", isDark: isDark, maxLines: 2),
        ] else ...[
          _buildInfoRow(context, "Sender Name", _senderNameController.text.isNotEmpty ? _senderNameController.text : '-'),
          const SizedBox(height: 16),
          _buildInfoRow(context, "Notes", _notesController.text.isNotEmpty ? _notesController.text : '-'),
        ],
      ],
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value, {bool isMono = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey[600], fontSize: 13),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              fontFamily: isMono ? 'Monospace' : null,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditableField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required bool isDark,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey[600]),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: isDark ? Colors.grey[800] : const Color(0xFFF9FAFB),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: isDark ? Colors.grey[700]! : Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: isDark ? Colors.grey[700]! : Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).primaryColor),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildProofSection(BuildContext context, bool isDark) {
    final currentUser = userController.userData.value;
    final isSender = currentUser?.id != null && currentUser!.id == _transaction!.senderId;
    final isPending = _transaction!.status == TransactionStatus.pending;
    final canEdit = isSender && isPending;

    final String? currentProofUrl = _transaction!.gatewayMetadata['proof_of_payment_url'];

    // If cancelled and no proof, show nothing
    if (_transaction!.status == TransactionStatus.cancelled && (currentProofUrl == null || currentProofUrl.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(AppHelper.translate("payment_proof"), style: TextStyle(color: Colors.grey[600], fontSize: 13)),
            if (canEdit)
              GestureDetector(
                onTap: _pickImage,
                child: Text(
                  AppHelper.translate("change_label"),
                  style: TextStyle(
                    color: Theme.of(context).primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          height: 180,
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[900] : Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isDark ? Colors.grey[800]! : Colors.grey[200]!),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _buildProofImage(currentProofUrl),
          ),
        ),

        // Action Buttons with Responsive Logic
        if (canEdit) ...[
          const SizedBox(height: 32),

          // --- UPDATED LAYOUT LOGIC ---
          ResponsiveBuilder.isDesktop(context)
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _isLoading || _isUploading ? null : _cancelTransaction,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red[400],
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      ),
                      child: Text(AppHelper.translate("cancel_transaction")),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 200, // Fixed width for desktop button
                      child: DynamicButton(
                        onTap: _submitUpdate,
                        isLoading: _isUploading,
                        builder: (h) => Text(
                          AppHelper.translate("update_receipt"),
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DynamicButton(
                      onTap: _submitUpdate,
                      isLoading: _isUploading,
                      builder: (h) => Text(
                        AppHelper.translate("update_receipt"),
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _isLoading || _isUploading ? null : _cancelTransaction,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red[400],
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(AppHelper.translate("cancel_transaction")),
                    ),
                  ],
                ),
        ],
      ],
    );
  }

  Widget _buildProofImage(String? currentProofUrl) {
    if (_selectedImage != null) {
      return Image.file(File(_selectedImage!.path), fit: BoxFit.cover);
    }
    if (currentProofUrl != null && currentProofUrl.isNotEmpty) {
      return GestureDetector(
        onTap: () => showDialog(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: Colors.transparent,
            child: InteractiveViewer(child: Image.network(currentProofUrl)),
          ),
        ),
        child: Image.network(
          currentProofUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
        ),
      );
    }
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.imageOutline, size: 32, color: Colors.grey[400]),
          const SizedBox(height: 8),
          Text(AppHelper.translate("no_proof_attached"), style: TextStyle(color: Colors.grey[400], fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildBottomActions(BuildContext context) {
    return TextButton.icon(
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          if (_transaction?.invoicePaymentId != null) {
            context.go('${AppUrl.billing}/${_transaction?.invoiceId}');
          } else {
            context.go(AppUrl.billing);
          }
        }
      },
      icon: const Icon(Icons.arrow_back, size: 18),
      label: Text(AppHelper.translate("back_to_billing")),
      style: TextButton.styleFrom(
        foregroundColor: Colors.grey[600],
      ),
    );
  }

  Widget _buildDashedDivider(BuildContext context, bool isDark) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 8.0;
        const dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: isDark ? Colors.grey[700] : Colors.grey[300]),
              ),
            );
          }),
        );
      },
    );
  }
}
