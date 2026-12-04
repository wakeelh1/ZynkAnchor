import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/classroom.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import 'classroom_detail_screen.dart';

class ClassroomsScreen extends StatefulWidget {
  const ClassroomsScreen({super.key});

  @override
  State<ClassroomsScreen> createState() => _ClassroomsScreenState();
}

class _ClassroomsScreenState extends State<ClassroomsScreen> {
  List<Classroom> _classrooms = [];
  Map<int, Map<String, dynamic>> _overview = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClassrooms();
  }

  Future<void> _loadClassrooms() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ApiService.get('/api/classrooms');
      final list = data['classrooms'] as List;
      final user = context.read<AuthService>().user;
      final ov = <int, Map<String, dynamic>>{};
      if (user != null && (user.isTeacher || user.isAdmin)) {
        try {
          final o = await ApiService.get('/api/classrooms/overview');
          for (final r in (o['overview'] as List)) {
            ov[r['classroom_id'] as int] = Map<String, dynamic>.from(r);
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _overview = ov;
        _classrooms = list.map((j) => Classroom.fromJson(j)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _createClassroom() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Classroom'),
        content: SizedBox(width: double.maxFinite, child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Classroom Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Description'),
              maxLines: 3,
            ),
          ],
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (result == true && nameCtrl.text.isNotEmpty) {
      try {
        await ApiService.post('/api/classrooms', {
          'name': nameCtrl.text.trim(),
          'description': descCtrl.text.trim(),
        });
        _loadClassrooms();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
  }

  Future<void> _joinClassroom() async {
    final codeCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Join Classroom'),
        content: SizedBox(width: double.maxFinite, child: TextField(
          controller: codeCtrl,
          decoration: const InputDecoration(
            labelText: 'Join Code',
            hintText: 'Enter 6-character code',
          ),
          textCapitalization: TextCapitalization.characters,
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Join'),
          ),
        ],
      ),
    );
    if (result == true && codeCtrl.text.isNotEmpty) {
      try {
        await ApiService.post('/api/classrooms/join', {
          'join_code': codeCtrl.text.trim().toUpperCase(),
        });
        _loadClassrooms();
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Classrooms'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadClassrooms,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: _loadClassrooms, child: const Text('Retry')),
                    ],
                  ),
                )
              : _classrooms.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.class_outlined, size: 64, color: theme.colorScheme.outline),
                          const SizedBox(height: 16),
                          Text(
                            'No classrooms yet',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isTeacher ? 'Create your first classroom' : 'Join a classroom with a code',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadClassrooms,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _classrooms.length,
                        itemBuilder: (ctx, i) {
                          final c = _classrooms[i];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                              leading: CircleAvatar(
                                backgroundColor: theme.colorScheme.primaryContainer,
                                child: Text(
                                  c.name[0].toUpperCase(),
                                  style: TextStyle(
                                    color: theme.colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Text(
                                c.name,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (c.description != null && c.description!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        c.description!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  if (_overview[c.id] != null) ...[
                                    const SizedBox(height: 8),
                                    _OverviewChips(data: _overview[c.id]!),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Code: ${c.joinCode}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ClassroomDetailScreen(classroom: c),
                                  ),
                                );
                                _loadClassrooms();
                              },
                            ),
                          );
                        },
                      ),
                    ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isTeacher)
            FloatingActionButton.small(
              heroTag: 'create',
              onPressed: _createClassroom,
              child: const Icon(Icons.add),
            ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            heroTag: 'join',
            onPressed: _joinClassroom,
            icon: const Icon(Icons.login),
            label: const Text('Join'),
          ),
        ],
      ),
    );
  }
}

/// Small status pills shown on a teacher's classroom card.
class _OverviewChips extends StatelessWidget {
  final Map<String, dynamic> data;
  const _OverviewChips({required this.data});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = (data['pending_to_grade'] ?? 0) as int;
    final students = (data['students'] ?? 0) as int;
    final live = data['live_now'] == true;

    Widget chip(IconData icon, String text, Color bg, Color fg) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
              Text(text, style: TextStyle(fontSize: 12, color: fg)),
            ],
          ),
        );

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        chip(Icons.people_outline, '$students students',
            scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
        if (pending > 0)
          chip(Icons.rate_review_outlined, '$pending to grade',
              scheme.tertiaryContainer, scheme.onTertiaryContainer),
        if (live)
          chip(Icons.videocam, 'Live now', scheme.primaryContainer,
              scheme.onPrimaryContainer),
      ],
    );
  }
}
