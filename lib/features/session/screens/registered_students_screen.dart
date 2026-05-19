import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/secure_http_client.dart';

class RegisteredStudentsScreen extends StatefulWidget {
  const RegisteredStudentsScreen({super.key});

  @override
  State<RegisteredStudentsScreen> createState() =>
      _RegisteredStudentsScreenState();
}

class _RegisteredStudentsScreenState extends State<RegisteredStudentsScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _students = [];
  int _totalStudents = 0;
  int _currentPage = 1;
  int _totalPages = 1;
  bool _hasNextPage = false;
  bool _hasPrevPage = false;
  final TextEditingController _searchController = TextEditingController();
  late TextEditingController adminPasswordController;
  String _searchQuery = '';

  List<String> _courses = [];
  String? _selectedCourse;

  @override
  void initState() {
    super.initState();
    adminPasswordController = TextEditingController();
    _fetchCourses();
    _fetchStudents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    adminPasswordController.dispose();
    super.dispose();
  }

  Future<void> _fetchCourses() async {
    try {
      final client = await SecureHttpClient.create();
      // Use the new /all-subjects endpoint rather than /courses to get complete subject list
      final response = await client
          .get(Uri.parse('${AppConfig.serverUrl}/all-subjects'))
          .timeout(const Duration(seconds: 5));
      if (!mounted) return;
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        setState(() {
          _courses = List<String>.from(data['courses']);
        });
      }
    } catch (e) {
      debugPrint('Error fetching subjects: $e');
    }
  }

  Future<void> _fetchStudents({
    int? page,
    String? search,
    String? course,
  }) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      var queryParams = <String, String>{};
      if (page != null) queryParams['page'] = page.toString();
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (course != null && course.isNotEmpty) queryParams['course'] = course;

      final uri = Uri.parse(
        '${AppConfig.serverUrl}/students',
      ).replace(queryParameters: queryParams);

      final client = await SecureHttpClient.create();
      final response = await client
          .get(uri, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (data['success'] == true) {
        setState(() {
          _students = List<Map<String, dynamic>>.from(data['students']);
          _totalStudents = data['totalStudents'];
          _currentPage = data['currentPage'];
          _totalPages = data['totalPages'];
          _hasNextPage = data['hasNextPage'];
          _hasPrevPage = data['hasPrevPage'];
          _isLoading = false;
        });
      } else {
        throw Exception(data['message'] ?? 'Failed to fetch students');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Security/Network Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteStudent(String studentId) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: Text(
          'Are you sure you want to delete student $studentId? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final client = await SecureHttpClient.create();
      final response = await client.post(
        Uri.parse('$serverUrl/delete-student'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'token': adminToken, 'studentId': studentId}),
      );

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Student $studentId deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        await _fetchStudents(
          page: _currentPage,
          search: _searchQuery,
          course: _selectedCourse,
        );
      } else {
        throw Exception(data['message'] ?? 'Failed to delete student');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
        });
    }
  }

  Future<void> _syncSubjects() async {
    adminPasswordController.clear();
    String? errorText;

    final authorized = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void submitPassword() {
              if (adminPasswordController.text == AppConfig.adminPassword) {
                Navigator.pop(context, true);
              } else {
                setDialogState(() {
                  errorText = 'Invalid admin password';
                });
              }
            }

            return AlertDialog(
              scrollable: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.security,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  const Text('Admin Auth'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Please verify you are the admin to sync subjects from Google Sheets.',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: adminPasswordController,
                    obscureText: true,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Admin Password',
                      hintText: 'Enter password',
                      errorText: errorText,
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (val) {
                      if (errorText != null) {
                        setDialogState(() => errorText = null);
                      }
                    },
                    onSubmitted: (_) => submitPassword(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: submitPassword,
                  icon: const Icon(Icons.sync),
                  label: const Text('Verify & Sync'),
                ),
              ],
            );
          },
        );
      },
    );

    // If the user cancelled the dialog, authorized will be false or null.
    if (authorized != true) return;
    setState(() {
      _isLoading = true;
    });
    try {
      final client = await SecureHttpClient.create();
      final response = await client.post(
        Uri.parse('${AppConfig.serverUrl}/sync-subjects'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'token': AppConfig.adminToken}),
      );
      if (!mounted) return;
      final responseData = jsonDecode(response.body);
      if (response.statusCode == 200 && responseData['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Subjects synced: ${responseData['updated']} updated, ${responseData['skipped']} skipped',
            ),
            backgroundColor: Colors.green,
          ),
        );
        _fetchCourses(); // refresh the filters dynamically
        _fetchStudents(page: 1); // refresh list
      } else {
        throw Exception(responseData['message'] ?? 'Failed to sync subjects');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          adminPasswordController.clear();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Students'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Sync Subjects from Google Sheet',
            onPressed: _isLoading ? null : _syncSubjects,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading
                ? null
                : () {
                    _fetchCourses();
                    _fetchStudents(
                      page: _currentPage,
                      search: _searchQuery,
                      course: _selectedCourse,
                    );
                  },
          ),
        ],
      ),
      body: Column(
        children: [
          _buildHeader(theme),
          _buildSearchBar(theme),
          _buildFilterRow(theme),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  )
                : _students.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: theme.colorScheme.primary.withOpacity(0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No students found.',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: _students.length,
                    itemBuilder: (context, index) {
                      return _buildStudentCard(_students[index], theme);
                    },
                  ),
          ),
          if (!_isLoading && _totalPages > 1) _buildPaginationControls(theme),
        ],
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withOpacity(0.3),
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.primaryContainer),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(Icons.people_alt, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Total Students',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Text(
            _totalStudents.toString(),
            style: theme.textTheme.headlineLarge?.copyWith(
              fontSize: 24,
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
      child: Hero(
        tag: 'search_bar',
        child: Material(
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search by Student ID...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: theme.colorScheme.surfaceVariant.withOpacity(0.3),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _currentPage = 1;
                        });
                        _fetchStudents(page: 1, course: _selectedCourse);
                      },
                    )
                  : null,
            ),
            onSubmitted: (value) {
              setState(() {
                _searchQuery = value;
                _currentPage = 1;
              });
              _fetchStudents(page: 1, search: value, course: _selectedCourse);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFilterRow(ThemeData theme) {
    if (_courses.isEmpty) return const SizedBox.shrink();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      height: 50,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _courses.length + 1,
        itemBuilder: (context, index) {
          final isAll = index == 0;
          final course = isAll ? 'All Subjects' : _courses[index - 1];
          final isSelected = isAll
              ? _selectedCourse == null
              : _selectedCourse == course;

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              showCheckmark: false,
              label: Text(course),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _selectedCourse = isAll ? null : course;
                    _currentPage = 1;
                  });
                  _fetchStudents(
                    page: 1,
                    search: _searchQuery,
                    course: _selectedCourse,
                  );
                }
              },
              backgroundColor: theme.colorScheme.surface,
              selectedColor: theme.colorScheme.primaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline.withOpacity(0.5),
                ),
              ),
              labelStyle: TextStyle(
                color: isSelected
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurface,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> student, ThemeData theme) {
    final studentId = student['studentId'].toString();

    return Card(
      elevation: 0,
      color: theme.colorScheme.surface,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outline.withOpacity(0.2)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showStudentDetails(student, theme),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              // Lightweight placeholder — NO network call here
              CircleAvatar(
                radius: 28,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.person,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      studentId,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Subjects: ${(student['subjects'] as List?)?.join(', ') ?? 'None'}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.textTheme.bodySmall?.color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_sweep,
                  color: theme.colorScheme.error.withOpacity(0.8),
                ),
                onPressed: _isLoading
                    ? null
                    : () => _deleteStudent(student['studentId']),
                tooltip: 'Delete Student',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStudentDetails(Map<String, dynamic> student, ThemeData theme) {
    final imagePath = student['imagePath']?.toString().replaceAll('\\', '/');
    final imageUrl = imagePath != null ? '${AppConfig.serverUrl}/$imagePath' : null;
    final subjects = List<String>.from(student['subjects'] ?? []);
    final studentId = student['studentId'].toString();
    final admissionYear = studentId.length >= 4
        ? studentId.substring(0, 4)
        : 'N/A';
    final branchCode = studentId.length >= 6
        ? studentId.substring(4, 6)
        : 'N/A';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(32),
                ),
              ),
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 6,
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    Hero(
                      tag: 'avatar_$studentId',
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.colorScheme.primary,
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: theme.colorScheme.primary.withOpacity(0.2),
                              blurRadius: 15,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 65,
                          backgroundColor: theme.colorScheme.surfaceVariant,
                          child: imageUrl != null
                              ? ClipOval(
                                  child: SecureNetworkImage(url: imageUrl),
                                )
                              : Icon(
                                  Icons.person,
                                  color: theme.colorScheme.primary,
                                  size: 65,
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      studentId,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.school, size: 16),
                          label: Text('Year: $admissionYear'),
                          backgroundColor: theme.colorScheme.secondaryContainer,
                          labelStyle: TextStyle(
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Chip(
                          avatar: const Icon(Icons.account_tree, size: 16),
                          label: Text('Branch: $branchCode'),
                          backgroundColor: theme.colorScheme.tertiaryContainer,
                          labelStyle: TextStyle(
                            color: theme.colorScheme.onTertiaryContainer,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    const Divider(),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.library_books,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Enrolled Subjects',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (subjects.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceVariant.withOpacity(
                            0.5,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.info_outline, color: Colors.grey),
                            SizedBox(width: 8),
                            Text(
                              'No subjects enrolled.',
                              style: TextStyle(fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceVariant.withOpacity(
                            0.3,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Wrap(
                          spacing: 12.0,
                          runSpacing: 12.0,
                          children: subjects.map((sub) {
                            return Chip(
                              label: Text(
                                sub,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              backgroundColor: theme.colorScheme.primary,
                              labelStyle: TextStyle(
                                color: theme.colorScheme.onPrimary,
                              ),
                              elevation: 2,
                            );
                          }).toList(),
                        ),
                      ),
                    const SizedBox(height: 40), // Bottom padding
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPaginationControls(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, -4),
            blurRadius: 8,
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.chevron_left),
                label: const Text('Prev'),
                onPressed: _hasPrevPage
                    ? () => _fetchStudents(
                        page: _currentPage - 1,
                        search: _searchQuery,
                        course: _selectedCourse,
                      )
                    : null,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Page $_currentPage of $_totalPages',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                label: const Text('Next'),
                icon: const Icon(Icons.chevron_right),
                style: TextButton.styleFrom(iconAlignment: IconAlignment.end),
                onPressed: _hasNextPage
                    ? () => _fetchStudents(
                        page: _currentPage + 1,
                        search: _searchQuery,
                        course: _selectedCourse,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SecureNetworkImage extends StatefulWidget {
  final String url;
  const SecureNetworkImage({super.key, required this.url});

  @override
  State<SecureNetworkImage> createState() => _SecureNetworkImageState();
}

class _SecureNetworkImageState extends State<SecureNetworkImage> {
  Uint8List? _bytes;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant SecureNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    try {
      final client = await SecureHttpClient.create();
      final response = await client
          .get(Uri.parse(widget.url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        if (mounted) setState(() => _bytes = response.bodyBytes);
      } else {
        if (mounted) setState(() => _error = true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error)
      return Icon(Icons.person, color: Theme.of(context).colorScheme.primary);
    if (_bytes == null) return const CircularProgressIndicator(strokeWidth: 2);
    return Image.memory(
      _bytes!,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
  }
}
