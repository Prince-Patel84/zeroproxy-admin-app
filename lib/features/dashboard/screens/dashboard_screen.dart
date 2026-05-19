import 'dart:convert';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../registration/screens/registration_screen.dart';
import '../../session/screens/live_session_screen.dart';
import '../../session/screens/manage_session_screen.dart';
import '../../export/screens/export_screen.dart';
import '../../session/screens/registered_students_screen.dart';
import '../../../shared/widgets/wifi_status_indicator.dart';
import '../../../shared/widgets/offline_banner.dart';
import '../../../core/network/secure_http_client.dart';
import '../../../core/network/network_error_handler.dart';
import '../../../core/constants/app_constants.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with WidgetsBindingObserver {
  bool _isSessionActive = false;
  String? _activeCourseId;
  bool _isLoading = true;
  String? _connectionError;

  // Stats
  int _totalSessions = 0;
  int _totalStudents = 0;
  int _todaySessions = 0;

  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAllData();
    // Refresh session status every 10 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) _checkCurrentSession();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh data when app comes back from background
    if (state == AppLifecycleState.resumed && mounted) {
      _loadAllData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _connectionError = null;
    });
    await Future.wait([_checkCurrentSession(), _fetchStats()]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _checkCurrentSession() async {
    try {
      final client = await SecureHttpClient.create();
      final response = await client
          .get(
            Uri.parse('${AppConfig.serverUrl}/live-session'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _isSessionActive = data['active'] ?? false;
          final session = data['session'];
          _activeCourseId = _isSessionActive
              ? (session != null ? session['courseId'] as String? : null)
              : null;
          _connectionError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _connectionError = NetworkErrorHandler.parse(e));
      }
    }
  }

  Future<void> _fetchStats() async {
    try {
      final client = await SecureHttpClient.create();
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      final attResp = await client
          .get(
            Uri.parse('${AppConfig.serverUrl}/view-attendance'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));

      final studResp = await client
          .get(
            Uri.parse('${AppConfig.serverUrl}/students?limit=1&page=1'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));

      if (!mounted) return;

      if (attResp.statusCode == 200) {
        final data = jsonDecode(attResp.body);
        final courses = data['courses'] as List? ?? [];
        int totalSessions = 0;
        int todaySessions = 0;
        for (final course in courses) {
          final sessions = course['sessions'] as List? ?? [];
          totalSessions += sessions.length;
          for (final session in sessions) {
            if (session['date'] == today) todaySessions++;
          }
        }
        setState(() {
          _totalSessions = totalSessions;
          _todaySessions = todaySessions;
        });
      }

      if (studResp.statusCode == 200) {
        final data = jsonDecode(studResp.body);
        setState(() => _totalStudents = data['totalStudents'] ?? 0);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _connectionError = NetworkErrorHandler.parse(e));
      }
    }
  }

  Future<void> _showStartSessionDialog() async {
    final courseIdController = TextEditingController();
    final dateController = TextEditingController();
    final timeController = TextEditingController();
    final now = DateTime.now();
    dateController.text = DateFormat('yyyy-MM-dd').format(now);
    timeController.text = DateFormat('HH:mm').format(now);

    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              Icons.play_circle,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 12),
            const Text('Start New Session'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: courseIdController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Course ID',
                hintText: 'e.g., IT206',
                prefixIcon: Icon(Icons.school_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: dateController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Date',
                prefixIcon: Icon(Icons.calendar_today_outlined),
                border: OutlineInputBorder(),
              ),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: now,
                  firstDate: DateTime(now.year),
                  lastDate: DateTime(now.year + 1),
                );
                if (picked != null) {
                  dateController.text = DateFormat('yyyy-MM-dd').format(picked);
                }
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: timeController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Time',
                prefixIcon: Icon(Icons.access_time_outlined),
                border: OutlineInputBorder(),
              ),
              onTap: () async {
                final localizations = MaterialLocalizations.of(context);
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(now),
                );
                if (picked != null) {
                  timeController.text = localizations.formatTimeOfDay(picked);
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (courseIdController.text.isEmpty) return;
              Navigator.pop(context);
              await _startSession(
                courseIdController.text,
                dateController.text,
                timeController.text,
              );
            },
            child: const Text('Start'),
          ),
        ],
      ),
    );
  }

  Future<void> _startSession(String courseId, String date, String time) async {
    try {
      final client = await SecureHttpClient.create();
      final response = await client.post(
        Uri.parse('${AppConfig.serverUrl}/start-session'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "CourseID": courseId,
          "Date": date,
          "Time": time,
          "Token": AppConfig.adminToken,
        }),
      );
      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _isSessionActive = true;
          _activeCourseId = courseId;
        });
        _showSnackBar('Session started for $courseId', Colors.green);
      } else {
        final d = jsonDecode(response.body);
        _showSnackBar(d['message'] ?? 'Failed to start session', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Error: $e', Colors.red);
    }
  }

  Future<void> _stopSession() async {
    try {
      final client = await SecureHttpClient.create();
      final response = await client.post(
        Uri.parse('${AppConfig.serverUrl}/end-session'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({"Token": adminToken}),
      );
      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _isSessionActive = false;
          _activeCourseId = null;
        });
        _showSnackBar('Session ended successfully', Colors.green);
        _fetchStats(); // Refresh stats after session ends
      } else {
        final d = jsonDecode(response.body);
        _showSnackBar(d['message'] ?? 'Failed to end session', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Error: $e', Colors.red);
    }
  }

  void _showSnackBar(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final hour = now.hour;
    final greeting = hour < 12
        ? 'Good Morning'
        : (hour < 17 ? 'Good Afternoon' : 'Good Evening');
    final dateStr = DateFormat('EEEE, d MMMM yyyy').format(now);

    return Scaffold(
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAllData,
              color: theme.colorScheme.primary,
              child: CustomScrollView(
                slivers: [
                  // ─── Hero Header ───────────────────────────────────────
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        MediaQuery.of(context).padding.top + 20,
                        20,
                        24,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.colorScheme.primary,
                            theme.colorScheme.tertiary,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    greeting,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: Colors.white.withAlpha(200),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Admin',
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  const WifiStatusIndicator(),
                                  const SizedBox(width: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.asset(
                                      'assets/admin_app_logo.png',
                                      width: 48,
                                      height: 48,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            dateStr,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withAlpha(180),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ─── Offline / Connection Error Banner ─────────────────
                  if (_connectionError != null)
                    SliverToBoxAdapter(
                      child: OfflineBanner(
                        message: _connectionError!,
                        onRetry: _loadAllData,
                      ),
                    ),

                  // ─── Live Session Banner ────────────────────────────────
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: _SessionBannerCard(
                        isActive: _isSessionActive,
                        courseId: _activeCourseId,
                        onStart: _showStartSessionDialog,
                        onStop: _stopSession,
                      ),
                    ),
                  ),

                  // ─── Stats Row ─────────────────────────────────────────
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              label: 'Total Sessions',
                              value: '$_totalSessions',
                              icon: Icons.event_note,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              label: 'Students',
                              value: '$_totalStudents',
                              icon: Icons.people,
                              color: Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              label: "Today",
                              value: '$_todaySessions',
                              icon: Icons.today,
                              color: Colors.teal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ─── Section Title ─────────────────────────────────────
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                      child: Text(
                        'Quick Actions',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  // ─── Navigation Grid ───────────────────────────────────
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    sliver: SliverGrid.count(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.1,
                      children: [
                        _NavTile(
                          title: 'Live Session',
                          subtitle: 'Real-time attendance',
                          icon: Icons.sensors,
                          gradient: [
                            Colors.purple.shade400,
                            Colors.purple.shade700,
                          ],
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LiveSessionScreen(),
                            ),
                          ),
                        ),
                        _NavTile(
                          title: 'Manage Sessions',
                          subtitle: 'Browse past records',
                          icon: Icons.list_alt,
                          gradient: [
                            Colors.green.shade400,
                            Colors.green.shade700,
                          ],
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ManageSessionScreen(),
                            ),
                          ),
                        ),
                        _NavTile(
                          title: 'Manage Students',
                          subtitle: 'View & edit students',
                          icon: Icons.people,
                          gradient: [
                            Colors.orange.shade400,
                            Colors.orange.shade700,
                          ],
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RegisteredStudentsScreen(),
                            ),
                          ),
                        ),
                        _NavTile(
                          title: 'Export Data',
                          subtitle: 'CSV or Google Sheets',
                          icon: Icons.cloud_download,
                          gradient: [
                            Colors.teal.shade400,
                            Colors.teal.shade700,
                          ],
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ExportScreen(),
                            ),
                          ),
                        ),
                        _NavTile(
                          title: 'Register Student',
                          subtitle: 'Enroll new student',
                          icon: Icons.person_add,
                          gradient: [
                            Colors.blueGrey.shade400,
                            Colors.blueGrey.shade700,
                          ],
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RegistrationScreen(
                                title: "Register New Student",
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

// ──────────────────────────────────────────────────────────
// Session Banner Card
// ──────────────────────────────────────────────────────────
class _SessionBannerCard extends StatelessWidget {
  final bool isActive;
  final String? courseId;
  final VoidCallback onStart;
  final VoidCallback onStop;

  const _SessionBannerCard({
    required this.isActive,
    required this.courseId,
    required this.onStart,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (isActive) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green.shade600, Colors.teal.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.green.withAlpha(80),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(40),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.sensors, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Session Active',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Course: $courseId',
                    style: TextStyle(
                      color: Colors.white.withAlpha(220),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: onStop,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.green.shade700,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'End',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    // Idle state
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(70),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.play_circle_outline,
              color: theme.colorScheme.primary,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No Active Session',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap to begin attendance',
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: onStart,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Start',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────
// Stat Card
// ──────────────────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────
// Navigation Tile
// ──────────────────────────────────────────────────────────
class _NavTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _NavTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const Spacer(),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
