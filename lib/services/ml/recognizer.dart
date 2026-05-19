import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class Recognizer {
  late Interpreter interpreter;
  late InterpreterOptions _interpreterOptions;

  static const int WIDTH = 160;
  static const int HEIGHT = 160;
  static const int LENGTH = 512;
  static const int CHANNELS = 3;

  String get modelName => 'assets/face_net.tflite'; // Update model path

  Recognizer({int? numThreads}) {
    _interpreterOptions = InterpreterOptions();
    if (numThreads != null) {
      _interpreterOptions.threads = numThreads;
    }
    loadModel();
  }

  Future<void> loadModel() async {
    try {
      interpreter = await Interpreter.fromAsset(modelName, options: _interpreterOptions);
      print('✅ Model loaded: $modelName');
    } catch (e) {
      print('❌ Failed to load interpreter: $e');
    }
  }

  /// Convert input image to normalized Float32List tensor shape [1,128,128,3]
  Float32List imageToInput(img.Image inputImage) {
    // Resize to 128x128
    final img.Image resized = img.copyResize(inputImage, width: WIDTH, height: HEIGHT);

    final Float32List input = Float32List(WIDTH * HEIGHT * CHANNELS);

    int pixelIndex = 0;
    for (int y = 0; y < HEIGHT; y++) {
      for (int x = 0; x < WIDTH; x++) {
        final pixel = resized.getPixel(x, y);

        // Normalize pixel values from [0,255] to [-1,1]
        input[pixelIndex++] = ((pixel.r) / 127.5) - 1.0;
        input[pixelIndex++] = ((pixel.g) / 127.5) - 1.0;
        input[pixelIndex++] = ((pixel.b) / 127.5) - 1.0;
      }
    }

    return input;
  }

  /// Run inference and get embedding [128]
  List<double> imageToEmbedding(img.Image inputImage) {
    final input = imageToInput(inputImage);

    // Output buffer: shape [1, LENGTH]
    final output = List.filled(1 * LENGTH, 0.0).reshape([1, LENGTH]);

    interpreter.run(input.reshape([1, HEIGHT, WIDTH, CHANNELS]), output);

    // Return LENGTH-d embedding
    return List<double>.from(output[0]);
  }

  void close() {
    interpreter.close();
  }
}
