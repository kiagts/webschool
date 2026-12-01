import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';

import '../components/drawer.dart';
import '../components/header.dart';

class MainWrapper extends StatefulWidget {
  final Widget child;
  final GoRouterState state;

  const MainWrapper({super.key, required this.child, required this.state});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  final InstitutionSettingController schoolSettingController = Get.put(InstitutionSettingController());
  ValueNotifier<bool> isPageReady = ValueNotifier(false);
  Duration pageDelay = Duration(milliseconds: 500);
  String _lastRoute = '';

  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  void _toggleDrawer() {
    if (scaffoldKey.currentState?.isDrawerOpen ?? false) {
      scaffoldKey.currentState?.closeDrawer();
    } else {
      scaffoldKey.currentState?.openDrawer();
    }
  }

  @override
  void didUpdateWidget(covariant MainWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_lastRoute != widget.state.uri.toString()) {
      isPageReady.value = false;
      Future.delayed(pageDelay, () => isPageReady.value = true);
      _lastRoute = widget.state.uri.toString();
    }
  }

  @override
  void initState() {
    super.initState();
    Future.delayed(pageDelay, () => isPageReady.value = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: Colors.white,
      drawer: DrawerMenu(onToggleDrawer: _toggleDrawer, activeUrl: widget.state.uri.toString()),
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: isPageReady,
          builder: (context, value, child) {
            return NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverAppBar(
                  floating: true,
                  pinned: true,
                  automaticallyImplyLeading: false,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  surfaceTintColor: Colors.white,
                  scrolledUnderElevation: 0,
                  title: Header(onToggleDrawer: _toggleDrawer, activeUrl: widget.state.uri.toString()),
                ),
              ],
              body: value ? widget.child : SizedBox(),
            );
          },
        ),
      ),
    );
  }
}
