import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:http/http.dart';

import '../../../core/network/secure_http_client.dart';
import '../../../services/ml/recognizer.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/screens/success_screen.dart';
import 'image_preview_screen.dart';
import 'cropped_faces_form.dart';

class RegistrationScreen extends StatefulWidget {
  final String title;
  const RegistrationScreen({super.key, required this.title});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  // --- STATE VARIABLES (UNCHANGED) ---
  late ImagePicker imagePicker;
  late FaceDetector faceDetector;
  File? _image;
  Size _imageSize = Size.zero;
  late Recognizer recognizer;
  List<Face> _faces = [];
  List<CroppedFace> _croppedFaces = [];
  List<List<double>> _faceEmbeddings = [];
  late TextEditingController studentIdController;
  late TextEditingController passwordController;
  bool _isProcessing = false;
  final bool _isFrontCamera = false;
  bool _showPassword = false;

  // --- LOGIC (ALL UNCHANGED) ---
  @override
  void initState() {
    super.initState();
    imagePicker = ImagePicker();
    studentIdController = TextEditingController();
    passwordController = TextEditingController();
    final options = FaceDetectorOptions(
      enableLandmarks: true,
      enableContours: true,
      performanceMode: FaceDetectorMode.accurate,
    );
    faceDetector = FaceDetector(options: options);
    recognizer = Recognizer();
    recognizer.loadModel();
  }

  @override
  void dispose() {
    studentIdController.dispose();
    passwordController.dispose();
    faceDetector.close();
    recognizer.close();
    super.dispose();
  }

