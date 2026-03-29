import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart'; // Tambahkan untuk PdfPageFormat
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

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

  // Variabel state untuk dialog print & template
  String _selectedClassId = 'all';
  String _selectedPageSize = 'A4';

  // Controller untuk Template Dinamis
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

    // Inisialisasi controller teks dengan data dari Event (Database)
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

  void _showSubjectFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
                      const Text("Filter Subjects", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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

  // DIALOG PRINT DENGAN FITUR TEMPLATE DINAMIS
  void _showPrintCardsDialog(BuildContext context) {
    setState(() {
      _selectedClassId = 'all';
      _selectedPageSize = 'A4';
    });

    // Mengurutkan class berdasarkan code
    final sortedClasses = controller.classroomsMap.values.toList()..sort((a, b) => (a.code ?? '').toString().compareTo((b.code ?? '').toString()));

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text("Print & Template Settings", style: TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 500, // Diperlebar sedikit untuk form
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- SETTING PRINT UTAMA ---
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Target Class", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
                                  child: Text("All Classes", style: TextStyle(fontSize: 13)),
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
                            const Text("Page Size", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
                    child: Divider(
                      color: Theme.of(context).dividerColor,
                    ),
                  ),

                  // --- SETTING TEMPLATE KARTU ---
                  const Text(
                    "Card Template Customization",
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                  ),
                  const SizedBox(height: 12),

                  _buildDialogTextField("Card Title", _cardTitleCtrl, "e.g., KARTU PESERTA UJIAN"),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Subtitle / Year", _cardSubtitleCtrl, "e.g., TAHUN PELAJARAN 2023/2024"),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Place & Date of Issue", _issuePlaceDateCtrl, "e.g., Bali, 02 Mei 2024"),

                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildDialogTextField("Signer Role", _signerRoleCtrl, "e.g., Kepala Sekolah")),
                      const SizedBox(width: 12),
                      Expanded(child: _buildDialogTextField("Signer Name", _signerNameCtrl, "e.g., Ali, S.Pd")),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Signer NIP", _signerNipCtrl, "e.g., NIP. 19800000000"),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel", style: TextStyle(color: Theme.of(context).disabledColor)),
            ),
            FilledButton.icon(
              onPressed: () => _onPrintSubmit(context),
              style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              icon: const Icon(EvaIcons.printerOutline, size: 18),
              label: const Text("Save Template & Print", style: TextStyle(fontWeight: FontWeight.bold)),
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
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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

    // 1. Kumpulkan Data Template
    final templateData = {
      'title': _cardTitleCtrl.text.trim(),
      'subtitle': _cardSubtitleCtrl.text.trim(),
      'issuePlaceDate': _issuePlaceDateCtrl.text.trim(),
      'signerRole': _signerRoleCtrl.text.trim(),
      'signerName': _signerNameCtrl.text.trim(),
      'signerNip': _signerNipCtrl.text.trim(),
    };

    final pageFormat = _selectedPageSize == 'Legal' ? PdfPageFormat.legal : PdfPageFormat.a4;

    // 2. Lempar ke controller untuk disimpan ke DB dan dicetak
    controller.saveTemplateAndPrint(
      context,
      classId: _selectedClassId == 'all' ? 'all' : _selectedClassId,
      pageFormat: pageFormat,
      templateData: templateData,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 70,
          title: Obx(() {
            final event = controller.event.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event?.title ?? "Event Details", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                if (event != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                    style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.normal),
                  ),
                ],
              ],
            );
          }),
          actions: [
            Obx(() {
              final userRole = controller.userController.userData.value?.role;
              if (userRole == 'admin' || userRole == 'adminDepartment') {
                return Padding(
                  padding: const EdgeInsets.only(right: 4.0),
                  child: controller.isPrinting.value
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14.0),
                            child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(EvaIcons.printerOutline),
                          tooltip: "Print Exam Cards",
                          onPressed: () => _showPrintCardsDialog(context),
                        ),
                );
              }
              return const SizedBox.shrink();
            }),
            Obx(() {
              final hasFilter = controller.selectedSubjectFilter.value != 'All Subjects';
              return Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: Center(
                  child: Stack(
                    children: [
                      IconButton(
                        icon: const Icon(EvaIcons.funnelOutline),
                        tooltip: "Filter Subjects",
                        onPressed: () => _showSubjectFilterBottomSheet(context),
                      ),
                      if (hasFilter)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(50),
            child: Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Align(
                  alignment: isDesktop ? Alignment.centerLeft : Alignment.center,
                  child: TabBar(
                    isScrollable: isDesktop,
                    tabAlignment: isDesktop ? TabAlignment.start : TabAlignment.fill,
                    dividerColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    overlayColor: WidgetStateProperty.all(Colors.transparent),
                    indicatorSize: TabBarIndicatorSize.label,
                    indicatorWeight: 2,
                    indicatorColor: Theme.of(context).primaryColor,
                    labelColor: Theme.of(context).primaryColor,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    unselectedLabelColor: Theme.of(context).disabledColor,
                    unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
                    tabs: const [
                      Tab(text: "Today"),
                      Tab(text: "Upcoming"),
                      Tab(text: "Completed"),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        body: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: LoadingAnimationWidget());
          }

          if (controller.event.value == null) {
            return const Center(child: Text("Event not found"));
          }

          return TabBarView(
            physics: const BouncingScrollPhysics(),
            children: [
              _ExamTabContent(exams: controller.activeExams, controller: controller, emptyMsg: "No active exams today."),
              _ExamTabContent(exams: controller.upcomingExams, controller: controller, emptyMsg: "No upcoming exams."),
              _ExamTabContent(exams: controller.completedExams, controller: controller, emptyMsg: "No completed exams."),
            ],
          );
        }),
      ),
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
              decoration: BoxDecoration(
                color: Theme.of(context).disabledColor.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(widget.emptyMsg, style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 15)),
          ],
        ).animate().fade().scale(curve: Curves.easeOutBack),
      );
    }

    Widget content;

    if (ResponsiveBuilder.isMobile(context)) {
      content = ListView.separated(
        padding: const EdgeInsets.all(kSpacing),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        itemCount: widget.exams.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) => _buildModernCard(context, widget.exams[index], index),
      );
    } else {
      content = MasonryGridView.builder(
        padding: const EdgeInsets.all(20),
        gridDelegate: const SliverSimpleGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 400,
        ),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        itemCount: widget.exams.length,
        itemBuilder: (context, index) => _buildModernCard(context, widget.exams[index], index),
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: content,
      ),
    );
  }

  Widget _buildModernCard(BuildContext context, OnlineExamModel exam, int index) {
    final relevantClassIds = widget.controller.getRelevantClassIds(exam);
    final subjectName = widget.controller.getSubjectName(exam.subjectId);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final List<Color> softAccents = [
      const Color(0xFF42A5F5), // Soft Blue
      const Color(0xFFAB47BC), // Soft Purple
      const Color(0xFF26A69A), // Soft Teal
      const Color(0xFFFFA726), // Soft Orange
      const Color(0xFFEC407A), // Soft Pink
    ];

    final accentColor = softAccents[index % softAccents.length];
    final softBgColor = accentColor.withOpacity(isDark ? 0.15 : 0.08);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accentColor.withOpacity(0.15), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: softBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    subjectName,
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(EvaIcons.clockOutline, size: 14, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(
                      "${exam.durationMinutes}m",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 16),

            Hero(
              tag: 'exam-title-${exam.id}',
              flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) {
                return DefaultTextStyle(
                  style: DefaultTextStyle.of(toHeroContext).style,
                  child: toHeroContext.widget,
                );
              },
              child: Text(
                exam.title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.3),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(EvaIcons.peopleOutline, size: 16, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.controller.getClassNames(relevantClassIds),
                    style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, height: 1.4),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Questions",
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${exam.numberOfQuestions ?? exam.questions?.length ?? 0}",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),

                FilledButton.icon(
                  onPressed: () {
                    context.push('${AppUrl.onlineExamEvent}/${widget.controller.eventId}/exam-details/${exam.id}');
                  },
                  style:
                      FilledButton.styleFrom(
                        backgroundColor: softBgColor,
                        foregroundColor: accentColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        elevation: 0,
                      ).copyWith(
                        overlayColor: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.pressed)) return accentColor.withOpacity(0.2);
                          return null;
                        }),
                      ),
                  icon: const Icon(EvaIcons.arrowForwardOutline, size: 18),
                  label: const Text(
                    "Details",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fade(duration: 400.ms, delay: (index * 50).ms).slideY(begin: 0.05, duration: 400.ms, curve: Curves.easeOutQuart);
  }
}
