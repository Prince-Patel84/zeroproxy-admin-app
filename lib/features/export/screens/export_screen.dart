import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/secure_http_client.dart';
import '../../../core/network/network_error_handler.dart';
import '../../../shared/widgets/offline_banner.dart';

class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key});

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  bool _isLoading = true;
  bool _isExporting = false;
  String? _error;
  List<dynamic> _courses = [];

  // Track selected sessions by ID
  final Set<int> _selectedSessions = {};

  @override
  void initState() {
    super.initState();
    _fetchAttendanceData();
  }

  Future<void> _fetchAttendanceData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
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
        if (data['success']) {
          setState(() => _courses = data['courses'] ?? []);
        } else {
          setState(() => _error = data['message']);
        }
      } else {
        setState(
          () => _error = 'Server error (${response.statusCode}). Tap retry.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = NetworkErrorHandler.parse(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleCourse(dynamic course, bool? value) {
    setState(() {
      final sessions = course['sessions'] as List? ?? [];
      for (final session in sessions) {
        final sId = session['sessionId'] as int;
        if (value == true) {
          _selectedSessions.add(sId);
        } else {
          _selectedSessions.remove(sId);
        }
      }
    });
  }

  void _toggleSession(int sessionId, bool? value) {
    setState(() {
      if (value == true) {
        _selectedSessions.add(sessionId);
      } else {
        _selectedSessions.remove(sessionId);
      }
    });
  }

  bool _isCourseFullySelected(dynamic course) {
    final sessions = course['sessions'] as List? ?? [];
    if (sessions.isEmpty) return false;
    for (final session in sessions) {
      if (!_selectedSessions.contains(session['sessionId'] as int)) {
        return false;
      }
    }
    return true;
  }

  bool _isCoursePartiallySelected(dynamic course) {
    final sessions = course['sessions'] as List? ?? [];
    if (sessions.isEmpty) return false;
    bool hasSelected = false;
    bool hasUnselected = false;
    for (final session in sessions) {
      if (_selectedSessions.contains(session['sessionId'] as int)) {
        hasSelected = true;
      } else {
        hasUnselected = true;
      }
    }
    return hasSelected && hasUnselected;
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Future<void> _exportToGoogleSheets() async {
    if (_selectedSessions.isEmpty) {
      _showSnackBar(
        'Please select at least one session to export.',
        Colors.orange,
      );
      return;
    }

    // Determine which courses are impacted
    final impactedCourses = <String>{};
    for (final course in _courses) {
      final sessions = course['sessions'] as List? ?? [];
      for (final session in sessions) {
        if (_selectedSessions.contains(session['sessionId'])) {
          impactedCourses.add(course['courseId']);
        }
      }
    }

    setState(() => _isExporting = true);

    try {
      final client = await SecureHttpClient.create();
      int successCount = 0;

      for (final courseId in impactedCourses) {
        // Collect session IDs strictly belonging to this course
        final courseSessions =
            (_courses.firstWhere((c) => c['courseId'] == courseId)['sessions']
                    as List)
                .map((s) => s['sessionId'] as int)
                .where((id) => _selectedSessions.contains(id))
                .toList();

        final response = await client.post(
          Uri.parse('${AppConfig.serverUrl}/export-attendance'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'token': AppConfig.adminToken,
            'courseId': courseId,
            'sessionIds': courseSessions,
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success']) successCount++;
        }
      }

      if (!mounted) return;
      _showSnackBar(
        'Successfully merged & cleared data for $successCount courses.',
        Colors.green,
      );

      _selectedSessions.clear();
      _fetchAttendanceData(); // Refresh UI after database clear
    } catch (e) {
      _showSnackBar(NetworkErrorHandler.parse(e), Colors.red);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _handleCsvDownload() async {
    if (_selectedSessions.isEmpty) {
      _showSnackBar(
        'Please select at least one session to download.',
        Colors.orange,
      );
      return;
    }

    setState(() => _isExporting = true);

    try {
      final client = await SecureHttpClient.create();
      final downloadResponse = await client
          .post(
            Uri.parse('${AppConfig.serverUrl}/download-csv'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': AppConfig.adminToken,
              'sessionIds': _selectedSessions.toList(),
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (downloadResponse.statusCode != 200) {
        throw Exception('Failed to download CSV from server.');
      }

      final dir = await getTemporaryDirectory();
      final dateFormat = DateFormat('yyyy-MM-dd_HH-mm-ss');
      final fileName = 'Attendance_${dateFormat.format(DateTime.now())}.zip';
      final tempFilePath = "${dir.path}/$fileName";
      final tempFile = File(tempFilePath);

      await tempFile.writeAsBytes(downloadResponse.bodyBytes);

      final params = SaveFileDialogParams(sourceFilePath: tempFilePath);
      final finalPath = await FlutterFileDialog.saveFile(params: params);

      if (finalPath == null) throw Exception('Save cancelled by user.');

      try {
        OpenFilex.open(finalPath);
      } catch (e) {
        debugPrint("Could not open file: $e");
      }

      if (!mounted) return;
      _showSnackBar('CSV Archive Saved Successfully!', Colors.green);
    } catch (e) {
      _showSnackBar(NetworkErrorHandler.parse(e), Colors.red);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Export Sessions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchAttendanceData,
            tooltip: 'Refresh Data',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? NetworkErrorState(message: _error!, onRetry: _fetchAttendanceData)
          : _courses.isEmpty
          ? Center(
              child: Text(
                'No attendance data available to export.',
                style: theme.textTheme.titleMedium,
              ),
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withAlpha(
                      50,
                    ),
                    border: Border(
                      bottom: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Select specific sessions below to export their attendance data.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _courses.length,
                    itemBuilder: (context, index) {
                      final course = _courses[index];
                      final courseId = course['courseId'];
                      final sessions = course['sessions'] as List? ?? [];

                      if (sessions.isEmpty) return const SizedBox.shrink();

                      final isFullySelected = _isCourseFullySelected(course);
                      final isPartiallySelected = _isCoursePartiallySelected(
                        course,
                      );

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Theme(
                          data: theme.copyWith(
                            dividerColor: Colors.transparent,
                          ),
                          child: ExpansionTile(
                            initiallyExpanded: true,
                            leading: Checkbox(
                              value: isFullySelected,
                              tristate: true,
                              onChanged: (val) {
                                // If partial or false, select all. If true, unselect all.
                                _toggleCourse(
                                  course,
                                  isPartiallySelected ? true : val,
                                );
                              },
                            ),
                            title: Text(
                              courseId,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                            subtitle: Text(
                              '${sessions.length} recorded sessions',
                            ),
                            children: sessions.map((session) {
                              final sId = session['sessionId'] as int;
                              final date = session['date'];
                              final time = session['time'];
                              final records = session['records'] as List? ?? [];

                              return Container(
                                color: theme.colorScheme.surface,
                                child: CheckboxListTile(
                                  contentPadding: const EdgeInsets.only(
                                    left: 32,
                                    right: 16,
                                  ),
                                  value: _selectedSessions.contains(sId),
                                  onChanged: (val) => _toggleSession(sId, val),
                                  title: Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_month,
                                        size: 16,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        date,
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                      const SizedBox(width: 12),
                                      Icon(
                                        Icons.access_time,
                                        size: 16,
                                        color: theme.colorScheme.secondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        time,
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ],
                                  ),
                                  subtitle: Text(
                                    '${records.length} students present',
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _courses.isEmpty || _isLoading
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(10),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: _isExporting
                    ? const SizedBox(
                        height: 48,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _selectedSessions.isEmpty
                                  ? null
                                  : _handleCsvDownload,
                              icon: const Icon(Icons.download),
                              label: const Text('CSV ZIP'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: _selectedSessions.isEmpty
                                  ? null
                                  : _exportToGoogleSheets,
                              icon: const Icon(Icons.cloud_sync),
                              label: const Text('Export & Clear Docs'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                backgroundColor: Colors.green.shade700,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
    );
  }
}
