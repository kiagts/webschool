import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/features/backend/polling/controllers/polling_form_controller.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

class PollingFormScreen extends StatefulWidget {
  final PollingModel? polling;
  const PollingFormScreen({super.key, this.polling});

  @override
  State<PollingFormScreen> createState() => _PollingFormScreenState();
}

class _PollingFormScreenState extends State<PollingFormScreen> {
  late PollingFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PollingFormController(pollingData: widget.polling));
  }

  @override
  void dispose() {
    Get.delete<PollingFormController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // === THEME ADAPTATION VARIABLES ===
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    // Adaptive colors based on theme
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);
    final Color accentGlow = primaryColor.withOpacity(isDark ? 0.05 : 0.15);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        title: Text(
          (widget.polling == null ? 'Create Polling' : 'Edit Polling').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_line, size: 22),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000), // Max Width Wrapper 1000
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !isDark) BoxShadow(color: accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: isDark ? Colors.white10 : borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.all(isDesktop ? 32 : 24).copyWith(bottom: MediaQuery.of(context).padding.bottom + 60),
                    child: Obx(() {
                      if (controller.firstLoading.value) {
                        return const SizedBox.shrink();
                      }
                      return FormBuilder(
                        key: controller.formKey,
                        child: _buildContent(
                          isMobile: isMobile,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          textMain: textMain,
                          textSub: textSub,
                          borderColor: borderColor,
                          inputBg: inputBg,
                        ),
                      );
                    }),
                  ),

                  Obx(() {
                    if (controller.firstLoading.value || controller.isLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.8),
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent({
    required bool isMobile,
    required bool isDark,
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
    required Color inputBg,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('General Info', 'Informasi utama polling dan pemilihan', Remix.information_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),

        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _labelWidget('Banner (1:1)', textSub),
                const SizedBox(height: 6),
                Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    color: inputBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Obx(
                    () => ImageFieldWidget(
                      imageUrl: controller.bannerImageUrl.value,
                      fileImage: controller.bannerImageFile.value,
                      width: 160,
                      height: 160,
                      borderRadius: 16,
                      onTap: () => _pickImage(isBanner: true),
                    ),
                  ),
                ),
              ],
            ),
            if (!isMobile) const SizedBox(width: 24),
            if (isMobile) const SizedBox(height: 20),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTextField(
                    name: 'title',
                    controller: controller.titleController,
                    label: 'Judul Pemilihan',
                    hint: 'e.g. Pemilihan Ketua OSIS 2026',
                    validators: [FormBuilderValidators.required()],
                    textSub: textSub,
                    inputBg: inputBg,
                    borderColor: borderColor,
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    name: 'description',
                    controller: controller.descriptionController,
                    label: 'Deskripsi Singkat',
                    hint: 'Tuliskan peraturan atau detail singkat...',
                    maxLines: 3,
                    textSub: textSub,
                    inputBg: inputBg,
                    borderColor: borderColor,
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        _buildSectionHeader('Schedule & Security', 'Waktu pelaksanaan dan token keamanan', Remix.calendar_event_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),

        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildDatePicker(
                name: 'start_date',
                label: 'Mulai',
                initialValue: controller.startDate.value?.toDate(),
                onChanged: (val) => controller.startDate.value = val != null ? Timestamp.fromDate(val) : null,
                textSub: textSub,
                inputBg: inputBg,
                borderColor: borderColor,
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDatePicker(
                name: 'end_date',
                label: 'Selesai',
                initialValue: controller.endDate.value?.toDate(),
                onChanged: (val) => controller.endDate.value = val != null ? Timestamp.fromDate(val) : null,
                textSub: textSub,
                inputBg: inputBg,
                borderColor: borderColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // --- PERBAIKAN: Menambahkan Field Counted At ---
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildDropdownWrapper(
                label: 'Status',
                textSub: textSub,
                child: FormBuilderDropdown<PollingStatus>(
                  name: 'status',
                  initialValue: controller.status.value,
                  decoration: _cleanInputDecoration(hint: 'Status', inputBg: inputBg, borderColor: borderColor),
                  items: PollingStatus.values
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(status.name.toUpperCase(), style: AppDecoration.inputTextStyle(context)),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => controller.status.value = val ?? PollingStatus.draft,
                ),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDatePicker(
                name: 'counted_at',
                label: 'Mulai Tabulasi (Counted At)',
                initialValue: controller.countedAt.value?.toDate(),
                onChanged: (val) => controller.countedAt.value = val != null ? Timestamp.fromDate(val) : null,
                textSub: textSub,
                inputBg: inputBg,
                borderColor: borderColor,
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTextField(
                name: 'token',
                controller: controller.tokenController,
                label: 'Security Token',
                hint: 'Token untuk Kiosk Voting',
                validators: [FormBuilderValidators.required()],
                textSub: textSub,
                inputBg: inputBg,
                borderColor: borderColor,
                suffixIcon: IconButton(
                  icon: Icon(Remix.refresh_line, color: primaryColor, size: 18),
                  onPressed: controller.generateToken,
                  tooltip: 'Generate Random Token',
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildSectionHeader('Daftar Kandidat', 'Kelola opsi atau paslon yang dapat dipilih', Remix.group_line, primaryColor, textMain, textSub),
            ),
            const SizedBox(width: 16),
            DynamicButton(
              onTap: controller.addCandidate,
              backgroundColor: primaryColor,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              builder: (isHovered) => Row(
                children: const [
                  Icon(Remix.add_line, size: 16, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    "Add Option",
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        Obx(
          () => ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.candidates.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (ctx, index) {
              final cand = controller.candidates[index];
              return _buildCandidateRow(index: index, cand: cand, isMobile: isMobile, inputBg: inputBg, borderColor: borderColor, textSub: textSub);
            },
          ),
        ),

        const SizedBox(height: 40),

        Row(
          children: [
            Expanded(
              flex: 1,
              child: SizedBox(
                height: 45,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Text(
                    "Cancel",
                    style: TextStyle(color: textSub, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 45,
                child: Obx(
                  () => DynamicButton(
                    onTap: controller.isLoading.value ? null : () => controller.save(context: context),
                    backgroundColor: primaryColor,
                    hoverColor: primaryColor.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(8),
                    isLoading: controller.isLoading.value,
                    builder: (isHovered) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            (widget.polling == null ? 'Save Polling' : 'Update Polling').toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCandidateRow({required int index, required CandidateInputData cand, required bool isMobile, required Color inputBg, required Color borderColor, required Color textSub}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: inputBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: _buildResponsiveRow(
        isMobile: isMobile,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _labelWidget('Photo (1:1)', textSub),
              const SizedBox(height: 6),
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: Obx(
                  () => ImageFieldWidget(
                    imageUrl: cand.imageUrl.value,
                    fileImage: cand.imageFile.value,
                    width: 80,
                    height: 80,
                    borderRadius: 12,
                    onTap: () => _pickImage(isBanner: false, candData: cand),
                  ),
                ),
              ),
            ],
          ),
          if (!isMobile) const SizedBox(width: 16),
          if (isMobile) const SizedBox(height: 16),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _labelWidget('Nama Kandidat / Paslon', textSub),
                const SizedBox(height: 6),
                SizedBox(
                  height: 45,
                  child: TextFormField(
                    controller: cand.nameCtrl,
                    style: AppDecoration.inputTextStyle(context),
                    decoration: _cleanInputDecoration(hint: 'e.g. Paslon 01', inputBg: Theme.of(context).cardColor, borderColor: borderColor),
                    validator: (val) => val == null || val.isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(height: 12),
                _labelWidget('Visi & Misi', textSub),
                const SizedBox(height: 6),
                TextFormField(
                  controller: cand.descCtrl,
                  maxLines: 2,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: _cleanInputDecoration(hint: 'Tuliskan visi misi singkat...', inputBg: Theme.of(context).cardColor, borderColor: borderColor),
                ),
              ],
            ),
          ),

          if (!isMobile) const SizedBox(width: 16),
          if (isMobile) const SizedBox(height: 16),

          IconButton(
            onPressed: () => controller.removeCandidate(index, context),
            icon: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 20),
            tooltip: 'Hapus Kandidat',
          ),
        ],
      ),
    );
  }

  void _pickImage({required bool isBanner, CandidateInputData? candData}) {
    AppModal.show(
      context: context,
      alignment: Alignment.bottomCenter,
      builder: (ctx) => ImagePickerSheet(
        cameraTap: () async {
          Navigator.pop(ctx);
          var file = await StorageService.getImage(source: ImageSource.camera, context: context);
          if (file != null) {
            if (isBanner)
              controller.bannerImageFile.value = file;
            else
              candData?.imageFile.value = file;
          }
        },
        galleryTap: () async {
          Navigator.pop(ctx);
          var file = await StorageService.getImage(source: ImageSource.gallery, context: context);
          if (file != null) {
            if (isBanner)
              controller.bannerImageFile.value = file;
            else
              candData?.imageFile.value = file;
          }
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle, IconData icon, Color primaryColor, Color textMain, Color textSub) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: primaryColor, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: textMain),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11, color: textSub)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResponsiveRow({required bool isMobile, required List<Widget> children}) {
    if (isMobile) {
      final mobileChildren = children.map((child) {
        if (child is Expanded) return child.child;
        if (child is Flexible) return child.child;
        return child;
      }).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: mobileChildren);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  Widget _labelWidget(String label, Color textSub) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.0),
    );
  }

  Widget _buildTextField({
    required String name,
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    Widget? suffixIcon,
    List<String? Function(String?)>? validators,
    required Color textSub,
    required Color inputBg,
    required Color borderColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label, textSub),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 45 : null,
          child: FormBuilderTextField(
            name: name,
            controller: controller,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            decoration: _cleanInputDecoration(hint: hint, suffixIcon: suffixIcon, inputBg: inputBg, borderColor: borderColor),
            validator: FormBuilderValidators.compose(validators ?? []),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownWrapper({required String label, required Widget child, required Color textSub}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label, textSub),
        const SizedBox(height: 6),
        SizedBox(height: 45, child: child),
      ],
    );
  }

  Widget _buildDatePicker({
    required String name,
    required String label,
    required DateTime? initialValue,
    required Function(DateTime?) onChanged,
    required Color textSub,
    required Color inputBg,
    required Color borderColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label, textSub),
        const SizedBox(height: 6),
        SizedBox(
          height: 45,
          child: FormBuilderDateTimePicker(
            name: name,
            initialValue: initialValue,
            inputType: InputType.both,
            format: DateFormat("dd MMM yyyy HH:mm"),
            style: AppDecoration.inputTextStyle(context),
            decoration: _cleanInputDecoration(
              hint: 'Pilih Waktu',
              suffixIcon: Icon(Remix.calendar_event_line, size: 16, color: textSub),
              inputBg: inputBg,
              borderColor: borderColor,
            ),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  InputDecoration _cleanInputDecoration({String? hint, Widget? suffixIcon, required Color inputBg, required Color borderColor}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      filled: true,
      fillColor: inputBg,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary.withOpacity(0.5)),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.error.withOpacity(0.5)),
      ),
    );
  }
}
