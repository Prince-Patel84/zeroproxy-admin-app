import 'dart:async';
import 'dart:io';

/// Classifies any caught exception into a clean, user-friendly message.
///
/// Usage:
///   catch (e) {
///     setState(() => _error = NetworkErrorHandler.parse(e));
///   }
class NetworkErrorHandler {
  NetworkErrorHandler._();

  static String parse(Object e) {
    if (e is SocketException || e is HandshakeException) {
      return 'Cannot reach server.\nMake sure you are connected to the ZeroProxy Wi-Fi.';
    }
    if (e is TimeoutException) {
      return 'Request timed out.\nThe server may be busy or unreachable.';
    }
    if (e is HttpException) {
      return 'Server returned an error.\nPlease try again.';
    }
    if (e is FormatException) {
      return 'Received an unexpected response from the server.';
    }
    if (e is TlsException || e.toString().contains('CERTIFICATE')) {
      return 'Security error: TLS certificate mismatch.\nEnsure you are on the correct network.';
    }
    // Fallback — strip noisy internal prefixes before showing
    final raw = e.toString();
    if (raw.contains('Exception: ')) {
      return raw.split('Exception: ').last.trim();
    }
    return 'An unexpected error occurred.\nPlease try again.';
  }
}
