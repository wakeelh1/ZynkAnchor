import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/classroom.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import 'assignment_detail_screen.dart';

class AssignmentsScreen extends StatefulWidget {
  final int classroomId;
  const AssignmentsScreen({super.key, required this.classroomId});

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  List<Assignment> _assignments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final data = await ApiService.get(
          '/api/assignments/classroom/${widget.classroomId}');
      final list = data['assignments'] as List;
      setState(() {
        _assignments = list.map((j) => Assignment.fromJson(j)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _createAssignment() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final pointsCtrl = TextEditingController(text: '100');
    DateTime? dueDate;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Create Assignment'),
          content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pointsCtrl,
                  decoration: const InputDecoration(labelText: 'Max Points'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(dueDate != null
                      ? 'Due: ${dueDate!.toLocal().toString().split(' ')[0]}'
                      : 'Set Due Date'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate:
                          DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now(),
                      lastDate:
                          DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setDialogState(() => dueDate = picked);
                    }
                  },
                ),
              ],
            ),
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
      ),
    );

    if (result == true && titleCtrl.text.isNotEmpty) {
      try {
        final body = <String, dynamic>{
          'classroom_id': widget.classroomId,
          'title': titleCtrl.text.trim(),
          'description': descCtrl.text.trim(),
          'max_points': int.tryParse(pointsCtrl.text) ?? 100,
        };
        if (dueDate != null) {
          body['due_date'] = dueDate!.toIso8601String();
        }
        await ApiService.post('/api/assignments', body);
        _load();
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
    final auth = context.watch<AuthService>();
    final isTeacher = auth.user?.isTeacher ?? false;
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_assignments.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.assignment_outlined,
                size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            const Text('No assignments yet'),
            if (isTeacher) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _createAssignment,
                icon: const Icon(Icons.add),
                label: const Text('Create Assignment'),
              ),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _assignments.length,
          itemBuilder: (ctx, i) {
            final a = _assignments[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Icon(
                  a.status == 'graded'
                      ? Icons.check_circle
                      : a.status == 'submitted'
                          ? Icons.pending
                          : Icons.assignment,
                  color: a.status == 'graded'
                      ? Colors.green
                      : a.status == 'submitted'
                          ? Colors.orange
                          : theme.colorScheme.primary,
                ),
                title: Text(a.title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (a.dueDate != null)
                      Text('Due: ${a.dueDate!.split('T')[0]}'),
                    Text('Points: ${a.maxPoints}'),
                    if (a.grade != null) Text('Grade: ${a.grade}/${a.maxPoints}'),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AssignmentDetailScreen(
                        assignment: a,
                        classroomId: widget.classroomId,
                      ),
                    ),
                  );
                  _load();
                },
              ),
            );
          },
        ),
      ),
      floatingActionButton: isTeacher
          ? FloatingActionButton(
              onPressed: _createAssignment,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
