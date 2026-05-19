// lib/screens/success_screen.dart
import 'package:flutter/material.dart';

class SuccessScreen extends StatelessWidget {
  final bool isUpdate;

  const SuccessScreen({super.key, this.isUpdate = false});

  @override
  Widget build(BuildContext context) {
    Future.delayed(const Duration(seconds: 2), () {
      Navigator.pop(context);
    });

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 100),
            const SizedBox(height: 20),
            Text(
              isUpdate ? 'Student Information Updated Successfully!' : 'Student Registered Successfully!',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
