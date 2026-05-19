import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:flutter/material.dart';

// This is a data class, no UI changes needed here.
class CroppedFace {
  final img.Image image;
  final Uint8List bytes;

  CroppedFace(this.image, this.bytes);
}

class CroppedFacesForm extends StatelessWidget {
  final List<CroppedFace> croppedFaces;
  final TextEditingController studentIdController;
  final TextEditingController passwordController;
  final VoidCallback onSubmit;
  final bool showPassword;
  final VoidCallback togglePassword;

  const CroppedFacesForm({
    super.key,
    required this.croppedFaces,
    required this.studentIdController,
    required this.passwordController,
    required this.onSubmit,
    required this.showPassword,
    required this.togglePassword,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Display for the cropped face images
        if (croppedFaces.isNotEmpty) ...[
          const SizedBox(height: 16),
          Center(
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: theme.colorScheme.primary, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withOpacity(0.2),
                    blurRadius: 15,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 45,
                backgroundImage: MemoryImage(croppedFaces.first.bytes),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],

        // Student ID text field
        TextFormField(
          controller: studentIdController,
          decoration: InputDecoration(
            labelText: 'Student ID',
            hintText: 'e.g. 202301',
            prefixIcon: const Icon(Icons.badge_outlined),
            filled: true,
            fillColor: theme.colorScheme.surfaceVariant.withOpacity(0.3),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 16),

        // Password text field
        TextFormField(
          controller: passwordController,
          obscureText: !showPassword,
          decoration: InputDecoration(
            labelText: 'Password',
            hintText: 'Enter student password',
            prefixIcon: const Icon(Icons.lock_outline),
            filled: true,
            fillColor: theme.colorScheme.surfaceVariant.withOpacity(0.3),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            suffixIcon: IconButton(
              icon: Icon(
                showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: togglePassword,
            ),
          ),
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 32),

        // Submit button
        FilledButton.icon(
          onPressed: onSubmit,
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text(
            'Complete Registration',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}
