import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Komponen modular Multi-Foto untuk Master Barang & Bukti Arsip Transaksi SARPRAS.
/// Mendukung multi-foto dari Kamera & Galeri (lintas Web & Mobile) tanpa `setState`.
class FacilityMultiPhotoPicker extends StatelessWidget {
  final ValueNotifier<List<String>> existingUrlsVN;
  final ValueNotifier<List<XFile>> pickedFilesVN;
  final int maxPhotos;
  final String title;
  final String? subtitle;
  final Color accentColor;
  final bool showPrimaryBadge;

  const FacilityMultiPhotoPicker({
    super.key,
    required this.existingUrlsVN,
    required this.pickedFilesVN,
    this.maxPhotos = 5,
    required this.title,
    this.subtitle,
    this.accentColor = const Color(0xFF5B8DEF),
    this.showPrimaryBadge = false,
  });

  Future<void> _pickPhoto(BuildContext context, ImageSource source) async {
    final totalNow = existingUrlsVN.value.length + pickedFilesVN.value.length;
    if (totalNow >= maxPhotos) {
      AppSnackbar.error(
        context,
        '${AppHelper.translate("facility_max_photos_reached")} ($maxPhotos)',
      );
      return;
    }
    final picked = await StorageService.getImage(
      source: source,
      context: context,
    );
    if (picked == null) return;
    pickedFilesVN.value = [...pickedFilesVN.value, picked];
  }

