import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/network/secure_http_client.dart'; // Import your secure client
import '../../core/constants/app_constants.dart'; // Import serverUrl

class WifiStatusIndicator extends StatefulWidget {
  const WifiStatusIndicator({super.key});

  @override
  State<WifiStatusIndicator> createState() => _WifiStatusIndicatorState();
}

class _WifiStatusIndicatorState extends State<WifiStatusIndicator> {
  bool _isOnline = false;
  bool _isServerReachable = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkStatus();
    // Poll every 5 seconds
    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (timer) => _checkStatus(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkStatus() async {
    try {
      // Use your SecureHttpClient to handle the HTTPS connection
      final client = await SecureHttpClient.create();

      final response = await client
          .get(Uri.parse('${AppConfig.serverUrl}/wifi-status'))
          .timeout(const Duration(seconds: 3));

      if (mounted) {
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          setState(() {
            _isServerReachable = true;
            _isOnline = data['online'] == true;
          });
        } else {
          setState(() => _isServerReachable = false);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isServerReachable = false;
          _isOnline = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icon;
    String tooltip;

    if (!_isServerReachable) {
      color = Colors.grey; // Cannot connect to Pi at all
      icon = Icons.wifi_off;
      tooltip = "Server Unreachable";
    } else if (_isOnline) {
      color = Colors.green; // Pi has Internet
      icon = Icons.wifi;
      tooltip = "Pi Online";
    } else {
      color = Colors.orange; // Pi is connected to you, but has no Internet
      icon = Icons.signal_wifi_bad;
      tooltip = "Pi Offline (No Internet)";
    }

    return Tooltip(
      message: tooltip,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8.0),
        padding: const EdgeInsets.all(8.0),
        child: Icon(icon, color: color),
      ),
    );
  }
}
