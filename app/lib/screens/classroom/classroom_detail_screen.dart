import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/classroom.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../assignment/assignments_screen.dart';
import '../meeting/meetings_screen.dart';

class ClassroomDetailScreen extends StatefulWidget {
  final Classroom classroom;
  const ClassroomDetailScreen({super.key, required this.classroom});

  @override
  State<ClassroomDetailScreen> createState() => _ClassroomDetailScreenState();
}

class _ClassroomDetailScreenState extends State<ClassroomDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _members = [];
  List<dynamic> _announcements = [];
  bool _loadingMembers = true;
  bool _loadingAnnouncements = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadMembers();
    _loadAnnouncements();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    try {
      final data = await ApiService.get(
          '/api/classrooms/${widget.classroom.id}/members');
      setState(() {
        _members = data['members'] ?? [];
        _loadingMembers = false;
      });
    } catch (e) {
      setState(() => _loadingMembers = false);
    }
  }

  Future<void> _loadAnnouncements() async {
    try {
      final data = await ApiService.get(
          '/api/classrooms/${widget.classroom.id}/announcements');
      setState(() {
        _announcements = data['announcements'] ?? [];
        _loadingAnnouncements = false;
      });
    } catch (e) {
      setState(() => _loadingAnnouncements = false);
    }
  }

  Future<void> _postAnnouncement() async {
    final ctrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Post Announcement'),
        content: SizedBox(width: double.maxFinite, child: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Announcement'),
          maxLines: 4,
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Post'),
          ),
        ],
      ),
    );
    if (result == true && ctrl.text.isNotEmpty) {
      try {
        await ApiService.post(
          '/api/classrooms/${widget.classroom.id}/announcements',
          {'content': ctrl.text.trim()},
        );
        _loadAnnouncements();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final isTeacher = auth.user?.isTeacher ?? false;
    final theme = Theme.of(context);
    final c = widget.classroom;

    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.info_outline), text: 'Info'),
            Tab(icon: Icon(Icons.assignment_outlined), text: 'Work'),
            Tab(icon: Icon(Icons.videocam_outlined), text: 'Meet'),
            Tab(icon: Icon(Icons.people_outlined), text: 'People'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInfoTab(theme, isTeacher, c),
          AssignmentsScreen(classroomId: c.id),
          MeetingsScreen(classroomId: c.id),
          _buildMembersTab(theme),
        ],
      ),
    );
  }

  Widget _buildInfoTab(ThemeData theme, bool isTeacher, Classroom c) {
    return RefreshIndicator(
      onRefresh: _loadAnnouncements,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Classroom Info',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  if (c.description != null && c.description!.isNotEmpty)
                    Text(c.description!),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.vpn_key, size: 16),
                      const SizedBox(width: 8),
                      Text('Join Code: ${c.joinCode}',
                          style: TextStyle(color: theme.colorScheme.primary)),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 16),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: c.joinCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Code copied!')),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Announcements',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              if (isTeacher)
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _postAnnouncement,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loadingAnnouncements)
            const Center(child: CircularProgressIndicator())
          else if (_announcements.isEmpty)
            const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No announcements yet'),
            ))
          else
            ..._announcements.map((a) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.campaign),
                    title: Text(a['content'] ?? ''),
                    subtitle: Text(
                      '${a['author_name'] ?? 'Unknown'} - ${a['created_at'] ?? ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildMembersTab(ThemeData theme) {
    if (_loadingMembers) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _loadMembers,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _members.length,
        itemBuilder: (ctx, i) {
          final m = _members[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                child: Text(
                  (m['name'] ?? '?')[0].toUpperCase(),
                ),
              ),
              title: Text(m['name'] ?? 'Unknown'),
              subtitle: Text(m['email'] ?? ''),
              trailing: Chip(
                label: Text(
                  m['role'] ?? '',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
