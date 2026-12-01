import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/learning_center/learning_center_admission_model.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../helpers/learning_center_helper.dart';

class LearningCenterJoinController extends GetxController {
  final UserController _userController = Get.find<UserController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final RxList<LearningCenter> publicLearningCenters = <LearningCenter>[].obs;
  final RxList<LearningCenterAdmissionModel> admissionLC = <LearningCenterAdmissionModel>[].obs;
  final joinedLearningCenter = RxList();
  final RxBool isLoading = true.obs;
  final RxBool isJoining = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchPublicLearningCenters();
  }

  Future<void> fetchPublicLearningCenters({BuildContext? context}) async {
    final userId = _userController.userData.value?.id ?? 'xxx';
    try {
      isLoading.value = true;
      final centers = await LearningCenterHelper.getPublicLearningCenters();
      centers.sort((a, b) => (a.name).compareTo(b.name));

      publicLearningCenters.assignAll(centers);

      QuerySnapshot admissionSnapshot = await dbRefs.learningCenterAdmissionRef.where('user_id', isEqualTo: userId).get();
      admissionLC.value = admissionSnapshot.docs.map((doc) => LearningCenterAdmissionModel.fromFirestore(doc)).toList();

      joinedLearningCenter.value = [...admissionLC.map((e) => e.learningCenterId)];
    } catch (e) {
      if (context != null && context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_fetch_learning_centers').toSentenceCase());
      }
      debugPrint('Error fetching public learning centers: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> joinLearningCenter(String learningCenterId, BuildContext context) async {
    final userId = _userController.userData.value?.id ?? 'xxx';

    // Check if already joined locally
    if (joinedLearningCenter.contains(learningCenterId)) {
      if (context.mounted) {
        AppSnackbar.warning(context, AppHelper.translate('already_joined_learning_center').toSentenceCase());
      }
      return;
    }

    // Prevent duplicate clicks during operation
    if (isJoining.value) return;

    try {
      isJoining.value = true;
      // Optimistically update UI

      final success = await LearningCenterHelper.joinLearningCenter(learningCenterId, userId);
      if (success && context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('joined_learning_center_successfully').toSentenceCase());
        joinedLearningCenter.add(learningCenterId);
      } else if (context.mounted) {
        AppSnackbar.info(context, AppHelper.translate('already_joined_learning_center').toSentenceCase());
      }
    } catch (e) {
      // Revert local update on failure
      joinedLearningCenter.remove(learningCenterId);
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_join_learning_center').toSentenceCase());
      }
      debugPrint('Error joining learning center: $e');
    } finally {
      isJoining.value = false;
    }
  }
}

class LearningCenterJoinScreen extends StatefulWidget {
  const LearningCenterJoinScreen({super.key});

  @override
  State<LearningCenterJoinScreen> createState() => _LearningCenterJoinScreenState();
}

class _LearningCenterJoinScreenState extends State<LearningCenterJoinScreen> {
  final LearningCenterJoinController _controller = Get.put(LearningCenterJoinController());

  @override
  void initState() {
    super.initState();
    _controller.fetchPublicLearningCenters(context: context);
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<LearningCenterJoinController>();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(Remix.close_line),
        ),
        title: Text(
          AppHelper.translate('join_learning_center').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: Obx(
        () => _controller.isLoading.value
            ? LoadingAnimationWidget()
            : _controller.publicLearningCenters.isEmpty
            ? Center(
                child: Text(
                  AppHelper.translate('no_public_learning_centers_found').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  ),
                ),
              )
            : ListView.builder(
                padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                itemCount: _controller.publicLearningCenters.length,
                itemBuilder: (context, index) {
                  final learningCenter = _controller.publicLearningCenters[index];

                  return Obx(
                    () {
                      final isJoined = _controller.joinedLearningCenter.contains(learningCenter.id);
                      return Container(
                        margin: EdgeInsets.only(bottom: kSpacing),
                        decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
                        child: ListTile(
                          contentPadding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 16 : 12, vertical: 8),
                          leading: ((learningCenter.image ?? '') != '')
                              ? ImageWidget(
                                  borderRadius: 5,
                                  width: 50,
                                  height: 50,
                                  imageUrl: learningCenter.image!,
                                )
                              : Image.asset(
                                  'assets/images/learning_center.png',
                                  width: 50,
                                  height: 50,
                                ),
                          title: Text(
                            learningCenter.name,
                            style: Theme.of(context).textTheme.bodySmall!.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
                            ),
                          ),
                          subtitle: Text(
                            learningCenter.visibility?.toUpperCase() ?? AppHelper.translate('unknown').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodySmall!.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 12,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),
                          trailing: DynamicButton(
                            backgroundColor: isJoined ? Theme.of(context).colorScheme.onSurface.withOpacity(0.3) : Theme.of(context).colorScheme.primary,
                            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                            onTap: _controller.isJoining.value || isJoined ? null : () => _controller.joinLearningCenter(learningCenter.id!, context),
                            builder: (isHovered) => Text(
                              isJoined ? AppHelper.translate('joined').toTitleCase() : AppHelper.translate('join').toTitleCase(),
                              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                                fontSize: 13,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}
