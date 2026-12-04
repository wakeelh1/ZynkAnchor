import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/jitsi_service.dart';
import '../../services/api_service.dart';
import '../../widgets/meeting_code_dialog.dart';

/// Meetings tab: students/teachers join with a code, teachers start a meeting.
class MeetingsOverviewScreen extends StatefulWidget {
  const MeetingsOverviewScreen({super.key});

  @override
  State<MeetingsOverviewScreen> createState() => _MeetingsOverviewScreenState();
}

class _MeetingsOverviewScreenState extends State<MeetingsOverviewScreen> {
  final _codeCtrl = TextEditingController();
  List<Map<String, dynamic>> _classrooms = [];
  List<Map<String, dynamic>> _active = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final classData = await ApiService.get('/api/classrooms');
      final classrooms = (classData['classrooms'] as List)
          .map((c) => Map<String, dynamic>.from(c))
          .toList();
      final active = <Map<String, dynamic>>[];
      for (final c in classrooms) {
        try {
          final d = await ApiService.get('/api/meetings/classroom/${c['id']}');
          for (final m in (d['meetings'] as List)) {
            if (m['is_active'] == true) {
              active.add({...Map<String, dynamic>.from(m), 'classroom_name': c['name']});
            }
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _classrooms = classrooms;
        _active = active;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _joinByCode() async {
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) {
      _toast('Enter the meeting code');
      return;
    }
    setState(() => _busy = true);
    try {
      final data = await ApiService.post('/api/meetings/join-by-code', {'code': code});
      if (!mounted) return;
      _codeCtrl.clear();
      await JitsiService.joinFromResponse(data,
          displayName: context.read<AuthService>().user?.name);
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinMeeting(Map<String, dynamic> m) async {
    try {
      final data = await ApiService.post('/api/meetings/${m['id']}/join', {});
      if (!mounted) return;
      await JitsiService.joinFromResponse(data,
          displayName: context.read<AuthService>().user?.name,
          fallbackUrl: m['jitsi_url'] as String?);
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _startMeeting() async {
    if (_classrooms.isEmpty) {
      _toast('Create a classroom first');
      return;
    }
    int classId = _classrooms.first['id'] as int;
    final titleCtrl = TextEditingController(text: 'Class meeting');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Start a meeting'),
          content: SizedBox(width: double.maxFinite, child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: classId,
                decoration: const InputDecoration(labelText: 'Classroom'),
                items: [
                  for (final c in _classrooms)
                    DropdownMenuItem(
                        value: c['id'] as int, child: Text('${c['name']}')),
                ],
                onChanged: (v) => setD(() => classId = v ?? classId),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Start')),
          ],
        ),
      ),
    );
    final title = titleCtrl.text.trim().isEmpty ? 'Class meeting' : titleCtrl.text.trim();
    titleCtrl.dispose();
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final data = await ApiService.post('/api/meetings', {
        'classroom_id': classId,
        'title': title,
        'is_instant': true,
      });
      if (!mounted) return;
      _load();
      await showMeetingCodeDialog(
          context, data, context.read<AuthService>().user?.name);
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().user;
    final canStart = user?.role == 'teacher' || user?.role == 'admin';
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meetings'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Join with a code', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _codeCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Meeting code',
                        hintText: 'e.g. A1B2C3D4',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _joinByCode(),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _joinByCode,
                        icon: const Icon(Icons.login),
                        label: const Text('Join meeting'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (canStart) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : _startMeeting,
                  icon: const Icon(Icons.videocam),
                  label: const Text('Start a meeting'),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text('Live now', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_active.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No live meetings right now.'),
              )
            else
              for (final m in _active)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.videocam),
                    title: Text('${m['title']}'),
                    subtitle: Text(
                        '${m['classroom_name']}  ·  Code: ${m['code'] ?? '-'}'),
                    trailing: FilledButton(
                      onPressed: () => _joinMeeting(m),
                      child: const Text('Join'),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
