import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/secure_http_client.dart';
import '../../../core/network/network_error_handler.dart';
import '../../../shared/widgets/offline_banner.dart';

class LiveSessionScreen extends StatefulWidget {
  const LiveSessionScreen({super.key});

  @override
  State<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends State<LiveSessionScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _sessionData;
  String? _error;
  // Separate flag for mid-poll errors (keeps existing data visible)
  String? _pollingError;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fetchSessionData();
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (mounted) {
        _fetchSessionData();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchSessionData() async {
    // Set loading to true only on the first fetch
    if (_sessionData == null) {
      setState(() => _isLoading = true);
    }

    try {
      final client = await SecureHttpClient.create();
      final response = await client
          .get(
            Uri.parse('${AppConfig.serverUrl}/live-session'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 5));

      if (!mounted) return;

      if (response.statusCode == 200) {
        setState(() {
          _sessionData = jsonDecode(response.body);
          _error = null;
          _pollingError = null;
        });
      } else {
        final msg =
            'Server error (${response.statusCode}). Pull down to retry.';
        setState(() {
          if (_sessionData == null) {
            _error = msg;
          } else {
            _pollingError = msg;
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      final msg = NetworkErrorHandler.parse(e);
      setState(() {
        if (_sessionData == null) {
          _error = msg; // No data yet — show full error screen
        } else {
          _pollingError = msg; // Already have data — show banner only
        }
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = _sessionData?['session'];
    final attendance = _sessionData?['attendance'];
    final bool isSessionActive = _sessionData?['active'] ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Live Session')),
      body: Column(
        children: [
          // Offline banner — shown when polling fails but data already exists
          if (_pollingError != null)
            OfflineBanner(message: _pollingError!, onRetry: _fetchSessionData),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? NetworkErrorState(
                    message: _error!,
                    onRetry: _fetchSessionData,
                  )
                : !isSessionActive
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.watch_later_outlined,
                          size: 80,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No Active Session',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            fontSize: 24,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Start a session to view live attendance.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Back to Dashboard'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _fetchSessionData,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Course: ${session?['courseId'] ?? 'N/A'}',
                                  style: theme.textTheme.headlineLarge
                                      ?.copyWith(fontSize: 22),
                                ),
                                const SizedBox(height: 12),
                                _buildInfoRow(
                                  theme,
                                  Icons.calendar_today_outlined,
                                  'Date',
                                  session?['date'] ?? 'N/A',
                                ),
                                _buildInfoRow(
                                  theme,
                                  Icons.access_time_outlined,
                                  'Start Time',
                                  session?['startTime'] ?? 'N/A',
                                ),
                                const Divider(height: 24),
                                _buildInfoRow(
                                  theme,
                                  Icons.groups_outlined,
                                  'Total Attendance',
                                  attendance?['total']?.toString() ?? '0',
                                  isHighlight: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Attendance Records',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            fontSize: 20,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (attendance?['records'] == null ||
                            attendance['records'].isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 32.0),
                            child: Center(
                              child: Text('No attendance marked yet.'),
                            ),
                          )
                        else
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: attendance['records'].length,
                            itemBuilder: (context, index) {
                              final records = List.from(
                                attendance['records'],
                              ).reversed.toList();
                              final record = records[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: theme.colorScheme.primary
                                        .withValues(alpha: 0.1),
                                    child: Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    'Student ID: ${record['studentId']}',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontSize: 16),
                                  ),
                                  subtitle: Text(
                                    'Marked at: ${DateFormat('HH:mm:ss').format(DateTime.parse(record['timestamp']))}',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    ThemeData theme,
    IconData icon,
    String label,
    String value, {
    bool isHighlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: isHighlight
                ? theme.colorScheme.secondary
                : theme.textTheme.bodyMedium?.color,
          ),
          const SizedBox(width: 8),
          Text(
            '$label:',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
                color: isHighlight
                    ? theme.colorScheme.secondary
                    : theme.textTheme.bodyMedium?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
