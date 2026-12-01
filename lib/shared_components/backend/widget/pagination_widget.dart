import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class PaginationWidget extends StatelessWidget {
  final RxInt currentPage;
  final RxInt totalPages;
  final RxInt pageSize;
  final bool isMobile;
  final Color primary;
  final String selectedSort;
  final void Function({required String sortBy, required int page}) onFetchPosts;

  const PaginationWidget({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.pageSize,
    required this.isMobile,
    required this.primary,
    required this.selectedSort,
    required this.onFetchPosts,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildPrevButton(context),
          const SizedBox(width: 8),
          if (!isMobile) ...[
            _buildPageNumbers(context),
            const SizedBox(width: 8),
          ],
          _buildNextButton(context),
          const SizedBox(width: 16),
          if (!isMobile) ...[
            Row(
              children: [
                Text(
                  AppHelper.translate('per_page').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 13),
                ),
                const SizedBox(width: 8),
                _buildPerPageSelector(context),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrevButton(BuildContext context) {
    return TextButton.icon(
      onPressed: currentPage.value > 1 ? () => onFetchPosts(sortBy: selectedSort, page: currentPage.value - 1) : null,
      label: Text(
        AppHelper.translate('prev').toSentenceCase(),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: currentPage.value > 1 ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13, fontWeight: FontWeight.w600),
      ),
      icon: Icon(Icons.arrow_left, size: 16, color: currentPage.value > 1 ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
    );
  }

  Widget _buildNextButton(BuildContext context) {
    return TextButton.icon(
      onPressed: currentPage.value < totalPages.value ? () => onFetchPosts(sortBy: selectedSort, page: currentPage.value + 1) : null,
      label: Text(
        AppHelper.translate('next').toSentenceCase(),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: currentPage.value < totalPages.value ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13, fontWeight: FontWeight.w600),
      ),
      iconAlignment: IconAlignment.end,
      icon: Icon(Icons.arrow_right, size: 16, color: currentPage.value < totalPages.value ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
    );
  }

  Widget _buildPageNumbers(BuildContext context) {
    const int maxVisiblePages = 5;
    List<Widget> pageButtons = [];
    int startPage = (currentPage.value - maxVisiblePages ~/ 2).clamp(1, totalPages.value);
    int endPage = (startPage + maxVisiblePages - 1).clamp(1, totalPages.value);

    if (endPage == totalPages.value) {
      startPage = (endPage - maxVisiblePages + 1).clamp(1, totalPages.value);
    }

    if (startPage > 1) {
      pageButtons.add(_buildPageButton(1, context));
      if (startPage > 2) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 13)));
      }
    }

    for (int i = startPage; i <= endPage; i++) {
      pageButtons.add(_buildPageButton(i, context));
    }

    if (endPage < totalPages.value) {
      if (endPage < totalPages.value - 1) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 13)));
      }
      pageButtons.add(_buildPageButton(totalPages.value, context));
    }

    return Row(children: pageButtons);
  }

  Widget _buildPageButton(int page, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        onTap: () => onFetchPosts(sortBy: selectedSort, page: page),
        child: Container(
          height: 34,
          //width: 34,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          constraints: BoxConstraints(minWidth: 34),
          decoration: BoxDecoration(
            color: currentPage.value == page ? primary : Colors.transparent,
            border: Border.all(
              color: currentPage.value == page ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: FittedBox(
            child: Text(page.toString(), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: currentPage.value == page ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 13)),
          ),
        ),
      ),
    );
  }

  Widget _buildPerPageSelector(BuildContext context) {
    return PopupMenuButton<int>(
      onSelected: (value) {
        pageSize.value = value;
        onFetchPosts(sortBy: selectedSort, page: 1);
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: 2, child: Text('2')),
        PopupMenuItem(value: 15, child: Text('15')),
        PopupMenuItem(value: 30, child: Text('30')),
        PopupMenuItem(value: 50, child: Text('50')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Obx(() => Text(pageSize.value.toString(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)))),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          ],
        ),
      ),
    );
  }
}
