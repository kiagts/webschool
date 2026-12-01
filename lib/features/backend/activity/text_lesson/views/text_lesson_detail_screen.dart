import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TextLessonDetailScreen extends StatefulWidget {
  final Activity activity;
  final VoidCallback? onCompleteLesson;

  const TextLessonDetailScreen({
    super.key,
    required this.activity,
    this.onCompleteLesson,
  });

  @override
  State<TextLessonDetailScreen> createState() => _TextLessonDetailScreenState();
}

class _TextLessonDetailScreenState extends State<TextLessonDetailScreen> with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _readingProgress = ValueNotifier<double>(0.0);

  double _fontSize = 14;
  Timer? _timer;
  int _secondsElapsed = 0;
  int _requiredSeconds = 10;
  bool _isThresholdMet = false;
  int _totalWordCount = 0;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _calculateReadingRequirements();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant TextLessonDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activity.id != widget.activity.id) {
      _secondsElapsed = 0;
      _isThresholdMet = false;
      _readingProgress.value = 0.0;
      _calculateReadingRequirements();
      _startTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimer();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _readingProgress.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _stopTimer();
    } else if (state == AppLifecycleState.resumed && !_isThresholdMet) {
      _startTimer();
    }
  }

  void _calculateReadingRequirements() {
    int words = 0;
    if (widget.activity.lessonTextContent != null) {
      for (var content in widget.activity.lessonTextContent!) {
        String textToProcess = '';
        if (content is Map) {
          textToProcess = content['content']?.toString() ?? content['text']?.toString() ?? content['datas']?.toString() ?? content.toString();
        } else {
          textToProcess = content.toString();
        }
        String cleanText = textToProcess.replaceAll(RegExp(r'<[^>]*>'), '');
        words += cleanText.split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty).length;
      }
    }
    _totalWordCount = words;
    double estimatedTotalSeconds = (words / 200) * 60;
    _requiredSeconds = (estimatedTotalSeconds * 0.5).round().clamp(10, 120);
    if (words < 50) _requiredSeconds = 5;
  }

  void _startTimer() {
    if (_isThresholdMet) return;
    _stopTimer();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _secondsElapsed++;
        if (_secondsElapsed >= _requiredSeconds) {
          _isThresholdMet = true;
          _stopTimer();
        }
      });
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    if (maxScroll > 0) {
      _readingProgress.value = (currentScroll / maxScroll).clamp(0.0, 1.0);
    }
  }

  void _handleCompletion() {
    if (!_isThresholdMet) {
      int remaining = _requiredSeconds - _secondsElapsed;
      AppSnackbar.info(
        context,
        '${AppHelper.translate("please_read_for")} $remaining ${AppHelper.translate("seconds_more")}',
      );
      return;
    }
    if (widget.onCompleteLesson != null) {
      widget.onCompleteLesson!();
    }
  }

  void _showTextSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Remix.font_size_2,
                            size: 18,
                            color: Theme.of(context).primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            AppHelper.translate("text_size"),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: _textMain,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(EvaIcons.close, size: 20, color: _textSub),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(EvaIcons.textOutline, size: 15, color: _textSub),
                      Expanded(
                        child: Slider(
                          value: _fontSize,
                          min: 12.0,
                          max: 22.0,
                          divisions: 10,
                          activeColor: Theme.of(context).primaryColor,
                          label: '${_fontSize.round()}',
                          onChanged: (val) {
                            setModalState(() => _fontSize = val);
                            setState(() => _fontSize = val);
                          },
                        ),
                      ),
                      Icon(EvaIcons.textOutline, size: 22, color: _textMain),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 36.0 : 18.0;
    final int estMinutes = (_totalWordCount / 200).ceil().clamp(1, 60);
    final double timerRatio = _requiredSeconds > 0 ? (_secondsElapsed / _requiredSeconds).clamp(0.0, 1.0) : 1.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // No AppBar or Back Button — handled seamlessly by ActivityDetailWrapper
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.fromLTRB(
              isDesktop ? 24 : 0,
              isDesktop ? 16 : 0,
              isDesktop ? 24 : 0,
              0,
            ),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              child: Stack(
                children: [
                  CustomScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            20,
                            hPadding,
                            90,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Unified Inline Controls Bar: Reading Time + Timer Chip + Font Stepper
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                alignment: WrapAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Remix.time_line,
                                        size: 14,
                                        color: _textSub,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        '$estMinutes ${AppHelper.translate("min_read")}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: _textSub,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Smart Reading Timer / Done Chip
                                      InkWell(
                                        onTap: _handleCompletion,
                                        borderRadius: BorderRadius.circular(18),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 250),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _isThresholdMet ? const Color(0xFF10B981).withOpacity(0.14) : theme.primaryColor.withOpacity(0.08),
                                            borderRadius: BorderRadius.circular(18),
                                            border: Border.all(
                                              color: _isThresholdMet ? const Color(0xFF10B981).withOpacity(0.4) : theme.primaryColor.withOpacity(0.2),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (!_isThresholdMet) ...[
                                                SizedBox(
                                                  width: 11,
                                                  height: 11,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    value: timerRatio,
                                                    color: theme.primaryColor,
                                                    backgroundColor: theme.primaryColor.withOpacity(0.2),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '${_requiredSeconds - _secondsElapsed}s',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: theme.primaryColor,
                                                  ),
                                                ),
                                              ] else ...[
                                                const Icon(
                                                  Remix.checkbox_circle_fill,
                                                  size: 13,
                                                  color: Color(0xFF10B981),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  AppHelper.translate(
                                                    "done_label",
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Color(0xFF10B981),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // Inline Font Size Stepper + Settings Trigger
                                      Container(
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            InkWell(
                                              onTap: () {
                                                if (_fontSize > 12) {
                                                  setState(
                                                    () => _fontSize -= 1,
                                                  );
                                                }
                                              },
                                              borderRadius: const BorderRadius.horizontal(
                                                left: Radius.circular(8),
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                child: Text(
                                                  'A-',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: _textSub,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Container(
                                              width: 1,
                                              height: 14,
                                              color: _borderColor,
                                            ),
                                            InkWell(
                                              onTap: () {
                                                if (_fontSize < 22) {
                                                  setState(
                                                    () => _fontSize += 1,
                                                  );
                                                }
                                              },
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                child: Text(
                                                  'A+',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: _textMain,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Container(
                                              width: 1,
                                              height: 14,
                                              color: _borderColor,
                                            ),
                                            InkWell(
                                              onTap: _showTextSettings,
                                              borderRadius: const BorderRadius.horizontal(
                                                right: Radius.circular(8),
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 4,
                                                ),
                                                child: Icon(
                                                  Remix.font_size_2,
                                                  size: 13,
                                                  color: _textSub,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Title
                              Text(
                                widget.activity.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: isDesktop ? 21 : 17.5,
                                  height: 1.3,
                                  color: _textMain,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Divider(height: 1, color: _borderColor),
                              const SizedBox(height: 18),

                              // Content List
                              if (widget.activity.lessonTextContent != null && widget.activity.lessonTextContent!.isNotEmpty)
                                ListView.separated(
                                  physics: const NeverScrollableScrollPhysics(),
                                  shrinkWrap: true,
                                  padding: EdgeInsets.zero,
                                  itemCount: widget.activity.lessonTextContent!.length,
                                  separatorBuilder: (context, index) => const SizedBox(height: 18),
                                  itemBuilder: (context, index) {
                                    return CustomContentWidget(
                                      data: widget.activity.lessonTextContent![index],
                                      fontSize: _fontSize,
                                      isTranslatable: widget.activity.isTranslatable ?? false,
                                      sourceLang: widget.activity.sourceLang ?? 'en',
                                      targetLang: widget.activity.targetLang ?? 'id',
                                    );
                                  },
                                )
                              else
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 32),
                                  child: Center(
                                    child: Text(
                                      AppHelper.translate(
                                        "no_content_available",
                                      ),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: _textSub,
                                      ),
                                    ),
                                  ),
                                ),

                              const SizedBox(height: 28),
                              Divider(height: 1, color: _borderColor),
                              const SizedBox(height: 18),

                              // Bottom Completion Action Card
                              InkWell(
                                onTap: _handleCompletion,
                                borderRadius: BorderRadius.circular(14),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _isThresholdMet ? const Color(0xFF10B981).withOpacity(0.1) : _scaffoldBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _isThresholdMet ? const Color(0xFF10B981).withOpacity(0.4) : _borderColor,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: _isThresholdMet ? const Color(0xFF10B981) : theme.primaryColor.withOpacity(0.12),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          _isThresholdMet ? Remix.check_line : Remix.time_line,
                                          size: 16,
                                          color: _isThresholdMet ? Colors.white : theme.primaryColor,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _isThresholdMet
                                                  ? AppHelper.translate(
                                                      "lesson_completed_ready",
                                                    )
                                                  : AppHelper.translate(
                                                      "keep_reading_to_complete",
                                                    ),
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: _textMain,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _isThresholdMet
                                                  ? AppHelper.translate(
                                                      "tap_to_finish_or_continue",
                                                    )
                                                  : '${AppHelper.translate("remaining_reading_time")}: ${_requiredSeconds - _secondsElapsed}s',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: _textSub,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Remix.arrow_right_s_line,
                                        size: 18,
                                        color: _isThresholdMet ? const Color(0xFF10B981) : _textSub,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _readingProgress,
                      builder: (context, progress, _) {
                        return AnimatedOpacity(
                          opacity: progress > 0.0 ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            backgroundColor: Colors.transparent,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              theme.primaryColor,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
