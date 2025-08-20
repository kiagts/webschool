import 'package:go_router/go_router.dart';

class NavigationService {
  late GoRouter router;

  NavigationService(GoRouter goRouter) {
    router = goRouter;
  }

  void navigateTo(String routeName) {
    router.push(routeName);
  }

  void replaceTo(String routeName) {
    router.go(routeName);
  }

  void goBack() {
    router.pop();
  }
}
