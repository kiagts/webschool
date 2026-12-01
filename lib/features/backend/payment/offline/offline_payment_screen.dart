import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'receipt_pdf_helper.dart';

class OfflinePaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final String transactionId;

  const OfflinePaymentScreen({
    super.key,
    required this.invoice,
    required this.transactionId,
  });

  @override
  State<OfflinePaymentScreen> createState() => _OfflinePaymentScreenState();
}

class _OfflinePaymentScreenState extends State<OfflinePaymentScreen> {
  // Dependencies
  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // State
  bool _isLoading = true;
  bool _isGeneratingPdf = false;
  TransactionModel? _transaction;

  // Data for Receipt
  String _studentName = "Loading...";

  // Form for Payer
  final TextEditingController _payerNameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  @override
  void dispose() {
    _payerNameController.dispose();
    super.dispose();
  }

  Future<void> _initializeData() async {
    setState(() => _isLoading = true);

    try {
      final doc = await dbRefs.transactionsRef.doc(widget.transactionId).get();
      if (!doc.exists) {
        if (mounted) AppSnackbar.error(context, "Transaction not found");
        return;
      }
      _transaction = TransactionModel.fromFirestore(doc);

      if (_transaction?.userId != null) {
        UserModel? student = await UserService.getUserById(_transaction!.userId);
        if (student != null) {
          _studentName = student.name ?? '';
        } else {
          _studentName = "Unknown Student";
        }
      }

      final currentUser = userController.userData.value;
      if (currentUser != null) {
        _payerNameController.text = currentUser.name ?? '';
      } else {
        _payerNameController.text = _studentName;
      }
    } catch (e) {
      debugPrint("Error initializing offline payment screen: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_load_payment_details"));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Action
  // ---------------------------------------------------------------------------

  Future<void> _handleDownloadReceipt() async {
    if (!_formKey.currentState!.validate()) return;
    if (_transaction == null) return;

    setState(() => _isGeneratingPdf = true);

    try {
      await ReceiptPdfHelper.generateAndDownload(
        transaction: _transaction!,
        schoolSettings: settingController.schoolSetting.value,
        studentName: _studentName,
        payerName: _payerNameController.text.trim(),
        invoiceTitle: widget.invoice.title,
        invoiceRef: widget.invoice.id ?? '-',
      );
    } catch (e) {
      debugPrint("Error downloading receipt: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_download_receipt"));
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final backgroundColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("offline_payment")),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.close, color: isDark ? Colors.white : Colors.black),
          onPressed: () => context.go(AppUrl.billing),
        ),
      ),
      body: _isLoading || _transaction == null
          ? const Center(child: LoadingAnimationWidget())
          : SafeArea(
              child: ResponsiveBuilder(
                mobileBuilder: (context, constraints) => _buildContent(context, isDark),
                tabletBuilder: (context, constraints) => Center(
                  child: SizedBox(width: 600, child: _buildContent(context, isDark)),
                ),
                desktopBuilder: (context, constraints) => Center(
                  child: SizedBox(width: 600, child: _buildContent(context, isDark)),
                ),
              ),
            ),
    );
  }

  Widget _buildContent(BuildContext context, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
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
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_user_outlined, size: 48, color: Colors.blue),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    AppHelper.translate("secure_payment_voucher"),
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    AppHelper.translate("generate_official_receipt_ensure_details"),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600], fontSize: 13),
                  ),

                  const SizedBox(height: 32),
                  _buildDashedDivider(context, isDark),
                  const SizedBox(height: 32),

                  Text(
                    AppHelper.translate("total_due_caps"),
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppHelper.formatCurrency(_transaction!.amount, _transaction!.currency),
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 32),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      AppHelper.translate("payer_details"),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.grey[300] : Colors.grey[800],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _payerNameController,
                    decoration: InputDecoration(
                      labelText: "Paid By (Name)",
                      hintText: AppHelper.translate("enter_full_name"),
                      filled: true,
                      fillColor: isDark ? Colors.grey[900] : Colors.grey[50],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                    validator: (value) => value == null || value.isEmpty ? 'Required' : null,
                  ),

                  const SizedBox(height: 32),

                  _isGeneratingPdf
                      ? const LoadingAnimationWidget()
                      : SizedBox(
                          width: double.infinity,
                          child: DynamicButton(
                            onTap: _handleDownloadReceipt, // Calls the new helper
                            builder: (_) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.lock_outline, color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  AppHelper.translate("download_official_receipt"),
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: TextButton(
              onPressed: () => context.go(AppUrl.billing),
              child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Colors.grey[600])),
            ),
          ),
          const SizedBox(height: 30),
        ],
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
