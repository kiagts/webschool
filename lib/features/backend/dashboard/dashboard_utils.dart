// dashboard_utils.dart
import 'package:carousel_slider/carousel_slider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/noticeboard/noticeboard_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class StatCardData {
  final String title;
  final IconData icon;
  final String value;
  final String description;

  const StatCardData({
    required this.title,
    required this.icon,
    required this.value,
    required this.description,
  });
}

Widget buildStatCard(StatCardData data, int index, BuildContext context) {
  return StaggeredGridTile.fit(
    crossAxisCellCount: 1,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(kBorderRadius),
      child: Container(
        height: ResponsiveBuilder.isDesktop(context) ? 140 : 120,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: _getSequenceColor(index, context),
          //border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
          borderRadius: BorderRadius.circular(kBorderRadius),
        ),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Transform.translate(
                offset: const Offset(25, -25),
                child: CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white.withOpacity(.1),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomLeft,
              child: Transform.translate(
                offset: const Offset(-70, 70),
                child: CircleAvatar(
                  radius: 100,
                  backgroundColor: Colors.white.withOpacity(.1),
                ),
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(data.icon, color: Colors.white, size: 30),
                    const SizedBox(width: 10),
                    Text(
                      data.value,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  data.description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Color _getSequenceColor(int index, BuildContext context) {
  int val = index;
  if (val == 3) {
    return Colors.blue;
  } else if (val == 2) {
    return Colors.orangeAccent;
  } else if (val == 1) {
    return Colors.redAccent;
  } else if (val == 4) {
    return Colors.deepOrangeAccent;
  } else {
    return Theme.of(context).primaryColor;
  }
}

Widget buildCarousel(List<NoticeBoardModel> noticeboards, CarouselSliderController controller) {
  return CarouselSlider.builder(
    carouselController: controller,
    options: CarouselOptions(
      height: 60,
      scrollDirection: Axis.vertical,
      scrollPhysics: const NeverScrollableScrollPhysics(),
      autoPlay: true,
      autoPlayInterval: const Duration(seconds: 4),
      autoPlayAnimationDuration: const Duration(milliseconds: 500),
      enableInfiniteScroll: true,
      viewportFraction: 1.0,
    ),
    itemCount: noticeboards.length,
    itemBuilder: (context, index, _) => ListTile(
      onTap: null,
      contentPadding: EdgeInsets.zero,
      title: Text(
        noticeboards[index].title ?? '',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        noticeboards[index].description ?? '',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Colors.white),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}

Widget buildCarouselControls(CarouselSliderController controller) {
  return Column(
    mainAxisSize: MainAxisSize.max,
    mainAxisAlignment: MainAxisAlignment.spaceAround,
    children: [
      IconButton(
        onPressed: () => controller.nextPage(),
        icon: const Icon(Remix.arrow_up_s_line, color: Colors.white),
        iconSize: 22,
        padding: const EdgeInsets.all(5),
        visualDensity: const VisualDensity(vertical: -4, horizontal: -4),
      ),
      IconButton(
        onPressed: () => controller.previousPage(),
        icon: const Icon(Remix.arrow_down_s_line, color: Colors.white),
        iconSize: 22,
        padding: const EdgeInsets.all(5),
        visualDensity: const VisualDensity(vertical: -4, horizontal: -4),
      ),
    ],
  );
}
