import 'package:carousel_slider/carousel_slider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../../../constants.dart';
import '../../../model/agency_model.dart';
import '../../../text_style.dart';
import '../../../widget/underline.dart';

class Partners extends StatefulWidget {
  const Partners({super.key});

  @override
  State<Partners> createState() => _PartnersState();
}

class _PartnersState extends State<Partners> {
  List<AgencyModel> agency = [];

  final ValueNotifier<bool> visibility = ValueNotifier<bool>(false);

  void setVisibility() async {
    Future.delayed(Duration(milliseconds: 300)).then((_) {
      visibility.value = true;
    });
  }

  getAgency() async {
    QuerySnapshot snapshots = await FirebaseFirestore.instance.collection('agency').orderBy('name').get();
    List<AgencyModel> tmpList = [];

    var futureLoop = snapshots.docs.map((doc) async {
      tmpList.add(AgencyModel.fromFirestore(doc));
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);
    agency.clear();
    agency = [...tmpList];

    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    getAgency();
    setVisibility();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: visibility,
      builder: (context, isVisible, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            double totalWidth = constraints.maxWidth;
            double spacing = 10; // Space between items
            int itemCount = ResponsiveBuilder.isMobile(context) ? 3 : (ResponsiveBuilder.isTablet(context) ? 4 : 7);
            double itemWidth = (totalWidth - (spacing * (itemCount - 1))) / itemCount;

            return Column(
              children: [
                // Animated Title
                AnimatedOpacity(
                  duration: Duration(milliseconds: 600),
                  opacity: isVisible ? 1.0 : 0.0,
                  child: AnimatedSlide(
                    duration: Duration(milliseconds: 600),
                    offset: isVisible ? Offset(0, 0) : Offset(0, 0.2),
                    child: Center(
                      child: Column(
                        children: [
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Partner',
                                  style: bodyBold(fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 32, color: kTextColor),
                                ),
                                TextSpan(
                                  text: ' Kami',
                                  style: bodyBold(fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 32, color: kPrimaryColor),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 5),
                          CustomPaint(
                            size: Size(120, isVisible ? 4 : 0),
                            painter: DoubleCurvedTaperedUnderlinePainter(kPrimaryColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                // Carousel with Fixed Equal Width
                if (agency.isEmpty) SizedBox(height: itemWidth),
                if (agency.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: CarouselSlider.builder(
                      options: CarouselOptions(
                        autoPlay: true,
                        height: itemWidth + 10,
                        pageSnapping: true,
                        disableCenter: true,
                        animateToClosest: true,
                        autoPlayInterval: Duration(seconds: 3),
                        autoPlayAnimationDuration: Duration(milliseconds: 1500),
                        enableInfiniteScroll: true,
                        viewportFraction: itemWidth / totalWidth, // Dynamic fraction
                      ),
                      itemCount: agency.length,
                      itemBuilder: (context, index, realIndex) {
                        AgencyModel _agency = agency[index];

                        return AnimatedOpacity(
                          duration: Duration(milliseconds: 500 + (index + 100)), // Stagger effect
                          opacity: isVisible ? 1.0 : 0.0,
                          child: AnimatedSlide(
                            duration: Duration(milliseconds: 500 + (index + 100)),
                            offset: isVisible ? Offset(0, 0) : Offset(0, 0.2),
                            child: Center(
                              child: Container(
                                padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? 15 : 8),
                                width: itemWidth - 10,
                                margin: EdgeInsets.symmetric(horizontal: spacing / 2),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.grey.shade300),
                                  color: Colors.white,
                                  boxShadow: [
                                    BoxShadow(offset: Offset(0, 1), blurRadius: 1, spreadRadius: 1, color: Colors.grey.shade300),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      height: ResponsiveBuilder.isMobile(context) ? 50 : 70,
                                      child: ImageWidget(imageUrl: _agency.image ?? ''),
                                    ),
                                    SizedBox(height: 5),
                                    Text(
                                      _agency.name ?? '',
                                      style: body(color: Colors.black54, fontSize: 13),
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