  Future<void> captureAndDetect() async {
    // This function's logic remains the same
    try {
      setState(() {
        _isProcessing = true;
      });
      final File? capturedImage = await ImagePicker()
          .pickImage(source: ImageSource.camera)
          .then((file) => file != null ? File(file.path) : null);
      if (capturedImage == null) {
        setState(() {
          _isProcessing = false;
        });
        return;
      }
      final inputImage = InputImage.fromFilePath(capturedImage.path);
      final faces = await faceDetector.processImage(inputImage);
      if (faces.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No face detected in the image.")),
        );
        setState(() {
          _isProcessing = false;
        });
        return;
      }
      final decodedImage = await decodeImageFromList(
        await capturedImage.readAsBytes(),
      );
      final cropped = await cropFaces(
        capturedImage,
        faces,
        isFrontCamera: _isFrontCamera,
      );
      final List<List<double>> embeddings = [];
      for (final faceImg in cropped) {
        final embedding = recognizer.imageToEmbedding(faceImg.image);
        embeddings.add(embedding);
      }
      setState(() {
        _image = capturedImage;
        _faces = faces;
        _imageSize = Size(
          decodedImage.width.toDouble(),
          decodedImage.height.toDouble(),
        );
        _croppedFaces = cropped;
        _faceEmbeddings = embeddings;
        _isProcessing = false;
      });
    } catch (e) {
      print('Error in captureAndDetect: $e');
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> sendDataToServer({
    required String studentId,
    required String password,
    required File imageFile,
    required List<List<double>> faceEmbeddings,
  }) async {
    // This function's logic remains the same
    setState(() {
      _isProcessing = true;
    });
    final url = Uri.parse('${AppConfig.serverUrl}/register-user');
    final request = MultipartRequest('POST', url)
      ..fields['student_id'] = studentId
      ..fields['password'] = password
      ..fields['embeddings'] = jsonEncode(faceEmbeddings)
      ..files.add(await MultipartFile.fromPath('image', imageFile.path));
    try {
      final client = await SecureHttpClient.create();
      final streamedResponse = await client.send(request);
      final response = await Response.fromStream(streamedResponse);
      final responseData = jsonDecode(response.body);
      if (!mounted) return;
      if (response.statusCode == 200) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) =>
                SuccessScreen(isUpdate: responseData['isUpdate'] ?? false),
          ),
        );
        _resetForm();
      } else {
        throw Exception(
          responseData['message'] ?? "Failed: ${response.reasonPhrase}",
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  void _resetForm() {
    setState(() {
      studentIdController.clear();
      passwordController.clear();
      _image = null;
      _faces.clear();
      _croppedFaces.clear();
      _faceEmbeddings.clear();
    });
  }

  // --- UI REFACTORED FOR LIGHT THEME ---
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasFaces = _croppedFaces.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 32.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // STEP 1 HEADER
                Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: hasFaces
                          ? Colors.green
                          : theme.colorScheme.primary,
                      child: Icon(
                        hasFaces ? Icons.check : Icons.looks_one,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Step 1: Capture Face',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Image display area (Premium Dropzone Vibe)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  decoration: BoxDecoration(
                    color: _image == null
                        ? theme.colorScheme.surfaceVariant.withOpacity(0.3)
                        : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: _image == null
                        ? Border.all(
                            color: theme.colorScheme.outline.withOpacity(0.5),
                            width: 2,
                            style: BorderStyle.solid,
                          )
                        : null,
                    boxShadow: _image != null
                        ? [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ]
                        : [],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: _image != null
                          ? FutureBuilder<Size>(
                              future: _getImageSize(_image!),
                              builder: (context, snapshot) {
                                if (!snapshot.hasData) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                return ImagePreviewScreen(
                                  image: _image!,
                                  faces: _faces,
                                  imageSize: snapshot.data!,
                                  isFrontCamera: _isFrontCamera,
                                );
                              },
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primaryContainer
                                        .withOpacity(0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.face_retouching_natural,
                                    size: 48,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No face captured yet',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tap the button below to take a picture',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Capture Action Button
                FilledButton.tonalIcon(
                  onPressed: _isProcessing ? null : captureAndDetect,
                  icon: Icon(
                    _image == null ? Icons.camera_alt : Icons.cameraswitch,
                  ),
                  label: Text(
                    _image == null ? "Capture Student Image" : "Retake Photo",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 48),

                // Registration Form (Step 2)
                AnimatedSize(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.fastOutSlowIn,
                  child: hasFaces
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: theme.colorScheme.primary,
                                  child: const Icon(
                                    Icons.looks_two,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Step 2: Student Details',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Card(
                              elevation: 0,
                              color: theme.colorScheme.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                                side: BorderSide(
                                  color: theme.colorScheme.outline.withOpacity(
                                    0.2,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: CroppedFacesForm(
                                  croppedFaces: _croppedFaces,
                                  studentIdController: studentIdController,
                                  passwordController: passwordController,
                                  showPassword: _showPassword,
                                  togglePassword: () => setState(
                                    () => _showPassword = !_showPassword,
                                  ),
                                  onSubmit: () async {
                                    if (_image == null ||
                                        studentIdController.text.isEmpty ||
                                        passwordController.text.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            "Please fill all fields and capture an image.",
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    await sendDataToServer(
                                      studentId: studentIdController.text,
                                      password: passwordController.text,
                                      imageFile: _image!,
                                      faceEmbeddings: _faceEmbeddings,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),

          // Loading Overlay
          if (_isProcessing)
            Container(
              color: theme.colorScheme.surface.withOpacity(0.8),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 16),
                      Text(
                        'Processing...',
                        style: TextStyle(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --- HELPER FUNCTIONS (UNCHANGED) ---
  Future<List<CroppedFace>> cropFaces(
    File imageFile,
    List<Face> faces, {
    required bool isFrontCamera,
  }) async {
    final bytes = await imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final originalImage = frame.image;
    final imageWidth = originalImage.width.toDouble();
    final imageHeight = originalImage.height.toDouble();
    List<CroppedFace> cropped = [];
    for (var face in faces) {
      Rect rect = face.boundingBox;
      if (isFrontCamera) {
        rect = Rect.fromLTWH(
          (imageWidth - rect.right).clamp(0, imageWidth),
          rect.top.clamp(0, imageHeight),
          rect.width.clamp(1, imageWidth),
          rect.height.clamp(1, imageHeight),
        );
      }
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        originalImage,
        Rect.fromLTWH(
          rect.left.clamp(0, imageWidth),
          rect.top.clamp(0, imageHeight),
          rect.width.clamp(1, imageWidth - rect.left),
          rect.height.clamp(1, imageHeight - rect.top),
        ),
        Rect.fromLTWH(0, 0, rect.width, rect.height),
        Paint(),
      );
      final picture = recorder.endRecording();
      final croppedUiImage = await picture.toImage(
        rect.width.toInt(),
        rect.height.toInt(),
      );
      final byteData = await croppedUiImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      final Uint8List imgBytes = byteData!.buffer.asUint8List();
      final decoded = img.decodeImage(imgBytes);
      if (decoded != null) {
        cropped.add(CroppedFace(decoded, imgBytes));
      }
    }
    return cropped;
  }

  Future<Size> _getImageSize(File imageFile) async {
    final decodedImage = await decodeImageFromList(
      await imageFile.readAsBytes(),
    );
    return Size(decodedImage.width.toDouble(), decodedImage.height.toDouble());
  }
}
