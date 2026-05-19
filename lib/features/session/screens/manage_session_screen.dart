import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/secure_http_client.dart';
import '../../../core/network/network_error_handler.dart';
import '../../../shared/widgets/offline_banner.dart';

class ManageSessionScreen extends StatefulWidget {
  const ManageSessionScreen({super.key});

  @override
  State<ManageSessionScreen> createState() => _ManageSessionScreenState();
}

class _ManageSessionScreenState extends State<ManageSessionScreen>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  Map<String, dynamic>? _attendanceData;
  String? _error;
  String? _pollingError;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetchAttendanceData();
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) _fetchAttendanceData();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _fetchAttendanceData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchAttendanceData() async {
    if (_attendanceData == null) {
      setState(() => _isLoading = true);
    }
    try {
      final client = await SecureHttpClient.create();
      final response = await client
          .get(
            Uri.parse('${AppConfig.serverUrl}/view-attendance'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _attendanceData = data;
          _error = null;
          _pollingError = null;
        });
      } else {
        final msg =
            'Server error (${response.statusCode}). Pull down to retry.';
        setState(() {
          if (_attendanceData == null) {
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
        if (_attendanceData == null) {
          _error = msg;
        } else {
          _pollingError = msg;
        }
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  Future<void> _deleteSession(dynamic sessionId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Session?'),
        content: const Text(
          'Are you sure you want to delete this session and all recorded attendance?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final client = await SecureHttpClient.create();
      final response = await client
          .post(
            Uri.parse('${AppConfig.serverUrl}/admin/delete-session'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'token': AppConfig.adminToken, 'sessionId': sessionId}),
          )
          .timeout(const Duration(seconds: 8));
      final data = jsonDecode(response.body);
      if (data['success']) {
        _showSuccessSnackBar(data['message']);
        _fetchAttendanceData();
      } else {
        _showErrorSnackBar(data['message']);
      }
    } catch (e) {
      _showErrorSnackBar(NetworkErrorHandler.parse(e));
    }
  }

  Future<void> _addStudentToSession(dynamic sessionId) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Student Manually'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Student ID',
            hintText: 'e.g., 2024CS01',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (confirmed != true || controller.text.trim().isEmpty) return;

    try {
      final client = await SecureHttpClient.create();
      final response = await client.post(
        Uri.parse('${AppConfig.serverUrl}/admin/add-attendance'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'token': AppConfig.adminToken,
          'sessionId': sessionId,
          'studentId': controller.text.trim(),
        }),
      );
      final data = jsonDecode(response.body);
      if (data['success']) {
        _showSuccessSnackBar(data['message']);
        _fetchAttendanceData();
      } else {
        _showErrorSnackBar(data['message']);
      }
    } catch (e) {
      _showErrorSnackBar('Network Error: $e');
    }
  }

  Future<void> _removeStudentFromSession(
    dynamic sessionId,
    String studentId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Student?'),
        content: Text(
          'Are you sure you want to remove $studentId from this session?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final client = await SecureHttpClient.create();
      final response = await client.post(
        Uri.parse('${AppConfig.serverUrl}/admin/delete-attendance-record'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'token': AppConfig.adminToken,
          'sessionId': sessionId,
          'studentId': studentId,
        }),
      );
      final data = jsonDecode(response.body);
      if (data['success']) {
        _showSuccessSnackBar(data['message']);
        _fetchAttendanceData();
      } else {
        _showErrorSnackBar(data['message']);
      }
    } catch (e) {
      _showErrorSnackBar('Network Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final courses = _attendanceData?['courses'] as List?;

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Sessions')),
      body: Column(
        children: [
          if (_pollingError != null)
            OfflineBanner(
              message: _pollingError!,
              onRetry: _fetchAttendanceData,
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? NetworkErrorState(
                    message: _error!,
                    onRetry: _fetchAttendanceData,
                  )
                : courses == null || courses.isEmpty
                ? const Center(child: Text('No attendance data available.'))
                : RefreshIndicator(
                    onRefresh: _fetchAttendanceData,
                    color: Theme.of(context).colorScheme.primary,
                    backgroundColor: theme.colorScheme.surface,
                    strokeWidth: 3.0,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: courses.length,
                      itemBuilder: (context, courseIndex) {
                        final course = courses[courseIndex];
                        final courseId = course['courseId'];
                        final sessions = course['sessions'] as List? ?? [];

                        return Card(
                          margin: const EdgeInsets.only(bottom: 16),
                          elevation: 4,
                          shadowColor: Colors.black12,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: theme.colorScheme.outline.withAlpha(26),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Theme(
                              data: theme.copyWith(
                                dividerColor: Colors.transparent,
                              ),
                              child: ExpansionTile(
                                backgroundColor: theme
                                    .colorScheme
                                    .surfaceContainerHighest
                                    .withAlpha(26),
                                collapsedBackgroundColor:
                                    theme.colorScheme.surface,
                                tilePadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 8,
                                ),
                                leading: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.library_books,
                                    color: theme.colorScheme.onPrimaryContainer,
                                  ),
                                ),
                                title: Text(
                                  courseId,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme
                                              .colorScheme
                                              .secondaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          'Total Sessions: ${sessions.length}',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                children: [
                                  const Divider(height: 1),
                                  if (sessions.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Column(
                                        children: [
                                          Icon(
                                            Icons.inbox_outlined,
                                            size: 48,
                                            color: theme.colorScheme.outline,
                                          ),
                                          const SizedBox(height: 16),
                                          Text(
                                            'No sessions recorded yet.',
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(
                                                  color: theme
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    ListView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: sessions.length,
                                      itemBuilder: (context, sessionIndex) {
                                        final session = sessions[sessionIndex];
                                        final sessionId = session['sessionId'];
                                        final date = session['date'];
                                        final time = session['time'];
                                        final records =
                                            session['records'] as List? ?? [];

                                        // Sort records by timestamp internally
                                        records.sort(
                                          (a, b) => a['timestamp'].compareTo(
                                            b['timestamp'],
                                          ),
                                        );

                                        return Container(
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme.surface,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            border: Border.all(
                                              color: theme.colorScheme.outline
                                                  .withAlpha(51),
                                            ),
                                          ),
                                          child: ExpansionTile(
                                            tilePadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: 4,
                                                ),
                                            title: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons.calendar_month,
                                                      color: theme
                                                          .colorScheme
                                                          .primary,
                                                      size: 20,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      date,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons.access_time,
                                                      color: theme
                                                          .colorScheme
                                                          .secondary,
                                                      size: 20,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      time,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                            subtitle: Text(
                                              '${records.length} students present',
                                            ),
                                            trailing: IconButton(
                                              icon: Icon(
                                                Icons.delete_outline,
                                                color: theme.colorScheme.error,
                                              ),
                                              tooltip: 'Delete Session',
                                              onPressed: () =>
                                                  _deleteSession(sessionId),
                                            ),
                                            children: [
                                              const Divider(height: 1),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8.0,
                                                      vertical: 4.0,
                                                    ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.end,
                                                  children: [
                                                    TextButton.icon(
                                                      onPressed: () =>
                                                          _addStudentToSession(
                                                            sessionId,
                                                          ),
                                                      icon: const Icon(
                                                        Icons.person_add,
                                                      ),
                                                      label: const Text(
                                                        'Add Student',
                                                      ),
                                                      style:
                                                          TextButton.styleFrom(
                                                            foregroundColor:
                                                                theme
                                                                    .colorScheme
                                                                    .primary,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (records.isEmpty)
                                                const Padding(
                                                  padding: EdgeInsets.all(16.0),
                                                  child: Text(
                                                    'No students present.',
                                                  ),
                                                )
                                              else
                                                ListView.separated(
                                                  shrinkWrap: true,
                                                  physics:
                                                      const NeverScrollableScrollPhysics(),
                                                  itemCount: records.length,
                                                  separatorBuilder:
                                                      (context, index) =>
                                                          const Divider(
                                                            height: 1,
                                                          ),
                                                  itemBuilder: (context, studentIndex) {
                                                    final record =
                                                        records[studentIndex];
                                                    final studentId =
                                                        record['studentId'];
                                                    final timestampStr =
                                                        record['timestamp'];
                                                    final parsedDate =
                                                        DateTime.tryParse(
                                                          timestampStr,
                                                        );
                                                    final formattedTime =
                                                        parsedDate != null
                                                        ? DateFormat(
                                                            'hh:mm a',
                                                          ).format(parsedDate)
                                                        : 'Unknown Time';

                                                    return ListTile(
                                                      leading: CircleAvatar(
                                                        backgroundColor: theme
                                                            .colorScheme
                                                            .primaryContainer,
                                                        child: Icon(
                                                          Icons.person,
                                                          color: theme
                                                              .colorScheme
                                                              .onPrimaryContainer,
                                                          size: 20,
                                                        ),
                                                      ),
                                                      title: Text(
                                                        studentId,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      subtitle: Text(
                                                        'Recorded at $formattedTime',
                                                      ),
                                                      trailing: IconButton(
                                                        icon: Icon(
                                                          Icons
                                                              .remove_circle_outline,
                                                          color: theme
                                                              .colorScheme
                                                              .error,
                                                        ),
                                                        tooltip:
                                                            'Remove Student',
                                                        onPressed: () =>
                                                            _removeStudentFromSession(
                                                              sessionId,
                                                              studentId,
                                                            ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              const SizedBox(height: 8),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  const SizedBox(height: 8),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
