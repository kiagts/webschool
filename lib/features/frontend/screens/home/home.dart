import 'package:animated_flip_counter/animated_flip_counter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/components/article_news_component.dart';
import 'package:skulhub/features/frontend/text_style.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../components/feature_component.dart';
import '../../constants.dart';
import 'components/jumbotron.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ValueNotifier<bool> _featureBlockVisible = ValueNotifier<bool>(false);
  final totalStudents = RxInt(0);
  final totalTeachers = RxInt(0);
  final totalClassrooms = RxInt(0);
  final dbRefs = Get.find<FirestoreReferences>();
  final institutionSettingController = Get.find<InstitutionSettingController>();

  // Ensure we match the user's primary color exactly
  final Color brandColor = const Color(0XFF063c6b);

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    await Future.wait([
      fetchTotalClassrooms(),
      fetchTotalStudents(),
      fetchTotalTeachers(),
    ]);
  }

  Future<void> fetchTotalStudents() async {
    final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
    try {
      final snapshot = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).get();
      totalStudents.value = snapshot.docs.length;
    } catch (e) {
      debugPrint('Error fetching total students: $e');
      totalStudents.value = 0;
    }
  }

  Future<void> fetchTotalTeachers() async {
    try {
      final snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      totalTeachers.value = snapshot.docs.length;
    } catch (e) {
      debugPrint('Error fetching total teachers: $e');
      totalTeachers.value = 0;
    }
  }

  Future<void> fetchTotalClassrooms() async {
    final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
    try {
      final snapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: runningYear).get();
      totalClassrooms.value = snapshot.docs.length;
    } catch (e) {
      debugPrint('Error fetching total classrooms: $e');
      totalClassrooms.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Obx(
      () {
        if (schoolSettingController.homePageSettings.value == null) {
          return SizedBox(
            height: MediaQuery.of(context).size.height - 200,
            child: const LoadingAnimationWidget(),
          );
        }

        final settings = schoolSettingController.homePageSettings.value!;

        return SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 20),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? desktopContentPadding : kSpacing,
                ),
                child: Jumbotron(
                  bannerTitle: settings['banner_title'] ?? 'Media Sekolah',
                  bannerSubtitle: settings['banner_subtitle'] ?? AppHelper.translate("digitalize_your_school"),
                  bannerSubtitle2: settings['banner_subtitle2'] ?? 'for Modernization',
                  bannerImageUrl: settings['banner_image'] ?? '',
                ),
              ),

              const SizedBox(height: 40),

              // --- 2. STATISTICS SECTION (Dynamic Layout) ---
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? desktopContentPadding : kSpacing,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Calculate precise width to fill space without gaps
                    // On Desktop: 3 cards with spacing. On Mobile: 1 card full width.

                    final double totalWidth = constraints.maxWidth;
                    final int columns = isDesktop ? 3 : 1;
                    final double spacing = 24.0;

                    // Logic: (Total Width - (Total Gap Space)) / Number of Cards
                    final double cardWidth = (totalWidth - (spacing * (columns - 1))) / columns;

                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        _buildColorfulStatCard(
                          value: totalTeachers,
                          labelKey: 'active_teachers',
                          width: cardWidth,
                          icon: Icons.supervisor_account_outlined,
                          // HARMONY: Monochromatic Blue (Brand Color)
                          gradientColors: [brandColor, brandColor.withOpacity(0.8)],
                          shadowColor: brandColor.withOpacity(0.3),
                        ),

                        _buildColorfulStatCard(
                          value: totalStudents,
                          labelKey: 'enrolled_students',
                          width: cardWidth,
                          icon: Icons.school_outlined,
                          // HARMONY: Teal/Cyan (Fresh, Professional, matches Navy well)
                          gradientColors: [
                            const Color(0xFF00695C), // Deep Teal
                            const Color(0xFF26A69A), // Light Teal
                          ],
                          shadowColor: const Color(0xFF00695C).withOpacity(0.3),
                        ),

                        _buildColorfulStatCard(
                          value: totalClassrooms,
                          labelKey: 'active_classes',
                          width: cardWidth,
                          icon: Icons.meeting_room_outlined,
                          // HARMONY: Amber/Gold (Complementary Accent to Navy)
                          gradientColors: [
                            const Color(0xFFF57F17), // Dark Amber
                            const Color(0xFFFFB300), // Amber
                          ],
                          shadowColor: const Color(0xFFF57F17).withOpacity(0.3),
                        ),
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 60),

              // --- 3. FEATURES SECTION ---
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? desktopContentPadding : kSpacing,
                ),
                child: Column(
                  children: [
                    VisibilityDetector(
                      key: const Key('feature_block'),
                      onVisibilityChanged: (visibilityInfo) {
                        if (visibilityInfo.visibleFraction > 0.1 && !_featureBlockVisible.value) {
                          _featureBlockVisible.value = true;
                        }
                      },
                      child: ValueListenableBuilder(
                        valueListenable: _featureBlockVisible,
                        builder: (context, visible, child) {
                          final sections = settings['sections'] as List<dynamic>?;
                          final featureBlocks = sections != null
                              ? sections.map((section) => FeatureBlockModel.fromMap(section as Map<String, dynamic>)).toList()
                              : [
                                  FeatureBlockModel(
                                    id: '1',
                                    blocks: [
                                      BlockItem(id: '1', title: 'Hardware . Software . We Care', description: AppHelper.translate("comprehensive_solutions_modern_edu"), image: ''),
                                      BlockItem(id: '2', title: 'Interactive Learning', description: AppHelper.translate("engage_students_digital_tools"), image: ''),
                                      BlockItem(id: '3', title: AppHelper.translate("ai_powered"), description: 'Smart analytics for better growth.', image: ''),
                                    ],
                                  ),
                                ];

                          return FeatureComponent(
                            isVisible: visible,
                            featureBlocks: featureBlocks,
                            key: Key(visible.toString()),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              ArticleNewsComponent(),

              const SizedBox(height: 100),
            ],
          ),
        );
      },
    );
  }

  Widget _buildColorfulStatCard({
    required RxInt value,
    required String labelKey,
    required double width,
    required IconData icon,
    required List<Color> gradientColors,
    required Color shadowColor,
  }) {
    return Container(
      width: width, // Dynamically calculated width
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // Icon Box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),

          // Text Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Obx(
                  () => AnimatedFlipCounter(
                    duration: const Duration(seconds: 2),
                    value: value.value,
                    fractionDigits: 0,
                    prefix: "+",
                    textStyle: const TextStyle(
                      fontSize: 28, // Compact but legible
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.0,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate(labelKey).toTitleCase(),
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
