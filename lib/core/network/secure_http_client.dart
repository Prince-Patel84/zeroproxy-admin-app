import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

class SecureHttpClient {
  static Future<http.Client> create() async {
    final certBytes = await rootBundle.load('assets/certs/server.crt');
    final securityContext = SecurityContext(withTrustedRoots: false)
      ..setTrustedCertificatesBytes(certBytes.buffer.asUint8List());
    final httpClient = HttpClient(context: securityContext);
    return IOClient(httpClient);
  }
}