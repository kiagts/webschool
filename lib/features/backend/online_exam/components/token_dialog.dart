import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/exam_monitor_controller.dart';

class TokenDialog {
  static void show(BuildContext context, OnlineExamModel exam, ExamMonitorController controller) {
    final theme = Theme.of(context);
    bool showTokenText = false;
    final bool canPrint = controller.canPrintToken();

    final ScreenshotController startScreenshotController = ScreenshotController();
    final ScreenshotController endScreenshotController = ScreenshotController();

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          backgroundColor: theme.scaffoldBackgroundColor,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: StatefulBuilder(
              builder: (context, setState) {
                return DefaultTabController(
                  length: 2,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(color: theme.colorScheme.primary.withOpacity(0.08), shape: BoxShape.circle),
                                  child: Icon(Icons.key, color: theme.colorScheme.primary, size: 18),
                                ),
                                const SizedBox(width: 12),
                                Text(AppHelper.translate("exam_token"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                              ],
                            ),
                            Row(
                              children: [
                                if (canPrint)
                                  Tooltip(
                                    message: "Print Tokens (A4)",
                                    child: IconButton(
                                      icon: Icon(EvaIcons.printerOutline, color: theme.colorScheme.primary, size: 20),
                                      onPressed: () => controller.printTokensPdf(context),
                                    ),
                                  ),
                                IconButton(
                                  icon: const Icon(EvaIcons.close, color: Colors.grey, size: 20),
                                  onPressed: () => Navigator.of(dialogContext).pop(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      TabBar(
                        dividerColor: theme.dividerColor.withOpacity(0.05),
                        labelColor: theme.colorScheme.primary,
                        unselectedLabelColor: theme.disabledColor,
                        indicatorColor: theme.colorScheme.primary,
                        indicatorWeight: 2.5,
                        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        tabs: [
                          Tab(text: AppHelper.translate("start_token")),
                          Tab(text: AppHelper.translate("end_token")),
                        ],
                      ),
                      SizedBox(
                        height: 400,
                        child: TabBarView(
                          physics: NeverScrollableScrollPhysics(),
                          children: [
                            _buildTokenTabContent(exam.startToken, showTokenText, (val) => setState(() => showTokenText = val), startScreenshotController, theme),
                            _buildTokenTabContent(exam.endToken, showTokenText, (val) => setState(() => showTokenText = val), endScreenshotController, theme),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  static Widget _buildTokenTabContent(String? token, bool showText, ValueChanged<bool> onToggleText, ScreenshotController screenshotController, ThemeData theme) {
    if (token == null || token.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: theme.disabledColor.withOpacity(0.04), shape: BoxShape.circle),
              child: Icon(EvaIcons.slashOutline, size: 38, color: theme.disabledColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("token_not_set"),
              style: TextStyle(color: theme.disabledColor, fontWeight: FontWeight.w500, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(showText ? "Teks Terlihat" : "Teks Tersembunyi", style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text(showText ? "Siswa dapat melihat karakter token" : "Hanya via scan QR Code", style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                    ],
                  ),
                ),
                Switch(value: showText, onChanged: onToggleText, activeColor: Colors.white, activeTrackColor: const Color(0xFF10B981)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Screenshot(
            controller: screenshotController,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 8))],
              ),
              child: QrImageView(data: token, version: QrVersions.auto, size: 180, backgroundColor: Colors.white),
            ),
          ),
          const SizedBox(height: 20),
          if (showText)
            Text(
              token,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 3.0, color: Colors.black87),
            )
          else
            const Text(
              "••••••",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 6.0, color: Colors.grey),
            ),
        ],
      ),
    );
  }
}
