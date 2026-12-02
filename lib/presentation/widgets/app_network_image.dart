import 'package:flutter/material.dart';

// Agrupa tamaños cercanos para reutilizar la caché de Flutter y evita decodificar
// una portada completa para una miniatura. Conserva la proporción de la imagen.
int imageDecodeWidth(BuildContext context, double logicalWidth) {
  final pixels = logicalWidth * MediaQuery.devicePixelRatioOf(context);
  return ((pixels / 64).ceil() * 64).clamp(64, 1200);
}

ImageProvider resizedNetworkImage(
  BuildContext context,
  String url,
  double width,
) {
  return ResizeImage.resizeIfNeeded(
    imageDecodeWidth(context, width),
    null,
    NetworkImage(url),
  );
}

class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.errorBuilder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final targetWidth =
            width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : 240);
        return Image.network(
          url,
          width: width,
          height: height,
          fit: fit,
          cacheWidth: imageDecodeWidth(context, targetWidth),
          errorBuilder: errorBuilder,
        );
      },
    );
  }
}
