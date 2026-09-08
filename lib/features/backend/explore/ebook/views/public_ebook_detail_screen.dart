import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/public_ebook_detail_controller.dart';

class PublicEbookDetailScreen extends StatefulWidget {
  final String ebookId;
  const PublicEbookDetailScreen({super.key, required this.ebookId});

  @override
  State<PublicEbookDetailScreen> createState() => _PublicEbookDetailScreenState();
}

class _PublicEbookDetailScreenState extends State<PublicEbookDetailScreen> with SingleTickerProviderStateMixin {
  late final PublicEbookDetailController controller;
  late final TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  final showAppBarTitle = RxBool(false);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.07);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.65);
  Color get _bookAccent => const Color(0xFF059669); // Emerald Accent

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });

    controller = Get.put(PublicEbookDetailController(ebookId: widget.ebookId), tag: widget.ebookId);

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
    Get.delete<PublicEbookDetailController>(tag: widget.ebookId);
    super.dispose();
  }

  String _formatNumber(num? value) {
    if (value == null) return '0';
    return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
  }

  Future<void> _shareBook() async {
    final b = controller.ebook.value;
    if (b == null) return;
    final url = '${AppHelper.getFullDomainSchema()}/explore/ebook?id=${widget.ebookId}';
    await Share.share('Baca e-book "${b.title ?? 'Digital E-Book'}" di Skulhub:\n$url');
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
              final ebook = controller.ebook.value;
              if (ebook == null) {
                return SizedBox(
                  height: 300,
                  child: Center(
                    child: Text('E-Book tidak ditemukan.', style: TextStyle(color: _textSub)),
                  ),
                );
              }

              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 16, vertical: 20),
                    child: Column(
                      children: [
                        _buildAppleBookHero(ebook, isDesktop),
                        const SizedBox(height: 24),
                        _buildHorizontalMetricsBar(ebook),
                        const SizedBox(height: 20),
                        // Indikator Progress Baca Jika Sudah Memiliki Buku
                        _buildReadingProgressIndicator(),
                        const SizedBox(height: 12),
                        _buildPrimaryActionRow(ebook),
                        const SizedBox(height: 32),
                        _buildSoftSegmentedTabs(),
                        const SizedBox(height: 20),
                        _tabController.index == 0 ? _buildSynopsisContent(ebook) : _buildSpecificationsContent(ebook),
                        const SizedBox(height: 60),
                      ],
                    ),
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
            controller.ebook.value?.title ?? 'E-BOOK DIGITAL',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );
      }),
      actions: [
        IconButton(
          onPressed: _shareBook,
          icon: Icon(Remix.share_line, size: 20, color: _textSub),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  // COVER BUKU 3D AMBIENT
  Widget _buildAppleBookHero(PublicEbookModel ebook, bool isDesktop) {
    return Column(
      children: [
        Center(
          child: Container(
            width: isDesktop ? 150 : 125,
            height: isDesktop ? 215 : 180,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.16),
                  blurRadius: 22,
                  spreadRadius: 2,
                  offset: const Offset(4, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: (ebook.coverImage != null && ebook.coverImage!.isNotEmpty)
                  ? Image.network(ebook.coverImage!, fit: BoxFit.cover)
                  : Container(
                      color: _bookAccent.withOpacity(0.1),
                      child: Center(child: Icon(Remix.book_open_line, size: 44, color: _bookAccent)),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          ebook.title ?? 'Untitled E-Book',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: isDesktop ? 22 : 18, fontWeight: FontWeight.w800, color: _textMain, height: 1.25),
        ),
        const SizedBox(height: 6),
        Text(
          ebook.author != null ? 'oleh ${ebook.author}' : (ebook.publisher ?? 'E-Book Digital'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _bookAccent),
        ),
      ],
    );
  }

  // KARTU METRIK HORIZONTAL
  Widget _buildHorizontalMetricsBar(PublicEbookModel ebook) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildMetricItem(
            topText: (ebook.averageRating ?? 0) > 0 ? '${(ebook.averageRating!).toStringAsFixed(1)} ★' : '4.8 ★',
            bottomLabel: 'Rating',
          ),
          _buildMetricDivider(),
          _buildMetricItem(
            topText: '${ebook.totalPages ?? 0}',
            bottomLabel: 'Halaman',
          ),
          _buildMetricDivider(),
          _buildMetricItem(
            topText: (ebook.format ?? 'PDF').toUpperCase(),
            bottomLabel: 'Format',
          ),
          _buildMetricDivider(),
          _buildMetricItem(
            topText: (ebook.language ?? 'ID').toUpperCase(),
            bottomLabel: 'Bahasa',
          ),
        ],
      ),
    );
  }

  Widget _buildMetricDivider() {
    return Container(width: 1, height: 24, color: _borderColor);
  }

  Widget _buildMetricItem({required String topText, required String bottomLabel}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          topText,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _textMain),
        ),
        const SizedBox(height: 2),
        Text(bottomLabel, style: TextStyle(fontSize: 10, color: _textSub)),
      ],
    );
  }

  // INDIKATOR PROGRESS BACA (Hanya muncul jika sudah terdaftar / pernah membaca)
  Widget _buildReadingProgressIndicator() {
    return Obx(() {
      final relation = controller.userRelation.value;
      if (relation == null || !relation.isOwned) return const SizedBox.shrink();

      final pct = relation.progressPercentage;
      final isEpub = controller.ebook.value?.format?.toLowerCase() == 'epub';
      final posText = isEpub ? 'Bab ${relation.currentChapterIndex + 1}' : 'Hal. ${relation.currentPage}';

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _bookAccent.withOpacity(0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Progres Terakhir ($posText)',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _bookAccent),
                ),
                Text(
                  '${pct.toStringAsFixed(0)}%',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _bookAccent),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0.0, 1.0),
                backgroundColor: _bookAccent.withOpacity(0.15),
                valueColor: AlwaysStoppedAnimation<Color>(_bookAccent),
                minHeight: 4,
              ),
            ),
          ],
        ),
      );
    });
  }

  // ACTION BUTTON UTAMA (BACA SEKARANG / KLAIM)
  Widget _buildPrimaryActionRow(PublicEbookModel ebook) {
    return Obx(() {
      final hasAccess = controller.hasAccess.value;
      final isClaiming = controller.isClaiming.value;

      return Row(
        children: [
          Expanded(
            child: DynamicButton(
              onTap: isClaiming ? null : () => controller.readOrClaimBook(context),
              minimumSize: const Size(double.infinity, 46),
              borderRadius: BorderRadius.circular(12),
              backgroundColor: _bookAccent,
              hoverColor: const Color(0xFF047857),
              isLoading: isClaiming,
              builder: (isHovered) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(hasAccess ? Remix.book_open_line : Remix.download_cloud_2_line, size: 16, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    hasAccess ? 'BACA SEKARANG' : (ebook.isFree == true ? 'DAPATKAN E-BOOK GRATIS' : 'BELI & BACA • Rp ${_formatNumber(ebook.price)}'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  // SOFT SEGMENTED BAR TABS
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
          _buildSegmentedTabItem('Sinopsis & Deskripsi', 0),
          _buildSegmentedTabItem('Informasi Spesifikasi', 1),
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
              color: isSelected ? _bookAccent : _textSub,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSynopsisContent(PublicEbookModel ebook) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tentang E-Book Ini',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
          ),
          const SizedBox(height: 12),
          Text(
            ebook.description ?? 'Belum ada sinopsis untuk buku digital ini.',
            style: TextStyle(fontSize: 13, height: 1.65, color: _textMain.withOpacity(0.85)),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecificationsContent(PublicEbookModel ebook) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Detail Publikasi',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
          ),
          const SizedBox(height: 14),
          _buildSpecRow('Judul Lengkap', ebook.title ?? '-'),
          _buildSpecRow('Penulis', ebook.author ?? '-'),
          _buildSpecRow('Penerbit', ebook.publisher ?? 'Skulhub Digital Press'),
          _buildSpecRow('Format Berkas', (ebook.format ?? 'PDF').toUpperCase()),
          _buildSpecRow('Ukuran File', controller.formatFileSize(ebook.fileSizeInBytes)),
          _buildSpecRow('Edisi', ebook.edition ?? 'Edisi Pertama'),
          _buildSpecRow('ISBN', ebook.isbn ?? '-'),
          _buildSpecRow('Kategori', ebook.category ?? 'Edukasi & Referensi'),
        ],
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: TextStyle(fontSize: 12, color: _textSub)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
            ),
          ),
        ],
      ),
    );
  }
}
