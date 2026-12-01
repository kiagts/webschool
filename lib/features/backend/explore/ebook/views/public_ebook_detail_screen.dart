import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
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
  Color get _premiumGold => const Color(0xFFD97706); // Amber Gold Accent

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
                        // 🔹 Indikator Progress Baca (Memperlihatkan status jika akses terkunci)
                        _buildReadingProgressIndicator(),
                        const SizedBox(height: 12),
                        // 🔹 Action Bar Dinamis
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
            child: ImageWidget(
              imageUrl: ebook.coverImage,
              borderRadius: 10,
              width: isDesktop ? 150 : 125,
              height: isDesktop ? 215 : 180,
              initial: 'Buku',
              bgColor: _bookAccent.withOpacity(0.08),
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
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _bookAccent),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            if (ebook.isPremium == true)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _premiumGold.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _premiumGold.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.vip_crown_2_fill, size: 10, color: _premiumGold),
                    const SizedBox(width: 4),
                    Text(
                      'PREMIUM',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _premiumGold),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: ebook.isFree == true ? _bookAccent.withOpacity(0.1) : _scaffoldBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                ebook.isFree == true ? 'GRATIS' : 'Rp ${_formatNumber(ebook.price)}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: ebook.isFree == true ? _bookAccent : _textMain,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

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

  // 🔹 INDIKATOR PROGRESS: Menampilkan peringatan jika akses terkunci kembali
  Widget _buildReadingProgressIndicator() {
    return Obx(() {
      final relation = controller.userRelation.value;
      if (relation == null) return const SizedBox.shrink();

      final hasAccess = controller.hasAccess.value;
      final pct = relation.progressPercentage;
      final posText = 'Hal. ${relation.currentPage}';

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: hasAccess ? _bookAccent.withOpacity(0.06) : Colors.orange.withOpacity(0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasAccess ? _bookAccent.withOpacity(0.12) : Colors.orange.withOpacity(0.2),
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      hasAccess ? Remix.bookmark_3_line : Remix.lock_line,
                      size: 14,
                      color: hasAccess ? _bookAccent : Colors.orange.shade800,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      hasAccess ? 'Progres Membaca ($posText)' : 'Riwayat Baca ($posText - Akses Terkunci)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: hasAccess ? _bookAccent : Colors.orange.shade800,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${pct.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: hasAccess ? _bookAccent : Colors.orange.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0.0, 1.0),
                backgroundColor: (hasAccess ? _bookAccent : Colors.orange).withOpacity(0.15),
                valueColor: AlwaysStoppedAnimation<Color>(hasAccess ? _bookAccent : Colors.orange),
                minHeight: 4,
              ),
            ),
          ],
        ),
      );
    });
  }

  // 🔹 TOMBOL AKSI UTAMA DENGAN INDIKASI STATUS PEMBAYARAN JELAS
  Widget _buildPrimaryActionRow(PublicEbookModel ebook) {
    return Obx(() {
      final hasAccess = controller.hasAccess.value;
      final isClaiming = controller.isClaiming.value;
      final rel = controller.userRelation.value;
      final isPurchased = rel?.isPurchased == true || rel?.accessType == 'purchased';
      final isPremiumUser = controller.isCurrentUserPremium;

      String buttonText = 'BACA SEKARANG';
      IconData buttonIcon = Remix.book_open_line;
      Color buttonBg = _bookAccent;

      // 1. JIKA SUDAH MEMILIKI AKSES
      if (hasAccess) {
        if (isPurchased) {
          buttonText = 'BACA SEKARANG (DIBELI)';
          buttonIcon = Remix.checkbox_circle_line;
          buttonBg = _bookAccent;
        } else if (isPremiumUser && ebook.isPremium == true) {
          buttonText = 'BACA SEKARANG • AKSES PREMIUM';
          buttonIcon = Remix.vip_crown_2_line;
          buttonBg = _premiumGold;
        } else {
          buttonText = 'BACA SEKARANG';
          buttonIcon = Remix.book_open_line;
          buttonBg = _bookAccent;
        }
      } else {
        // 2. JIKA AKSES TERKUNCI
        if (ebook.isPremium != true && ebook.isFree == false) {
          // Buku Berbayar Non-Premium: User Free maupun Premium WAJIB MEMBELI
          buttonText = 'BELI E-BOOK • Rp ${_formatNumber(ebook.price)}';
          buttonIcon = Remix.shopping_bag_3_line;
          buttonBg = _bookAccent;
        } else if (ebook.isPremium == true && !isPremiumUser) {
          // Buku Premium tapi user Free
          if ((ebook.price ?? 0) > 0) {
            buttonText = 'BELI ATAU LANGGANAN PREMIUM';
            buttonIcon = Remix.vip_crown_2_line;
            buttonBg = _premiumGold;
          } else {
            buttonText = 'BERLANGGANAN PREMIUM UNTUK BACA';
            buttonIcon = Remix.vip_crown_2_line;
            buttonBg = _premiumGold;
          }
        } else {
          buttonText = 'KLAIM E-BOOK GRATIS';
          buttonIcon = Remix.download_cloud_2_line;
          buttonBg = _bookAccent;
        }
      }

      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DynamicButton(
                  onTap: isClaiming ? null : () => controller.readOrClaimBook(context),
                  minimumSize: const Size(double.infinity, 46),
                  borderRadius: BorderRadius.circular(12),
                  backgroundColor: buttonBg,
                  hoverColor: buttonBg.withOpacity(0.88),
                  isLoading: isClaiming,
                  builder: (isHovered) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(buttonIcon, size: 16, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        buttonText,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // 🔹 Tampilkan info kecil jika user Premium harus tetap beli buku non-premium
          if (!hasAccess && isPremiumUser && ebook.isPremium != true && ebook.isFree == false) ...[
            const SizedBox(height: 6),
            Text(
              "Buku ini adalah edisi berbayar di luar katalog paket langganan Premium.",
              style: TextStyle(fontSize: 11, color: _textSub, fontStyle: FontStyle.italic),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      );
    });
  }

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
      width: double.infinity, // 🔹 Selalu full width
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
            ebook.description != null && ebook.description!.trim().isNotEmpty ? ebook.description! : 'Belum ada sinopsis untuk buku digital ini.',
            style: TextStyle(fontSize: 13, height: 1.65, color: _textMain.withOpacity(0.85)),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecificationsContent(PublicEbookModel ebook) {
    return Container(
      width: double.infinity, // 🔹 Selalu full width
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
          _buildSpecRow('Kategori', ebook.categoryName ?? 'Edukasi & Referensi'),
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
