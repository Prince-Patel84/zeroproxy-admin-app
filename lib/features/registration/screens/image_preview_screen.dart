import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../widgets/face_painter.dart';

class ImagePreviewScreen extends StatelessWidget {
  final File image;
  final List<Face> faces;
  final Size imageSize;
  final bool isFrontCamera;

  const ImagePreviewScreen({
    super.key,
    required this.image,
    required this.faces,
    required this.imageSize,
    required this.isFrontCamera,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final displayedWidth = constraints.maxWidth;
        final displayedHeight =
            displayedWidth * imageSize.height / imageSize.width;

        return SizedBox(
          width: displayedWidth,
          height: displayedHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.file(image, fit: BoxFit.contain),
              if (faces.isNotEmpty)
                CustomPaint(
                  painter: FacePainter(faces, imageSize, isFrontCamera),
                ),
            ],
          ),
        );
      },
    );
  }
}
