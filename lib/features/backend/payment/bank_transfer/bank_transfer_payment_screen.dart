import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/payment_gateway_setting_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// Assuming this constant exists in your app_constants.dart based on your request.
// If not, you can uncomment the line below or define it centrally.
// const EdgeInsets desktopContentPaddinConstant = EdgeInsets.symmetric(horizontal: 200, vertical: 40);

class BankTransferPaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final double amount;
  final String transactionRef;
  final String invoicePaymentId;
  final List<BankAccountConfig> bankAccounts;

  const BankTransferPaymentScreen({
    super.key,
    required this.invoice,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
    required this.bankAccounts,
  });

  @override
  State<BankTransferPaymentScreen> createState() => _BankTransferPaymentScreenState();
}

class _BankTransferPaymentScreenState extends State<BankTransferPaymentScreen> {
  // Controllers
  final _senderNameController = TextEditingController();
  final _notesController = TextEditingController();

  // State
  XFile? _pickedFile;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _senderNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  // --- Actions ---

  Future<void> _pickProof() async {
    try {
      final file = await StorageService.getImage(
        source: ImageSource.gallery,
        context: context,
        disableCrop: true,
      );
      if (file != null) setState(() => _pickedFile = file);
    } catch (e) {
      AppSnackbar.error(context, "Failed to pick image: $e");
    }
  }

  Future<void> _submitConfirmation() async {
    if (_senderNameController.text.trim().isEmpty) {
      AppSnackbar.error(context, "Please enter the Sender Account Name");
      return;
    }
    if (_pickedFile == null) {
      AppSnackbar.error(context, "Please upload the transfer receipt");
      return;
    }
    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      String? proofUrl;
      final String storagePath = 'schools/${widget.invoice.schoolId}/transactions/${widget.transactionRef}/proof_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final task = await StorageService.uploadFile(path: storagePath, file: _pickedFile!);

      if (task != null) {
        proofUrl = await task.ref.getDownloadURL();
      } else {
        throw AppHelper.translate("failed_upload_receipt_image");
      }

      final result = await bankTransferSubmitPayment.call({
        'schoolId': widget.invoice.schoolId,
        'transactionId': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'notes': _notesController.text.trim(),
        'senderName': _senderNameController.text.trim(),
        'proofUrl': proofUrl,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        if (mounted) {
          AppSnackbar.success(context, "Proof submitted! Waiting for verification.");
          Navigator.pop(context, true);
        }
      } else {
        throw data['error'] ?? "Unknown error occurred";
      }
    } catch (e) {
      if (mounted) {
        if (e.toString().contains("ALREADY_SUBMITTED")) {
          AppSnackbar.success(context, "Payment was already received.");
          Navigator.pop(context, true);
        } else {
          AppSnackbar.error(context, "Submission Failed: $e");
          setState(() => _isSubmitting = false);
        }
      }
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    AppSnackbar.success(context, "$label copied to clipboard");
  }

  // --- UI Helpers ---

  bool get _isDesktop {
    return MediaQuery.of(context).size.width > 800;
  }

  BoxDecoration get _softShadowDecoration {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: isDark ? Colors.black.withOpacity(0.2) : Colors.grey.withOpacity(0.08),
          blurRadius: 20,
          offset: const Offset(0, 4),
          spreadRadius: 0,
        ),
      ],
      border: isDark ? Border.all(color: Colors.white10) : null,
    );
  }

  // --- Main Build ---

  @override
  Widget build(BuildContext context) {
    // Determine padding based on device type
    final EdgeInsets effectivePadding = _isDesktop
        ? EdgeInsets.symmetric(vertical: kSpacing, horizontal: desktopContentPadding) // Using your constant
        : const EdgeInsets.all(kSpacing);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppHelper.translate("bank_transfer")),
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      body: _isSubmitting
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const LoadingAnimationWidget(),
                  const SizedBox(height: 24),
                  Text(AppHelper.translate("uploading_proof"), style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: effectivePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Amount Header
                  _buildAmountSection(context),
                  const SizedBox(height: 24),

                  // 2. Bank Accounts
                  Text(
                    AppHelper.translate("available_accounts"),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  ...widget.bankAccounts.where((a) => a.isActive).map((a) => _buildBankAccountCard(a)),

                  const SizedBox(height: 24),
                  Divider(color: Theme.of(context).dividerColor, thickness: 1),
                  const SizedBox(height: 24),

                  // 3. Proof Upload Form
                  Text(
                    AppHelper.translate("payment_confirmation"),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Please upload the transfer receipt and enter the sender's name.",
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  _buildProofForm(context),
                  const SizedBox(height: 20),
                  Align(
                    alignment: Alignment.topRight,
                    child: DynamicButton(
                      onTap: _isSubmitting ? null : _submitConfirmation,
                      builder: (_) => Text(
                        _isSubmitting ? "Processing..." : AppHelper.translate("confirm_payment"),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }

  // --- Sub-Widgets ---

  Widget _buildAmountSection(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: _softShadowDecoration,
      child: Column(
        children: [
          Text(AppHelper.translate("total_amount_due"), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
          const SizedBox(height: 8),
          Text(
            AppHelper.formatCurrency(widget.amount, widget.invoice.currency),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              AppHelper.translate("please_transfer_exact_amount"),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankAccountCard(BankAccountConfig account) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: _softShadowDecoration,
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.grey[100],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.account_balance, color: Theme.of(context).colorScheme.primary),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.bankCode.toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          account.accountHolderName,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(color: Theme.of(context).dividerColor, height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("account_number"),
                        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        account.accountNumber,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => _copyToClipboard(account.accountNumber, AppHelper.translate("account_number_label")),
                    icon: Icon(Icons.copy_rounded, color: Theme.of(context).colorScheme.primary),
                    tooltip: AppHelper.translate("copy_to_clipboard"),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProofForm(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = Theme.of(context).dividerColor;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _softShadowDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Name Field
          TextFormField(
            controller: _senderNameController,
            decoration: InputDecoration(
              labelText: "Sender Account Name",
              hintText: "e.g. John Doe",
              prefixIcon: const Icon(Icons.person_outline),
              filled: true,
              fillColor: isDark ? Colors.grey[900] : Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.transparent),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Upload Area
          Text(AppHelper.translate("transfer_receipt"), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _pickProof,
            child: Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[900] : Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _pickedFile != null ? Colors.transparent : borderColor,
                  width: 1.5,
                  style: _pickedFile != null ? BorderStyle.solid : BorderStyle.solid,
                ),
              ),
              child: _pickedFile == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.cloud_upload_outlined, size: 40, color: Theme.of(context).hintColor),
                        const SizedBox(height: 12),
                        Text(
                          AppHelper.translate("click_to_upload_image"),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppHelper.translate("jpg_or_png"),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor),
                        ),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Image.network(
                              _pickedFile!.path,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image)),
                            ),
                          ),
                          Container(
                            color: Colors.black12, // Slight overlay
                          ),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.edit, color: Colors.black),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 20),

          // Notes Field
          TextFormField(
            controller: _notesController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: "Notes (Optional)",
              hintText: AppHelper.translate("add_reference_number_hint"),
              alignLabelWithHint: true,
              filled: true,
              fillColor: isDark ? Colors.grey[900] : Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
