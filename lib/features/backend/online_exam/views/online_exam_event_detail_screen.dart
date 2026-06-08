import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';

import '../controllers/online_exam_event_detail_controller.dart';

class OnlineExamEventDetailScreen extends StatefulWidget {
  final String eventId;
  const OnlineExamEventDetailScreen({super.key, required this.eventId});

  @override
  State<OnlineExamEventDetailScreen> createState() => _OnlineExamEventDetailScreenState();
}

class _OnlineExamEventDetailScreenState extends State<OnlineExamEventDetailScreen> {
  late OnlineExamEventDetailController controller;
  final dateFormat = DateFormat('dd MMM yyyy');

  String _selectedClassId = 'all';
  String _selectedPageSize = 'A4';

  final TextEditingController _cardTitleCtrl = TextEditingController();
  final TextEditingController _cardSubtitleCtrl = TextEditingController();
  final TextEditingController _issuePlaceDateCtrl = TextEditingController();
  final TextEditingController _signerRoleCtrl = TextEditingController();
  final TextEditingController _signerNameCtrl = TextEditingController();
  final TextEditingController _signerNipCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamEventDetailController(context: context, eventId: widget.eventId));

    controller.event.listen((event) {
      if (event != null) {
        final template = event.cardTemplate ?? {};
        _cardTitleCtrl.text = template['title'] ?? 'KARTU PESERTA UJIAN ONLINE';
        _cardSubtitleCtrl.text = template['subtitle'] ?? 'TAHUN PELAJARAN ${event.academicYear}';
        _issuePlaceDateCtrl.text = template['issuePlaceDate'] ?? 'Jakarta, ${dateFormat.format(DateTime.now())}';
        _signerRoleCtrl.text = template['signerRole'] ?? 'Kepala Sekolah';
        _signerNameCtrl.text = template['signerName'] ?? 'Nama Lengkap, S.Pd';
        _signerNipCtrl.text = template['signerNip'] ?? 'NIP. -';
      }
    });
  }

  @override
  void dispose() {
    _cardTitleCtrl.dispose();
    _cardSubtitleCtrl.dispose();
    _issuePlaceDateCtrl.dispose();
    _signerRoleCtrl.dispose();
    _signerNameCtrl.dispose();
    _signerNipCtrl.dispose();
    Get.delete<OnlineExamEventDetailController>();
    super.dispose();
  }

  // ==========================================
  // BOTTOM SHEETS & DIALOGS
  // ==========================================

  void _showSubjectFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Filter Mata Pelajaran", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.pop(context),
                        child: Icon(EvaIcons.closeCircleOutline, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Obx(
                    () => ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.availableSubjects.length,
                      itemBuilder: (context, index) {
                        final subject = controller.availableSubjects[index];
                        final isSelected = controller.selectedSubjectFilter.value == subject;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                          title: Text(
                            subject,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                          ),
                          trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
                          onTap: () {
                            controller.selectSubjectFilter(subject);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEventInfoBottomSheet(BuildContext context, ExamEventModel event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(EvaIcons.infoOutline, color: Theme.of(context).primaryColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Detail Ujian Online",
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _buildInfoChip(
                      icon: EvaIcons.calendarOutline,
                      text: "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                      color: const Color(0xFF0EA5E9),
                    ),
                    _buildInfoChip(
                      icon: EvaIcons.bookOpenOutline,
                      text: 'T.A ${event.academicYear} • Sem ${event.semester}',
                      color: const Color(0xFFF59E0B),
                    ),
                    _buildInfoChip(
                      icon: EvaIcons.bookmarkOutline,
                      text: event.type.toUpperCase(),
                      color: const Color(0xFF10B981),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                Text(
                  "Deskripsi",
                  style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
                  ),
                  child: Text(
                    (event.description == null || event.description!.isEmpty) ? "Tidak ada deskripsi yang ditambahkan untuk event ujian ini." : event.description!,
                    style: TextStyle(fontSize: 13, height: 1.6, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoChip({required IconData icon, required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  void _showPrintCardsDialog(BuildContext context) {
    setState(() {
      _selectedClassId = 'all';
      _selectedPageSize = 'A4';
    });

    final sortedClasses = controller.classroomsMap.values.toList()..sort((a, b) => (a.code ?? '').toString().compareTo((b.code ?? '').toString()));

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Theme.of(context).cardColor,
          title: Row(
            children: [
              Icon(EvaIcons.printerOutline, color: Theme.of(context).primaryColor),
              const SizedBox(width: 10),
              const Text("Cetak Kartu Peserta", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1)),
                    ),
                    child: Text(
                      "Fitur ini akan menghasilkan file PDF berisi Kartu Peserta Ujian yang memuat nomor peserta, foto, dan ruang ujian. Kartu ini dapat dicetak dan dibagikan kepada peserta.",
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Pilih Kelas", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedClassId,
                              isExpanded: true,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 13),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.all(10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: 'all',
                                  child: Text("Semua Kelas", style: TextStyle(fontSize: 13)),
                                ),
                                ...sortedClasses
                                    .map(
                                      (c) => DropdownMenuItem(
                                        value: c.id,
                                        child: Text(c.name ?? 'Unknown Class', style: const TextStyle(fontSize: 13)),
                                      ),
                                    )
                                    .toList(),
                              ],
                              onChanged: (value) => setState(() => _selectedClassId = value!),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Ukuran Kertas", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedPageSize,
                              isExpanded: true,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 13),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.all(10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'A4',
                                  child: Text("A4", style: TextStyle(fontSize: 13)),
                                ),
                                DropdownMenuItem(
                                  value: 'Legal',
                                  child: Text("Legal", style: TextStyle(fontSize: 13)),
                                ),
                              ],
                              onChanged: (value) => setState(() => _selectedPageSize = value!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.5)),
                  ),
                  Text(
                    "Sesuaikan Teks Kartu (Opsional)",
                    style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                  ),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Judul Kartu", _cardTitleCtrl, "Contoh: KARTU PESERTA UJIAN"),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Sub-Judul / Tahun", _cardSubtitleCtrl, "Contoh: TAHUN PELAJARAN 2023/2024"),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Tempat & Tanggal Terbit", _issuePlaceDateCtrl, "Contoh: Bali, 02 Mei 2024"),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildDialogTextField("Jabatan Penandatangan", _signerRoleCtrl, "Contoh: Kepala Sekolah")),
                      const SizedBox(width: 12),
                      Expanded(child: _buildDialogTextField("Nama Penandatangan", _signerNameCtrl, "Contoh: Ali, S.Pd")),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildDialogTextField("NIP Penandatangan", _signerNipCtrl, "Contoh: NIP. 19800000000"),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Batal", style: TextStyle(color: Theme.of(context).disabledColor)),
            ),
            FilledButton.icon(
              onPressed: () => _onPrintSubmit(context),
              style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              icon: const Icon(EvaIcons.printerOutline, size: 18),
              label: const Text("Simpan & Cetak", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDialogTextField(String label, TextEditingController controller, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            isDense: true,
          ),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  void _onPrintSubmit(BuildContext context) {
    Navigator.pop(context);
    final templateData = {
      'title': _cardTitleCtrl.text.trim(),
      'subtitle': _cardSubtitleCtrl.text.trim(),
      'issuePlaceDate': _issuePlaceDateCtrl.text.trim(),
      'signerRole': _signerRoleCtrl.text.trim(),
      'signerName': _signerNameCtrl.text.trim(),
      'signerNip': _signerNipCtrl.text.trim(),
    };
    final pageFormat = _selectedPageSize == 'Legal' ? PdfPageFormat.legal : PdfPageFormat.a4;
    controller.saveTemplateAndPrint(
      context,
      classId: _selectedClassId == 'all' ? 'all' : _selectedClassId,
      pageFormat: pageFormat,
      templateData: templateData,
    );
  }

  // ==========================================
  // UI BUILDER
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.event.value == null) return const Center(child: Text("Event tidak ditemukan"));

        final event = controller.event.value!;

        return DefaultTabController(
          length: 3,
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverAppBar(
                  pinned: true,
                  floating: false,
                  backgroundColor: Theme.of(context).cardColor,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  title: innerBoxIsScrolled ? Text(event.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)) : const Text("Detail Ujian", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  actions: [
                    Obx(() {
                      final hasFilter = controller.selectedSubjectFilter.value != 'Semua Mata Pelajaran';
                      final userRole = controller.userController.userData.value?.role;
                      final isAdmin = userRole == 'admin';

                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            controller.isExporting.value || controller.isPrinting.value
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                                  )
                                : PopupMenuButton<String>(
                                    icon: Icon(EvaIcons.moreVerticalOutline, color: Theme.of(context).colorScheme.onSurface),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    color: Theme.of(context).cardColor,
                                    onSelected: (value) {
                                      if (value == 'filter') {
                                        _showSubjectFilterBottomSheet(context);
                                      } else if (value == 'detail') {
                                        _showEventInfoBottomSheet(context, event);
                                      } else if (value == 'print') {
                                        _showPrintCardsDialog(context);
                                      } else if (value == 'export') {
                                        controller.exportAllResultsToExcel(context);
                                      } else if (value == 'print_detail_pdf') {
                                        controller.printDetailedReportPdf(context);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      PopupMenuItem(
                                        value: 'filter',
                                        child: Row(
                                          children: [
                                            Icon(EvaIcons.funnelOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                            const SizedBox(width: 12),
                                            const Text("Filter Mata Pelajaran", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'detail',
                                        child: Row(
                                          children: [
                                            Icon(EvaIcons.infoOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                            const SizedBox(width: 12),
                                            const Text("Detail Ujian Online", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                          ],
                                        ),
                                      ),
                                      if (isAdmin) ...[
                                        PopupMenuItem(
                                          value: 'print',
                                          child: Row(
                                            children: [
                                              Icon(EvaIcons.printerOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                              const SizedBox(width: 12),
                                              const Text("Cetak Kartu Peserta", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'export',
                                          child: Row(
                                            children: [
                                              Icon(EvaIcons.downloadOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                              const SizedBox(width: 12),
                                              const Text("Rekap Semua Nilai", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'print_detail_pdf',
                                          child: Row(
                                            children: [
                                              Icon(EvaIcons.bookOpenOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                              const SizedBox(width: 12),
                                              const Text("Laporan Detail (PDF)", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                            if (hasFilter && !controller.isExporting.value)
                              Positioned(
                                top: 12,
                                right: 12,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).primaryColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Theme.of(context).cardColor, width: 2),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),

                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.transparent,
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                    child: Text(
                      event.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.3),
                    ),
                  ),
                ),

                SliverAppBar(
                  pinned: true,
                  primary: false,
                  toolbarHeight: 0,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  backgroundColor: Theme.of(context).cardColor,
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(50),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1))),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TabBar(
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          dividerColor: Colors.transparent,
                          indicatorSize: TabBarIndicatorSize.label,
                          indicatorWeight: 3,
                          indicatorColor: Theme.of(context).primaryColor,
                          labelColor: Theme.of(context).primaryColor,
                          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          unselectedLabelColor: Theme.of(context).disabledColor,
                          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          tabs: const [
                            Tab(text: "Ujian Hari Ini"),
                            Tab(text: "Akan Datang"),
                            Tab(text: "Selesai"),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ];
            },

            body: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _ExamTabContent(exams: controller.activeExams, controller: controller, emptyMsg: "Tidak ada ujian yang aktif hari ini."),
                _ExamTabContent(exams: controller.upcomingExams, controller: controller, emptyMsg: "Tidak ada ujian yang akan datang."),
                _ExamTabContent(exams: controller.completedExams, controller: controller, emptyMsg: "Tidak ada riwayat ujian."),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _ExamTabContent extends StatefulWidget {
  final List<OnlineExamModel> exams;
  final OnlineExamEventDetailController controller;
  final String emptyMsg;

  const _ExamTabContent({required this.exams, required this.controller, required this.emptyMsg});

  @override
  State<_ExamTabContent> createState() => _ExamTabContentState();
}

class _ExamTabContentState extends State<_ExamTabContent> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (widget.exams.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Theme.of(context).disabledColor.withOpacity(0.05), shape: BoxShape.circle),
              child: Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(
              widget.emptyMsg,
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 15, fontWeight: FontWeight.w500),
            ),
          ],
        ).animate().fade().scale(curve: Curves.easeOutBack),
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView.separated(
          padding: EdgeInsets.fromLTRB(kSpacing, 16, kSpacing, ResponsiveBuilder.isDesktop(context) ? kSpacing : 100),
          physics: const BouncingScrollPhysics(),
          itemCount: widget.exams.length,
          separatorBuilder: (_, __) => const SizedBox(height: 16),
          itemBuilder: (context, index) => _buildModernTimelineCard(context, widget.exams[index], index),
        ),
      ),
    );
  }

  Widget _buildModernTimelineCard(BuildContext context, OnlineExamModel exam, int index) {
    final relevantClassIds = widget.controller.getRelevantClassIds(exam);
    final subjectName = widget.controller.getSubjectName(exam.subjectId);
    final onSurfaceColor = Theme.of(context).colorScheme.onSurface;

    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');
    final timeFormat = DateFormat('HH:mm');

    DateTime? earliestStart;
    DateTime? latestEnd;
    for (var classId in relevantClassIds) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) earliestStart = schedule.start;
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) latestEnd = schedule.end;
      }
    }

    earliestStart ??= DateTime.now();
    latestEnd ??= earliestStart.add(Duration(minutes: exam.durationMinutes));

    final List<Color> softAccents = [
      const Color(0xFF6366F1),
      const Color(0xFF10B981),
      const Color(0xFFF43F5E),
      const Color(0xFFF59E0B),
      const Color(0xFF0EA5E9),
    ];
    final accentColor = softAccents[index % softAccents.length];
    final softBgColor = accentColor.withOpacity(0.1);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            hoverColor: accentColor.withOpacity(0.02),
            onTap: () {
              context.push('${AppUrl.onlineExamEvent}/${widget.controller.eventId}/exam-details/${exam.id}');
            },
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 90,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withOpacity(0.04),
                      border: Border(right: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08))),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          monthFormat.format(earliestStart).toUpperCase(),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: accentColor, letterSpacing: 1),
                        ),
                        Text(
                          dayFormat.format(earliestStart),
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: accentColor, height: 1.1),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeFormat.format(earliestStart),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: accentColor),
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Icon(EvaIcons.arrowDownwardOutline, size: 16, color: onSurfaceColor.withOpacity(0.2)),
                        ),

                        Text(
                          monthFormat.format(latestEnd).toUpperCase(),
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.redAccent, letterSpacing: 1),
                        ),
                        Text(
                          dayFormat.format(latestEnd),
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.redAccent, height: 1.1),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeFormat.format(latestEnd),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.redAccent),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: softBgColor, borderRadius: BorderRadius.circular(6)),
                            child: Text(
                              subjectName,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: accentColor, letterSpacing: 0.5),
                            ),
                          ),
                          const SizedBox(height: 8),

                          Text(
                            exam.title,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 12),

                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.inboxOutline, size: 14, color: onSurfaceColor.withOpacity(0.4)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  widget.controller.getClassNames(relevantClassIds),
                                  style: TextStyle(fontSize: 12, color: onSurfaceColor.withOpacity(0.6), fontWeight: FontWeight.w500),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.fileTextOutline, size: 14, color: onSurfaceColor.withOpacity(0.4)),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.numberOfQuestions ?? exam.questions?.length ?? 0} Soal",
                                style: TextStyle(fontSize: 12, color: onSurfaceColor.withOpacity(0.6), fontWeight: FontWeight.w500),
                              ),

                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: Text("•", style: TextStyle(fontSize: 12, color: onSurfaceColor.withOpacity(0.3))),
                              ),

                              Icon(EvaIcons.clockOutline, size: 14, color: onSurfaceColor.withOpacity(0.4)),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.durationMinutes} Menit",
                                style: TextStyle(fontSize: 12, color: onSurfaceColor.withOpacity(0.6), fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (!ResponsiveBuilder.isMobile(context))
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            height: 36,
                            width: 36,
                            decoration: BoxDecoration(color: softBgColor, shape: BoxShape.circle),
                            child: Icon(EvaIcons.arrowForwardOutline, color: accentColor, size: 18),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).animate().fade(duration: 400.ms, delay: (index * 50).ms).slideY(begin: 0.05, duration: 400.ms, curve: Curves.easeOutQuart);
  }
}
