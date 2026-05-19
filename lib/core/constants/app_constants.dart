/// Application-wide configuration constants for the ZeroProxy Admin App.
///
/// Before running this app:
/// 1. Set [serverUrl] to your Raspberry Pi's IP address on the local network.
/// 2. Set [adminToken] to match the ADMIN_TOKEN value in your server's .env file.
/// 3. Set [adminPassword] to the local UI password you want to use for sensitive actions.
class AppConfig {
  /// The base HTTPS URL of the ZeroProxy attendance server.
  /// Default is the Pi's static LAN IP on the ZeroProxy hotspot network.
  static const String serverUrl = 'https://172.16.0.1:8080';

  /// The shared secret token that authenticates admin app requests to the server.
  /// Must match the ADMIN_TOKEN value in the server's .env file.
  static const String adminToken = 'CHANGE_ME_BEFORE_RUNNING';

  /// Local UI password for protecting sensitive admin actions (e.g. deleting students).
  /// This is a client-side check only — set it to whatever you like.
  static const String adminPassword = 'CHANGE_ME_BEFORE_RUNNING';
}
