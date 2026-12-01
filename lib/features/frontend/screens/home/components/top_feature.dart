import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../../constants.dart';
import '../../../text_style.dart';
import '../../../widget/underline.dart';

class TopFeature extends StatefulWidget {
  const TopFeature({super.key});

  @override
  State<TopFeature> createState() => _TopFeatureState();
}

class _TopFeatureState extends State<TopFeature> with SingleTickerProviderStateMixin {
  List features = [
    [Remix.global_line, 'public_website'],
    [Remix.school_line, 'academic_management'],
    [Remix.calendar_todo_line, 'school_calendar'],
    [Remix.fingerprint_2_line, 'biometric_attendance'],
    [Remix.slideshow_2_line, 'online_course'],
    [Remix.lightbulb_line, 'quiz_exam'],
    [Remix.file_edit_line, 'student_assignment'],
    [Remix.chat_3_line, 'chat_module'],
    [Remix.android_line, 'ai_assistant'],
    [Remix.calendar_check_line, 'attendance_management'],
    [Remix.refund_line, 'fees_management'],
    [Remix.megaphone_line, 'announcement'],
    [Remix.line_chart_line, 'student_performance'],
    [Remix.calendar_event_line, 'event_management'],
    [Remix.time_line, 'timetable'],
    [Remix.book_2_line, 'library_management'],
    [Remix.live_line, 'live_meeting_module'],
    [Remix.file_chart_line, 'interactive_report'],
  ];

  final ValueNotifier<bool> visibility = ValueNotifier<bool>(false);
  bool showAllFeatures = false;

  void setVisibility() {
    Future.delayed(const Duration(milliseconds: 300)).then((_) {
      visibility.value = true;
    });
  }

  @override
  void initState() {
    super.initState();
    setVisibility();
  }

  @override
  Widget build(BuildContext context) {
    List visibleFeatures = showAllFeatures ? features : features.take(6).toList();
    // Split the translated "main_feature" string by space
    final mainFeatureText = AppHelper.translate('main_feature').split(' ');
    final firstWord = mainFeatureText.isNotEmpty ? mainFeatureText[0] : 'Feature';
    final secondWord = mainFeatureText.length > 1 ? mainFeatureText[1] : 'Main';

    return ValueListenableBuilder(
      valueListenable: visibility,
      builder: (context, isVisible, child) {
        return Column(
          children: [
            AnimatedOpacity(
              duration: const Duration(milliseconds: 500),
              opacity: isVisible ? 1.0 : 0.0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 500),
                offset: isVisible ? Offset(0, 0) : Offset(0, 0.2),
                child: Center(
                  child: Column(
                    children: [
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: firstWord, // First part of "Main Feature"
                              style: bodyBold(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 32,
                                color: kTextColor,
                              ),
                            ),
                            TextSpan(
                              text: ' $secondWord', // Second part with a space
                              style: bodyBold(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 32,
                                color: kPrimaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      CustomPaint(size: Size(120, isVisible ? 4 : 0), painter: DoubleCurvedTaperedUnderlinePainter(kPrimaryColor)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 40),

            /// Animated Expansion for Features
            AnimatedSize(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
              child: StaggeredGrid.count(
                crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 6 : (ResponsiveBuilder.isMobile(context) ? 2 : 3),
                mainAxisSpacing: 15,
                crossAxisSpacing: 15,
                children: [
                  for (int i = 0; i < visibleFeatures.length; i++)
                    AnimatedOpacity(
                      duration: Duration(milliseconds: 300 + (i * 50)),
                      opacity: isVisible ? 1.0 : 0.0,
                      child: AnimatedSlide(
                        duration: Duration(milliseconds: 300 + (i * 50)),
                        offset: isVisible ? Offset(0, 0) : Offset(0, 0.1),
                        child: Container(
                          padding: const EdgeInsets.all(15),
                          height: 150,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: Colors.white,
                            border: Border.all(color: Colors.grey.shade300),
                            boxShadow: [
                              BoxShadow(offset: Offset(0, 1), blurRadius: 6, spreadRadius: 2, color: Colors.grey.shade300),
                              BoxShadow(offset: Offset(0, 5), blurRadius: 15, spreadRadius: 2, color: Colors.grey.shade300),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(visibleFeatures[i][0], color: kPrimaryColor, size: 38),
                              const SizedBox(height: 10),
                              Text(
                                AppHelper.translate(visibleFeatures[i][1]), // Translate feature name
                                style: body(color: kPrimaryColor, fontSize: 15),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 40),

            /// View More / View Less Button with Animation
            InkWell(
              onTap: () => setState(() => showAllFeatures = !showAllFeatures),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: kPrimaryColor,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.3), blurRadius: 6, offset: Offset(0, 4))],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppHelper.translate(showAllFeatures ? 'view_less' : 'view_more'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.normal),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      duration: const Duration(milliseconds: 300),
                      turns: showAllFeatures ? 0.5 : 0,
                      child: const Icon(
                        Icons.expand_more,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
