import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FacePainter extends CustomPainter {
  final List<Face> faces;
  final Size imageSize;
  final bool isFrontCamera;

  FacePainter(this.faces, this.imageSize, this.isFrontCamera);

  @override
  void paint(Canvas canvas, Size size) {
    // Paint for the bounding box (static red color)
    final boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.red;

    // Paint for the landmarks (static green color)
    final landmarkPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.green
      ..strokeWidth = 2.0;

    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    for (Face face in faces) {
      final rect = face.boundingBox;

      double left = rect.left * scaleX;
      double top = rect.top * scaleY;
      double right = rect.right * scaleX;
      double bottom = rect.bottom * scaleY;

      // Flip the coordinates horizontally if using the front camera
      if (isFrontCamera) {
        double tempLeft = left;
        left = size.width - right;
        right = size.width - tempLeft;
      }

      // Draw the red bounding box
      canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), boxPaint);

      // Draw all available landmarks
      face.landmarks.forEach((landmarkType, landmark) {
        if (landmark != null) {
          double x = landmark.position.x * scaleX;
          double y = landmark.position.y * scaleY;

          if (isFrontCamera) {
            x = size.width - x;
          }
          // Draw a green circle for each landmark
          canvas.drawCircle(Offset(x, y), 3.0, landmarkPaint);
        }
      });
    }
  }

  @override
  bool shouldRepaint(FacePainter oldDelegate) => true;
}