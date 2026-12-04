import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/classroom.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';

class AssignmentDetailScreen extends StatefulWidget {
  final Assignment assignment;
  final int classroomId;
  const AssignmentDetailScreen({
    super.key,
    required this.assignment,
    required this.classroomId,
  });

  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  final _contentCtrl = TextEditingController();
  List<dynamic> _submissions = [];
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadSubmissions();
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSubmissions() async {
    try {
      final data = await ApiService.get(
          '/api/assignments/${widget.assignment.id}/submissions');
      setState(() {
        _submissions = data['submissions'] ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (_contentCtrl.text.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await ApiService.post(
        '/api/assignments/${widget.assignment.id}/submit',
        {'content': _contentCtrl.text.trim()},
      );
      _contentCtrl.clear();
      _loadSubmissions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Submitted successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      setState(() => _submitting = false);
    }
  }

  Future<void> _gradeSubmission(int submissionId) async {
    final gradeCtrl = TextEditingController();
    final feedbackCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Grade Submission'),
        content: SizedBox(width: double.maxFinite, child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: gradeCtrl,
              decoration: InputDecoration(
                  labelText: 'Grade (max ${widget.assignment.maxPoints})'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: feedbackCtrl,
              decoration: const InputDecoration(labelText: 'Feedback'),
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
            child: const Text('Submit Grade'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await ApiService.post('/api/assignments/grade/$submissionId', {
          'grade': int.tryParse(gradeCtrl.text) ?? 0,
          'feedback': feedbackCtrl.text.trim(),
        });
        _loadSubmissions();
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
    final a = widget.assignment;

    return Scaffold(
      appBar: AppBar(title: Text(a.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.title,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (a.description != null) Text(a.description!),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Chip(
                        avatar: const Icon(Icons.stars, size: 16),
                        label: Text('${a.maxPoints} points'),
                      ),
                      const SizedBox(width: 8),
                      if (a.dueDate != null)
                        Chip(
                          avatar: const Icon(Icons.calendar_today, size: 16),
                          label: Text('Due: ${a.dueDate!.split('T')[0]}'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (!isTeacher) ...[
            Text('Your Submission',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _contentCtrl,
              decoration: const InputDecoration(
                labelText: 'Write your answer...',
                alignLabelWithHint: true,
              ),
              maxLines: 6,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit'),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            isTeacher ? 'Student Submissions' : 'Previous Submissions',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_submissions.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No submissions yet'),
              ),
            )
          else
            ..._submissions.map((s) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(s['student_name'] ?? 'Student'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['content'] ?? '',
                            maxLines: 3, overflow: TextOverflow.ellipsis),
                        if (s['grade'] != null)
                          Text(
                            'Grade: ${s['grade']}/${a.maxPoints}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.green),
                          ),
                        if (s['feedback'] != null)
                          Text('Feedback: ${s['feedback']}'),
                      ],
                    ),
                    trailing: isTeacher && s['grade'] == null
                        ? IconButton(
                            icon: const Icon(Icons.grading),
                            onPressed: () => _gradeSubmission(s['id']),
                          )
                        : null,
                  ),
                )),
        ],
      ),
    );
  }
}
