import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart' as loading;

class LoadingAnimationWidget extends StatelessWidget {
  final double? height;
  const LoadingAnimationWidget({super.key, this.height});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: loading.LoadingAnimationWidget.threeArchedCircle(color: Theme.of(context).colorScheme.primary, size: height ?? 36),
    );
  }
}
