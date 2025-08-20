import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class ImageNetworkWidget extends StatelessWidget {
  final String imageUrl;
  final bool circularLoading;
  final double? circularSize;
  final double? simmerHeight;
  const ImageNetworkWidget({super.key, required this.imageUrl, this.circularLoading = false, this.circularSize, this.simmerHeight});

  @override
  Widget build(BuildContext context) {
    return imageUrl == ''
        ? const SizedBox()
        : (kIsWeb
              ? Image(image: NetworkImage(imageUrl), fit: BoxFit.cover, errorBuilder: (context, error, stackTrace) => const Icon(Icons.error))
              : CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => !circularLoading ? SizedBox(height: simmerHeight, child: const ShimmerLoading()) : ImageCircularLoader(circularSize: circularSize),
                  useOldImageOnUrlChange: true,
                  errorWidget: (context, url, error) => const Icon(Icons.error),
                  fadeInCurve: Curves.easeIn,
                  fadeInDuration: const Duration(milliseconds: 1600),
                ));
  }
}

class ShimmerLoading extends StatelessWidget {
  const ShimmerLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.withOpacity(0.3),
      highlightColor: Colors.grey.withOpacity(0.5),
      child: Container(
        color: Colors.grey.withOpacity(0.5),
      ),
    );
  }
}

class ImageCircularLoader extends StatelessWidget {
  final double? circularSize;
  const ImageCircularLoader({super.key, this.circularSize});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: circularSize ?? 20,
        height: circularSize ?? 20,
        child: CircularProgressIndicator(
          color: Theme.of(context).colorScheme.primary,
          strokeWidth: 2,
        ),
      ),
    );
  }
}
