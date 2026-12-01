import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/polling_vote_controller.dart';

class PollingVoteScreen extends StatefulWidget {
  final String pollingId;
  const PollingVoteScreen({super.key, required this.pollingId});

  @override
  State<PollingVoteScreen> createState() => _PollingVoteScreenState();
}

class _PollingVoteScreenState extends State<PollingVoteScreen> {
  late PollingVoteController controller;

  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(PollingVoteController(context: context, pollingId: widget.pollingId));
  }

  @override
  void dispose() {
    Get.delete<PollingVoteController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        title: Text(AppHelper.translate("voting_scanner"), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        elevation: 0,
        backgroundColor: _scaffoldBg,
        foregroundColor: _textMain,
        centerTitle: true,
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        final polling = controller.pollingData.value;
        if (polling == null) {
          return Center(
            child: Text(AppHelper.translate("data_not_found"), style: TextStyle(color: _textSub, fontSize: 12)),
          );
        }

        final options = polling.options ?? [];

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 32 : kSpacing,
                vertical: kSpacing,
              ),
              physics: const BouncingScrollPhysics(),
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: _buildScannerSection()),
                        const SizedBox(width: 48),
                        Expanded(flex: 4, child: _buildPaslonSection(options)),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildScannerSection(),
                        const SizedBox(height: 40),
                        _buildPaslonSection(options),
                      ],
                    ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildScannerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("voter_authentication"),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.3),
        ),
        const SizedBox(height: 6),
        Text(
          AppHelper.translate("point_qr_student_card_camera"),
          style: TextStyle(fontSize: 12, color: _textSub, height: 1.5),
        ),
        const SizedBox(height: 24),

        Container(
          height: 420,
          width: double.infinity,
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: _borderColor, width: 1.5),
            boxShadow: [if (!_isDark) BoxShadow(color: _primarySoft.withOpacity(0.08), blurRadius: 32, offset: const Offset(0, 10))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: controller.cameraController,
                onDetect: (capture) {
                  final List<Barcode> barcodes = capture.barcodes;
                  if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                    controller.processBarcode(barcodes.first.rawValue!);
                  }
                },
              ),

              Center(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white.withOpacity(0.6), width: 2),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: _primarySoft.withOpacity(0.2), blurRadius: 20, spreadRadius: 4)],
                  ),
                ),
              ),

              // OVERLAY HANDLING CACHING & PROCESSING
              Obx(() {
                if (controller.isCachingVoters.value) {
                  return Container(
                    color: Colors.black.withOpacity(0.6),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const LoadingAnimationWidget(),
                          const SizedBox(height: 16),
                          Text(
                            AppHelper.translate("preparing_voter_data"),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 1.0),
                          ),
                        ],
                      ),
                    ),
                  );
                } else if (controller.isProcessing.value) {
                  return Container(
                    color: Colors.black.withOpacity(0.5),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const LoadingAnimationWidget(),
                          const SizedBox(height: 16),
                          Text(
                            AppHelper.translate("verifying_id"),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              }),

              Positioned(
                top: 16,
                right: 16,
                child: InkWell(
                  onTap: controller.switchScannerCamera,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 20),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaslonSection(List<PollingOption> options) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("election_candidates"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
        ),
        const SizedBox(height: 6),
        Text(
          AppHelper.translate("candidate_list_reference_voting_after_scan"),
          style: TextStyle(fontSize: 12, color: _textSub, height: 1.5),
        ),
        const SizedBox(height: 20),

        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: options.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (ctx, index) {
            final opt = options[index];
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), shape: BoxShape.circle),
                    child: Text(
                      "#${index + 1}",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _primarySoft),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: ImageWidget(
                        imageUrl: opt.image,
                        width: 48,
                        height: 48,
                        borderRadius: 0,
                        bgColor: _primarySoft.withOpacity(0.05),
                        initialFontSize: 14,
                        initial: AppHelper.getInitials(opt.name),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opt.name,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textMain),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (opt.description != null && opt.description!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            opt.description!,
                            style: TextStyle(color: _textSub, fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