  void _openPickerSheet(BuildContext context) {
    final totalNow = existingUrlsVN.value.length + pickedFilesVN.value.length;
    if (totalNow >= maxPhotos) {
      AppSnackbar.error(
        context,
        '${AppHelper.translate("facility_max_photos_reached")} ($maxPhotos)',
      );
      return;
    }
    AppModal.show(
      context: context,
      alignment: Alignment.bottomCenter,
      builder: (sheetCtx) => ImagePickerSheet(
        cameraTap: () async {
          Navigator.pop(sheetCtx);
          await _pickPhoto(context, ImageSource.camera);
        },
        galleryTap: () async {
          Navigator.pop(sheetCtx);
          await _pickPhoto(context, ImageSource.gallery);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: existingUrlsVN,
      builder: (ctx, existingUrls, _) {
        return ValueListenableBuilder<List<XFile>>(
          valueListenable: pickedFilesVN,
          builder: (ctx2, pickedFiles, __) {
            final int totalCount = existingUrls.length + pickedFiles.length;
            final bool canAddMore = totalCount < maxPhotos;

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.subtleBg(ctx2),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppTheme.borderColor(ctx2),
                  width: 0.85,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(
                          Remix.camera_lens_line,
                          size: 13.5,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textMain(ctx2),
                              ),
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty)
                              Text(
                                subtitle!,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppTheme.textSub(ctx2),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (totalCount > 0
                                      ? accentColor
                                      : const Color(0xFF94A3B8))
                                  .withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$totalCount/$maxPhotos',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: totalCount > 0
                                ? accentColor
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  SizedBox(
                    height: 76,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        if (canAddMore) ...[
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _openPickerSheet(ctx2),
                            child: Container(
                              width: 74,
                              height: 74,
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: accentColor.withOpacity(0.35),
                                  width: 0.9,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Remix.image_add_line,
                                    size: 20,
                                    color: accentColor,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    AppHelper.translate('facility_add_photo'),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: accentColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        for (int i = 0; i < existingUrls.length; i++) ...[
                          _buildThumbnailSlot(
                            context: ctx2,
                            isPrimary: showPrimaryBadge && i == 0,
                            onTap: () => FacilityPhotoLightboxDialog.show(
                              ctx2,
                              imageUrls: existingUrls,
                              initialIndex: i,
                              title: title,
                            ),
                            onRemove: () {
                              final next = [...existingUrls]..removeAt(i);
                              existingUrlsVN.value = next;
                            },
                            child: ImageWidget(
                              width: 74,
                              height: 74,
                              borderRadius: 10,
                              imageUrl: existingUrls[i],
                              initial: '${i + 1}',
                              bgColor: accentColor.withOpacity(0.1),
                              initialFontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        for (int j = 0; j < pickedFiles.length; j++) ...[
                          _buildThumbnailSlot(
                            context: ctx2,
                            isPrimary:
                                showPrimaryBadge &&
                                existingUrls.isEmpty &&
                                j == 0,
                            onRemove: () {
                              final next = [...pickedFiles]..removeAt(j);
                              pickedFilesVN.value = next;
                            },
                            child: _XFileThumbnail(
                              file: pickedFiles[j],
                              size: 74,
                              borderRadius: 10,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildThumbnailSlot({
    required BuildContext context,
    required Widget child,
    required VoidCallback onRemove,
    VoidCallback? onTap,
    bool isPrimary = false,
  }) {
    return SizedBox(
      width: 74,
      height: 74,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: child,
            ),
          ),
          if (isPrimary)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4.5,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  AppHelper.translate('facility_primary_photo'),
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 3,
            right: 3,
            child: InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 19,
                height: 19,
                decoration: BoxDecoration(
                  color: const Color(0xFFE56A63),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
                child: const Icon(
                  Remix.close_line,
                  size: 11,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thumbnail XFile aman lintas platform (Web & Mobile) menggunakan `readAsBytes()`.
class _XFileThumbnail extends StatefulWidget {
  final XFile file;
  final double size;
  final double borderRadius;

  const _XFileThumbnail({
    required this.file,
    this.size = 74,
    this.borderRadius = 10,
  });

  @override
  State<_XFileThumbnail> createState() => _XFileThumbnailState();
}

class _XFileThumbnailState extends State<_XFileThumbnail> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = widget.file.readAsBytes();
  }

  @override
  void didUpdateWidget(covariant _XFileThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) {
      _bytesFuture = widget.file.readAsBytes();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytesFuture,
      builder: (ctx, snap) {
        if (snap.hasData && snap.data!.isNotEmpty) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: Image.memory(
              snap.data!,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
            ),
          );
        }
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: AppTheme.cardBg(ctx),
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(color: AppTheme.borderColor(ctx), width: 0.8),
          ),
          child: const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 1.8),
            ),
          ),
        );
      },
    );
  }
}

/// Thumbnail Foto Produk / Barang di kartu Inventaris & daftar transaksi (tap untuk Lightbox).
class FacilityAssetThumbnail extends StatelessWidget {
  final List<String> imageUrls;
  final String fallbackInitial;
  final String title;
  final String? subtitle;
  final double size;
  final Color accentColor;

  const FacilityAssetThumbnail({
    super.key,
    required this.imageUrls,
    required this.fallbackInitial,
    required this.title,
    this.subtitle,
    this.size = 54,
    this.accentColor = const Color(0xFF5B8DEF),
  });

  @override
  Widget build(BuildContext context) {
    final bool hasPhotos = imageUrls.isNotEmpty;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: hasPhotos
          ? () => FacilityPhotoLightboxDialog.show(
              context,
              imageUrls: imageUrls,
              title: title,
              subtitle: subtitle,
            )
          : null,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            if (hasPhotos)
              ImageWidget(
                width: size,
                height: size,
                borderRadius: 10,
                imageUrl: imageUrls.first,
                initial: fallbackInitial,
                bgColor: accentColor.withOpacity(0.1),
                initialFontSize: 13,
              )
            else
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accentColor.withOpacity(0.2),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Remix.box_3_line,
                  size: size * 0.42,
                  color: accentColor,
                ),
              ),
            if (imageUrls.length > 1)
              Positioned(
                right: 3,
                bottom: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '+${imageUrls.length - 1}',
                    style: const TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Strip Mini Galeri Bukti Foto Transaksi di Kartu Peminjaman, Pengembalian, Mutasi, & Riwayat Log.
class FacilityEvidencePhotoStrip extends StatelessWidget {
  final List<String> imageUrls;
  final String label;
  final String? lightboxTitle;
  final String? lightboxSubtitle;
  final Color accentColor;

  const FacilityEvidencePhotoStrip({
    super.key,
    required this.imageUrls,
    required this.label,
    this.lightboxTitle,
    this.lightboxSubtitle,
    this.accentColor = const Color(0xFF5B8DEF),
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.subtleBg(context),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.gallery_line, size: 12.5, color: accentColor),
              const SizedBox(width: 5),
              Text(
                '$label (${imageUrls.length})',
                style: TextStyle(
                  fontSize: 10.2,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSub(context),
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => FacilityPhotoLightboxDialog.show(
                  context,
                  imageUrls: imageUrls,
                  title: lightboxTitle ?? label,
                  subtitle: lightboxSubtitle,
                ),
                child: Text(
                  AppHelper.translate('facility_view_archive'),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: imageUrls.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (ctx, i) => InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () => FacilityPhotoLightboxDialog.show(
                  context,
                  imageUrls: imageUrls,
                  initialIndex: i,
                  title: lightboxTitle ?? label,
                  subtitle: lightboxSubtitle,
                ),
                child: ImageWidget(
                  width: 44,
                  height: 44,
                  borderRadius: 7,
                  imageUrl: imageUrls[i],
                  initial: '${i + 1}',
                  bgColor: accentColor.withOpacity(0.1),
                  initialFontSize: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal Lightbox / Galeri Preview Arsip Foto (Zoom, Navigasi Swipe/Tombol, Tanpa setState).
class FacilityPhotoLightboxDialog extends StatelessWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String title;
  final String? subtitle;

  const FacilityPhotoLightboxDialog({
    super.key,
    required this.imageUrls,
    this.initialIndex = 0,
    required this.title,
    this.subtitle,
  });

  static void show(
    BuildContext context, {
    required List<String> imageUrls,
    int initialIndex = 0,
    required String title,
    String? subtitle,
  }) {
    if (imageUrls.isEmpty) return;
    showDialog(
      context: context,
      builder: (_) => FacilityPhotoLightboxDialog(
        imageUrls: imageUrls,
        initialIndex: initialIndex.clamp(0, imageUrls.length - 1),
        title: title,
        subtitle: subtitle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageCtrl = PageController(initialPage: initialIndex);
    final indexVN = ValueNotifier<int>(initialIndex);

    return Dialog(
      backgroundColor: AppTheme.cardBg(context),
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMain(context),
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.8,
                              color: AppTheme.textSub(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable: indexVN,
                    builder: (_, cur, __) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5B8DEF).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${cur + 1} / ${imageUrls.length}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF5B8DEF),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Remix.close_line, size: 18),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppTheme.borderColor(context)),
            Flexible(
              child: Container(
                color: Colors.black.withOpacity(0.9),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PageView.builder(
                      controller: pageCtrl,
                      itemCount: imageUrls.length,
                      onPageChanged: (i) => indexVN.value = i,
                      itemBuilder: (ctx, i) => InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4.0,
                        child: Center(
                          child: Image.network(
                            imageUrls[i],
                            fit: BoxFit.contain,
                            loadingBuilder: (c, child, progress) {
                              if (progress == null) return child;
                              return const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              );
                            },
                            errorBuilder: (c, _, __) => const Center(
                              child: Icon(
                                Remix.image_2_line,
                                size: 40,
                                color: Colors.white54,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (imageUrls.length > 1) ...[
                      Positioned(
                        left: 10,
                        child: ValueListenableBuilder<int>(
                          valueListenable: indexVN,
                          builder: (_, cur, __) => cur > 0
                              ? _navCircleBtn(
                                  icon: Remix.arrow_left_s_line,
                                  onTap: () => pageCtrl.previousPage(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        child: ValueListenableBuilder<int>(
                          valueListenable: indexVN,
                          builder: (_, cur, __) => cur < imageUrls.length - 1
                              ? _navCircleBtn(
                                  icon: Remix.arrow_right_s_line,
                                  onTap: () => pageCtrl.nextPage(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (imageUrls.length > 1)
              Container(
                height: 64,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.subtleBg(context),
                  border: Border(
                    top: BorderSide(
                      color: AppTheme.borderColor(context),
                      width: 0.85,
                    ),
                  ),
                ),
                child: ValueListenableBuilder<int>(
                  valueListenable: indexVN,
                  builder: (_, cur, __) => ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: imageUrls.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final active = cur == i;
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => pageCtrl.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: active
                                  ? const Color(0xFF5B8DEF)
                                  : Colors.transparent,
                              width: 1.8,
                            ),
                          ),
                          child: ImageWidget(
                            width: 44,
                            height: 44,
                            borderRadius: 6,
                            imageUrl: imageUrls[i],
                            initial: '${i + 1}',
                            bgColor: const Color(0xFF5B8DEF).withOpacity(0.1),
                            initialFontSize: 10,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _navCircleBtn({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.55),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }
}
