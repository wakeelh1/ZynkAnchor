import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic> _stats = {};
  List<dynamic> _users = [];
  List<dynamic> _classrooms = [];
  bool _loadingStats = true;
  bool _loadingUsers = true;
  bool _loadingClassrooms = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    _loadStats();
    _loadUsers();
    _loadClassrooms();
  }

  Future<void> _loadStats() async {
    try {
      final data = await ApiService.get('/api/admin/analytics');
      setState(() {
        _stats = data;
        _loadingStats = false;
      });
    } catch (e) {
      setState(() => _loadingStats = false);
    }
  }

  Future<void> _loadUsers() async {
    try {
      final data = await ApiService.get('/api/admin/users');
      setState(() {
        _users = data['users'] ?? [];
        _loadingUsers = false;
      });
    } catch (e) {
      setState(() => _loadingUsers = false);
    }
  }

  Future<void> _loadClassrooms() async {
    try {
      final data = await ApiService.get('/api/admin/classrooms');
      setState(() {
        _classrooms = data['classrooms'] ?? [];
        _loadingClassrooms = false;
      });
    } catch (e) {
      setState(() => _loadingClassrooms = false);
    }
  }

  Future<void> _toggleUserActive(int userId, bool isActive) async {
    try {
      await ApiService.put('/api/admin/users/$userId', {
        'is_active': !isActive,
      });
      _loadUsers();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _changeUserRole(int userId, String currentRole) async {
    final roles = ['student', 'teacher', 'admin'];
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Change Role'),
        children: roles
            .map((r) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, r),
                  child: ListTile(
                    title: Text(r.toUpperCase()),
                    trailing: r == currentRole ? const Icon(Icons.check) : null,
                  ),
                ))
            .toList(),
      ),
    );
    if (result != null && result != currentRole) {
      try {
        await ApiService.put('/api/admin/users/$userId', {'role': result});
        _loadUsers();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Users'),
            Tab(text: 'Classes'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(theme),
          _buildUsersTab(theme),
          _buildClassesTab(theme),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(ThemeData theme) {
    if (_loadingStats) {
      return const Center(child: CircularProgressIndicator());
    }

    final items = [
      {
        'label': 'Total Users',
        'value': '${_stats['total_users'] ?? 0}',
        'icon': Icons.people,
      },
      {
        'label': 'Students',
        'value': '${_stats['students'] ?? 0}',
        'icon': Icons.school,
      },
      {
        'label': 'Teachers',
        'value': '${_stats['teachers'] ?? 0}',
        'icon': Icons.person,
      },
      {
        'label': 'Classrooms',
        'value': '${_stats['total_classrooms'] ?? 0}',
        'icon': Icons.class_,
      },
      {
        'label': 'Assignments',
        'value': '${_stats['total_assignments'] ?? 0}',
        'icon': Icons.assignment,
      },
      {
        'label': 'Meetings',
        'value': '${_stats['total_meetings'] ?? 0}',
        'icon': Icons.videocam,
      },
    ];

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.5,
      ),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final item = items[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item['icon'] as IconData,
                    size: 28, color: theme.colorScheme.primary),
                const SizedBox(height: 8),
                Text(
                  item['value'] as String,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  item['label'] as String,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildUsersTab(ThemeData theme) {
    if (_loadingUsers) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _users.length,
      itemBuilder: (ctx, i) {
        final u = _users[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              child: Text((u['name'] ?? '?')[0].toUpperCase()),
            ),
            title: Text(u['name'] ?? ''),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u['email'] ?? ''),
                Row(
                  children: [
                    Chip(
                      label: Text(
                        (u['role'] ?? '').toString().toUpperCase(),
                        style: const TextStyle(fontSize: 10),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 4),
                    if (u['is_active'] == false)
                      const Chip(
                        label: Text('INACTIVE',
                            style: TextStyle(fontSize: 10, color: Colors.red)),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'toggle') {
                  _toggleUserActive(u['id'], u['is_active'] ?? true);
                } else if (value == 'role') {
                  _changeUserRole(u['id'], u['role'] ?? '');
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'toggle',
                  child:
                      Text(u['is_active'] == true ? 'Deactivate' : 'Activate'),
                ),
                const PopupMenuItem(
                  value: 'role',
                  child: Text('Change Role'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildClassesTab(ThemeData theme) {
    if (_loadingClassrooms) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _classrooms.length,
      itemBuilder: (ctx, i) {
        final c = _classrooms[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              child: Text((c['name'] ?? '?')[0].toUpperCase()),
            ),
            title: Text(c['name'] ?? ''),
            subtitle: Text(
              'Members: ${c['member_count'] ?? 0} | Code: ${c['join_code'] ?? ''}',
            ),
          ),
        );
      },
    );
  }
}
