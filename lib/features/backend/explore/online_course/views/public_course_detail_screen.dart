import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/course/public_course_lesson_model.dart';
import 'package:skulhub/models/marketplace/course/public_course_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/public_course_detail_controller.dart';

class PublicCourseDetailScreen extends StatefulWidget {
  final String courseId;
  const PublicCourseDetailScreen({super.key, required this.courseId});

  @override
  State<PublicCourseDetailScreen> createState() => _PublicCourseDetailScreenState();
}

class _PublicCourseDetailScreenState extends State<PublicCourseDetailScreen> with SingleTickerProviderStateMixin {
  late final PublicCourseDetailController controller;
  late final TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  final showAppBarTitle = RxBool(false);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.07);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.65);
  Color get _primaryColor => const Color(0xFF6366F1); // Modern Indigo

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });

    controller = Get.put(PublicCourseDetailController(courseId: widget.courseId), tag: widget.courseId);

    _scrollController.addListener(() {
      if (_scrollController.hasClients) {
        final shouldShow = _scrollController.offset > 180;
        if (showAppBarTitle.value != shouldShow) {
          showAppBarTitle.value = shouldShow;
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _tabController.dispose();
    Get.delete<PublicCourseDetailController>(tag: widget.courseId);
    super.dispose();
  }

  String _formatNumber(num? value) {
    if (value == null) return '0';
    return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
  }

  Future<void> _shareCourse() async {
    final c = controller.course.value;
    if (c == null) return;
    final url = '${AppHelper.getFullDomainSchema()}/explore/course?id=${widget.courseId}';
    await Share.share('Pelajari kursus "${c.title ?? 'Online Course'}" di Skulhub:\n$url');
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildAppBar(),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverToBoxAdapter(
            child: Obx(() {
              if (controller.isLoading.value) {
                return const SizedBox(height: 350, child: LoadingAnimationWidget());
              }
              final course = controller.course.value;
              if (course == null) {
                return SizedBox(
                  height: 300,
                  child: Center(
                    child: Text('Kursus tidak ditemukan.', style: TextStyle(color: _textSub)),
                  ),
                );
              }

              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1140),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isDesktop ? 32 : 16, vertical: 16),
                    child: isDesktop ? _buildDesktopUdemyLayout(course) : _buildMobileUdemyLayout(course),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _scaffoldBg.withOpacity(0.8),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => context.canPop() ? context.pop() : context.go(AppUrl.explore),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.isLoading.value) return const SizedBox.shrink();
        return AnimatedOpacity(
          opacity: showAppBarTitle.value ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: Text(
            controller.course.value?.title ?? 'KURSUS ONLINE',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );
      }),
      actions: [
        IconButton(
          onPressed: _shareCourse,
          icon: Icon(Remix.share_line, size: 20, color: _textSub),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  // ===========================================================================
  // DESKTOP UDEMY LAYOUT (2 KOLOM: KONTEN DI KIRI, FLOATING CARD DI KANAN)
  // ===========================================================================
  Widget _buildDesktopUdemyLayout(PublicCourseModel course) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sisi Kiri: Hero Info, What You'll Learn, Curriculum, Requirements
        Expanded(
          flex: 65,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCourseHeaderMeta(course),
              const SizedBox(height: 24),
              _buildWhatYouLearnCard(course),
              const SizedBox(height: 28),
              _buildSoftSegmentedTabs(),
              const SizedBox(height: 20),
              _tabController.index == 0 ? _buildCourseOverviewContent(course) : _buildCurriculumContent(),
            ],
          ),
        ),
        const SizedBox(width: 36),

        // Sisi Kanan: Floating Sticky Card Pembelian / Akses Kelas
        Expanded(
          flex: 35,
          child: _buildUdemySidebarCard(course),
        ),
      ],
    );
  }

  // ===========================================================================
  // MOBILE UDEMY LAYOUT
  // ===========================================================================
  Widget _buildMobileUdemyLayout(PublicCourseModel course) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildThumbnailPreview(course),
        const SizedBox(height: 18),
        _buildCourseHeaderMeta(course),
        const SizedBox(height: 20),
        _buildUdemyEnrollCard(course),
        const SizedBox(height: 24),
        _buildWhatYouLearnCard(course),
        const SizedBox(height: 24),
        _buildSoftSegmentedTabs(),
        const SizedBox(height: 20),
        _tabController.index == 0 ? _buildCourseOverviewContent(course) : _buildCurriculumContent(),
      ],
    );
  }

  Widget _buildCourseHeaderMeta(PublicCourseModel course) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'BESTSELLER',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFD97706), letterSpacing: 0.5),
              ),
            ),
            const SizedBox(width: 8),
            if (course.category != null)
              Text(
                course.category!.toUpperCase(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _primaryColor, letterSpacing: 0.5),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          course.title ?? 'Untitled Course',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: _textMain, height: 1.25, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          course.description ?? 'Pelajari modul terstruktur untuk mengembangkan kompetensi Anda.',
          style: TextStyle(fontSize: 13, height: 1.5, color: _textSub),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 16),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.star_fill, size: 14, color: Color(0xFFF59E0B)),
                const SizedBox(width: 4),
                Text(
                  '4.8',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _textMain),
                ),
                const SizedBox(width: 4),
                Text('(Terakreditasi)', style: TextStyle(fontSize: 11, color: _textSub)),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.user_3_line, size: 14, color: _textSub),
                const SizedBox(width: 6),
                Text('Dibuat oleh ', style: TextStyle(fontSize: 12, color: _textSub)),
                Text(
                  course.instructorName ?? 'Instruktur Skulhub',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.global_line, size: 14, color: _textSub),
                const SizedBox(width: 4),
                Text('Bahasa Indonesia', style: TextStyle(fontSize: 11, color: _textSub)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildThumbnailPreview(PublicCourseModel course) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: (course.thumbnail != null && course.thumbnail!.isNotEmpty)
                ? Image.network(course.thumbnail!, fit: BoxFit.cover)
                : Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [_primaryColor.withOpacity(0.2), _primaryColor.withOpacity(0.05)]),
                    ),
                    child: Icon(Remix.graduation_cap_line, size: 48, color: _primaryColor),
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.black.withOpacity(0.55), shape: BoxShape.circle),
            child: const Icon(Remix.play_fill, color: Colors.white, size: 28),
          ),
        ],
      ),
    );
  }

  Widget _buildWhatYouLearnCard(PublicCourseModel course) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Yang akan Anda pelajari',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
          ),
          const SizedBox(height: 14),
          _buildLearningBullet('Konsep fundamental hingga implementasi arsitektur nyata.'),
          _buildLearningBullet('Studi kasus interaktif dan penyelesaian masalah standar industri.'),
          _buildLearningBullet('Materi modul sistematis yang diperbarui berkala.'),
          _buildLearningBullet('Kuis evaluasi dan validasi pemahaman kompetensi.'),
        ],
      ),
    );
  }

  Widget _buildLearningBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Remix.check_line, size: 16, color: Color(0xFF059669)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12, height: 1.4, color: _textMain)),
          ),
        ],
      ),
    );
  }

  // TABBAR SEGMENTED HALUS TANPA HARSH BORDER
  Widget _buildSoftSegmentedTabs() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: _scaffoldBg.withOpacity(0.8),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          _buildSegmentedTabItem('Overview & Silabus', 0),
          _buildSegmentedTabItem('Materi Pelajaran', 1),
        ],
      ),
    );
  }

  Widget _buildSegmentedTabItem(String label, int index) {
    final isSelected = _tabController.index == index;
    return Expanded(
      child: InkWell(
        onTap: () {
          _tabController.animateTo(index);
          setState(() {});
        },
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? _cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))] : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? _primaryColor : _textSub,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCourseOverviewContent(PublicCourseModel course) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Deskripsi Lengkap',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
        ),
        const SizedBox(height: 8),
        Text(course.description ?? 'Belum ada deskripsi detail untuk kursus ini.', style: TextStyle(fontSize: 12, height: 1.6, color: _textSub)),
        const SizedBox(height: 24),
        Text(
          'Persyaratan',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
        ),
        const SizedBox(height: 8),
        _buildRequirementBullet('Dapat diakses oleh siapa saja tanpa prasyarat rumit.'),
        _buildRequirementBullet('Koneksi internet dan perangkat untuk menjalankan latihan.'),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildRequirementBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: _textSub, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12, color: _textSub)),
          ),
        ],
      ),
    );
  }

  Widget _buildCurriculumContent() {
    return Obx(() {
      final sections = controller.sections;
      if (sections.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 30),
          child: Center(
            child: Text('Belum ada materi pelajaran yang diunggah.', style: TextStyle(color: _textSub, fontSize: 12)),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${sections.length} Bagian • ${controller.totalLessonsCount} Pelajaran • ${controller.totalDurationFormatted}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textSub),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sections.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final sec = sections[i];
              final isExpanded = controller.expandedSections.contains(sec.id);

              return Container(
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => controller.toggleSection(sec.id),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Icon(isExpanded ? Remix.arrow_down_s_line : Remix.arrow_right_s_line, size: 18, color: _textSub),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                sec.title,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
                              ),
                            ),
                            Text(
                              '${sec.lessons.length} Pelajaran',
                              style: TextStyle(fontSize: 11, color: _textSub),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded)
                      Container(
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: _borderColor)),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: sec.lessons.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor.withOpacity(0.5)),
                          itemBuilder: (context, lIdx) {
                            final lesson = sec.lessons[lIdx];
                            return _buildLessonRow(lesson);
                          },
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 40),
        ],
      );
    });
  }

  Widget _buildLessonRow(PublicCourseLessonModel lesson) {
    IconData icon = Remix.play_circle_line;
    if (lesson.type == PublicLessonType.reading) icon = Remix.file_text_line;
    if (lesson.type == PublicLessonType.quiz) icon = Remix.question_answer_line;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 15, color: _primaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              lesson.title,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textMain),
            ),
          ),
          if (lesson.isFreePreview)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'Preview',
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF059669)),
              ),
            ),
          if (lesson.durationInSeconds != null && lesson.durationInSeconds! > 0) Text('${lesson.durationInSeconds! ~/ 60}m', style: TextStyle(fontSize: 10, color: _textSub)),
        ],
      ),
    );
  }

  Widget _buildUdemySidebarCard(PublicCourseModel course) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildThumbnailPreview(course),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPriceSection(course),
                const SizedBox(height: 18),
                _buildActionDynamicButton(),
                const SizedBox(height: 20),
                Text(
                  'Kursus ini mencakup:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _textMain),
                ),
                const SizedBox(height: 12),
                _buildBenefitItem(Remix.video_line, '${controller.totalDurationFormatted} video on-demand'),
                _buildBenefitItem(Remix.file_list_line, '${course.totalModules ?? controller.sections.length} modul terstruktur'),
                _buildBenefitItem(Remix.smartphone_line, 'Akses penuh lewat HP dan Desktop'),
                _buildBenefitItem(Remix.medal_line, 'Sertifikat kelulusan resmi'),
                _buildBenefitItem(Remix.infinity_line, 'Akses materi seumur hidup'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUdemyEnrollCard(PublicCourseModel course) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPriceSection(course),
          const SizedBox(height: 14),
          _buildActionDynamicButton(),
        ],
      ),
    );
  }

  Widget _buildPriceSection(PublicCourseModel course) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          course.isFree == true ? 'GRATIS' : 'Rp ${_formatNumber(course.price)}',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _textMain, letterSpacing: -0.5),
        ),
        if (course.isFree != true) ...[
          const SizedBox(width: 8),
          Text(
            'Akses Lengkap',
            style: TextStyle(fontSize: 11, color: _textSub),
          ),
        ],
      ],
    );
  }

  Widget _buildActionDynamicButton() {
    return Obx(() {
      final hasEnrolled = controller.hasEnrolled.value;
      final isEnrolling = controller.isEnrolling.value;

      return DynamicButton(
        onTap: isEnrolling ? null : () => controller.enrollCourse(context),
        minimumSize: const Size(double.infinity, 44),
        borderRadius: BorderRadius.circular(10),
        backgroundColor: hasEnrolled ? const Color(0xFF059669) : _primaryColor,
        hoverColor: hasEnrolled ? const Color(0xFF047857) : _primaryColor.withOpacity(0.9),
        isLoading: isEnrolling,
        builder: (isHovered) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(hasEnrolled ? Remix.play_circle_line : Remix.graduation_cap_line, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              hasEnrolled ? 'MULAI BELAJAR SEKARANG' : 'DAFTAR KURSUS INI',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildBenefitItem(IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: _textSub),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 11, color: _textSub)),
          ),
        ],
      ),
    );
  }
}
