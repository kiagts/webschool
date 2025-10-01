import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/study_program/views/study_program_detail_screen.dart';
import 'package:skulhub/models/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ClassStudyProgram extends StatefulWidget {
  final String classroomId;

  const ClassStudyProgram({super.key, required this.classroomId});

  @override
  State<ClassStudyProgram> createState() => _ClassStudyProgramState();
}

class _ClassStudyProgramState extends State<ClassStudyProgram> with AutomaticKeepAliveClientMixin {
  late ClassStudyProgramController controller;
  UserModel? get user => Get.find<UserController>().userData.value;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Initialize controller with classroomId
    if (Get.isRegistered<ClassStudyProgramController>(tag: 'class_${widget.classroomId}')) {
      controller = Get.find<ClassStudyProgramController>(tag: 'class_${widget.classroomId}');
    } else {
      controller = Get.put(
        ClassStudyProgramController(context: context, classroomId: widget.classroomId),
        tag: 'class_${widget.classroomId}',
      );
    }
  }

  @override
  void dispose() {
    // Defer controller deletion to after the current frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<ClassStudyProgramController>(tag: 'class_${widget.classroomId}')) {
        Get.delete<ClassStudyProgramController>(tag: 'class_${widget.classroomId}', force: true);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('study_program').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        const SizedBox(height: 10),
        buildTabsAndFilter(context),
        const SizedBox(height: 10),
        Obx(
          () => controller.isLoading.value
              ? SizedBox(height: 160, child: LoadingAnimationWidget(height: 28))
              : controller.displayItems.isEmpty
              ? SizedBox(
                  height: 100,
                  child: Text(
                    AppHelper.translate('no_study_programs').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                )
              : listItems(),
        ),
        SafeArea(top: false, child: SizedBox.shrink()),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('study_program').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        const SizedBox(height: 10),
        buildTabsAndFilter(context),
        const SizedBox(height: 10),
        Obx(
          () => controller.isLoading.value
              ? SizedBox(height: 160, child: LoadingAnimationWidget(height: 28))
              : controller.displayItems.isEmpty
              ? SizedBox(
                  height: 100,
                  child: Text(
                    AppHelper.translate('no_study_programs').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                )
              : listItems(),
        ),
      ],
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: controller.searchTextController,
      onChanged: controller.onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            controller.searchTextController.clear();
            controller.searchQuery.value = '';
            controller.refreshData();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget buildTabsAndFilter(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.zero,
      child: Obx(
        () => Row(
          children: [
            _buildSortTab('all', AppHelper.translate('all').toSentenceCase()),
            const SizedBox(width: 8),
            ...controller.subjects.map(
              (subject) => Row(
                children: [
                  _buildSortTab(subject.id ?? '', (subject.name ?? '').toSentenceCase()),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortTab(String value, String label) {
    return Obx(
      () => InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: () {
          controller.selectedTab.value = value;
          controller.filterList();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: controller.selectedTab.value == value ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
            border: Border.all(
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
            ),
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget listItems() => Column(
    children: [
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isMobile(context)
            ? 2
            : ResponsiveBuilder.isTablet(context)
            ? 2
            : 3,
        mainAxisSpacing: kSpacing,
        crossAxisSpacing: kSpacing,
        children: List.generate(
          controller.displayItems.length,
          (index) {
            final program = controller.displayItems[index];
            final user = controller.authors.firstWhereOrNull((u) => u.id == program.userId);
            final subject = controller.subjects.firstWhereOrNull((s) => s.id == program.subjectId);
            return InkWell(
              splashColor: Colors.transparent,
              hoverColor: Colors.transparent,
              onTap: () {
                context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${program.id}');

                //   AppRoutes.pushGlobalScreen(
                //   child: StudyProgramDetailScreen(studyProgramId: program.id, classroomId: widget.classroomId),
                // );
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                  ),
                ),
                padding: const EdgeInsets.all(kSpacing),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (program.image != null && program.image!.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: kSpacing),
                        child: AspectRatio(
                          aspectRatio: 3 / 2,
                          child: ClipRRect(
                            borderRadius: BorderRadiusGeometry.vertical(top: Radius.circular(kBorderRadius - (kSpacing / 2))),
                            child: ImageWidget(imageUrl: program.image!, height: 100),
                          ),
                        ),
                      ),
                    ] else ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: kSpacing),
                        child: AspectRatio(
                          aspectRatio: 3 / 2,
                          child: ClipRRect(
                            borderRadius: BorderRadiusGeometry.vertical(top: Radius.circular(kBorderRadius - (kSpacing / 2))),
                            child: Image.asset('assets/images/raster/course_bg.webp', fit: BoxFit.cover),
                          ),
                        ),
                      ),
                    ],
                    Text(
                      program.name,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13, fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      program.academicYear,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (subject != null)
                      Text(
                        subject.name ?? '',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    const SizedBox(height: 4),
                    if (user != null)
                      Row(
                        children: [
                          ImageWidget(
                            imageUrl: user.image,
                            width: 35,
                            height: 35,
                            borderRadius: 40,
                            bgColor: AppHelper.getBgImageColor(user.id),
                            initial: AppHelper.getInitials(user.name),
                          ),
                          SizedBox(width: 5),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name ?? '',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 12,
                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Container(
                                  margin: EdgeInsets.only(top: 2),
                                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppHelper.getBgImageColor(user.id),
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: Text(
                                    user.role ?? '',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: kSpacing),
      if (controller.hasMorePages.value)
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: DynamicButton(
            onTap: () => controller.loadMore(),
            builder: (isHovered) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    controller.isLoading.value ? EvaIcons.loaderOutline : EvaIcons.downloadOutline,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    controller.isLoading.value ? AppHelper.translate('loading').toSentenceCase() : AppHelper.translate('load_more').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                      fontSize: 13,
                    ),
                  ),
                ],
              );
            },
            backgroundColor: Theme.of(context).colorScheme.primary,
            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
          ),
        ),
    ],
  );
}

class ClassStudyProgramController extends GetxController {
  final BuildContext context;
  final String classroomId;
  ClassStudyProgramController({required this.context, required this.classroomId});

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<StudyProgram>([]);
  final displayItems = RxList<StudyProgram>([]);
  final authors = RxList<UserModel>([]);
  final subjects = RxList<SubjectModel>([]);
  final isLoading = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final pageSize = 20;
  final searchQuery = ''.obs;
  final selectedTab = 'all'.obs;
  late TextEditingController searchTextController;
  Timer? _debounceTimer;

  @override
  void onInit() {
    super.onInit();
    searchTextController = TextEditingController();
    getData();
  }

  void onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    searchQuery.value = text;
    _debounceTimer = Timer(Duration(milliseconds: 500), () {
      updateDisplayItems();
    });
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    searchTextController.dispose();
    super.onClose();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Fetch subjects for the classroom
      List<SubjectModel> classroomSubjects = user.value?.role == 'teacher' ? await AcademyService.getSubjectTAByClass(classId: classroomId, teacherId: user.value?.id ?? 'xxx') : await AcademyService.getSubjectTAByClass(classId: classroomId);
      subjects.assignAll(classroomSubjects);

      Query query = dbRefs.studyProgramRef.where('assignedClassIds', arrayContains: classroomId);

      if (user.value?.role == 'teacher') {
        query = query.where('userId', isEqualTo: user.value?.id ?? 'xxx');
      }

      QuerySnapshot querySnapshot = await query.get();

      items.assignAll(querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList());

      items.sort((a, b) => a.name.compareTo(b.name));

      totalItems.value = items.length;

      await updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching study programs for class: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  Future<void> filterList() async {
    await updateDisplayItems();
  }

  Future<void> updateDisplayItems() async {
    List<StudyProgram> filteredItems = items;

    // Apply subject filter
    if (selectedTab.value != 'all') {
      filteredItems = filteredItems.where((item) => item.subjectId == selectedTab.value).toList();
    }

    // Apply search filter
    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = filteredItems.where((item) {
        final name = item.name.toLowerCase();
        final academicYear = item.academicYear.toLowerCase();
        return name.contains(query) || academicYear.contains(query);
      }).toList();
    }

    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    displayItems.assignAll(filteredItems.take(endIndex).skip(startIndex).toList());
    hasMorePages.value = endIndex < filteredItems.length;

    await fetchUsersForDisplayItems();
    await fetchSubjectsForDisplayItems();

    update();
  }

  Future<void> fetchUsersForDisplayItems() async {
    final existingAuthorIds = authors.map((author) => author.id).toSet();
    final userIds = displayItems.map((program) => program.userId).toSet().where((id) => !existingAuthorIds.contains(id)).toList();
    if (userIds.isNotEmpty) {
      final newUsers = await UserService.getUserByListId(userIds);
      authors.addAll(newUsers);
    }
  }

  Future<void> fetchSubjectsForDisplayItems() async {
    final existingSubjectIds = subjects.map((subject) => subject.id).toSet();
    final subjectIds = displayItems.map((program) => program.subjectId).toSet().where((id) => !existingSubjectIds.contains(id)).toList();
    if (subjectIds.isNotEmpty) {
      final newSubjects = await AcademyService.getSubjectByListId(subjectIds);
      subjects.addAll(newSubjects);
    }
  }

  Future<void> refreshData() async {
    currentPage.value = 1;
    items.clear();
    displayItems.clear();
    authors.clear();
    subjects.clear();
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }
}
