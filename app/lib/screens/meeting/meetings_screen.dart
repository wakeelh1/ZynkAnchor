import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../services/jitsi_service.dart';
import '../../widgets/meeting_code_dialog.dart';
import '../../widgets/attendance_sheet.dart';
import '../../models/classroom.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';

class MeetingsScreen extends StatefulWidget {
  final int classroomId;
  const MeetingsScreen({super.key, required this.classroomId});

  @override
  State<MeetingsScreen> createState() => _MeetingsScreenState();
}

class _MeetingsScreenState extends State<MeetingsScreen> {
  List<Meeting> _meetings = [];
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
          '/api/meetings/classroom/${widget.classroomId}');
      final list = data['meetings'] as List;
      setState(() {
        _meetings = list.map((j) => Meeting.fromJson(j)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _createMeeting({bool instant = false}) async {
    final myName = context.read<AuthService>().user?.name;
    if (instant) {
      try {
        final data = await ApiService.post('/api/meetings', {
          'classroom_id': widget.classroomId,
          'title': 'Instant Meeting',
          'is_instant': true,
        });
        _load();
        if (mounted) {
          await showMeetingCodeDialog(context, data, myName);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
      return;
    }

    final titleCtrl = TextEditingController();
    DateTime? scheduleDate;
    TimeOfDay? scheduleTime;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Schedule Meeting'),
          content: SizedBox(width: double.maxFinite, child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Meeting Title'),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(scheduleDate != null
                    ? 'Date: ${scheduleDate!.toLocal().toString().split(' ')[0]}'
                    : 'Pick Date'),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    setDialogState(() => scheduleDate = picked);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(scheduleTime != null
                    ? 'Time: ${scheduleTime!.format(ctx)}'
                    : 'Pick Time'),
                trailing: const Icon(Icons.access_time),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.now(),
                  );
                  if (picked != null) {
                    setDialogState(() => scheduleTime = picked);
                  }
                },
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
              child: const Text('Schedule'),
            ),
          ],
        ),
      ),
    );

    if (result == true && titleCtrl.text.isNotEmpty) {
      try {
        String? scheduledAt;
        if (scheduleDate != null && scheduleTime != null) {
          final dt = DateTime(
            scheduleDate!.year,
            scheduleDate!.month,
            scheduleDate!.day,
            scheduleTime!.hour,
            scheduleTime!.minute,
          );
          scheduledAt = dt.toUtc().toIso8601String();
        }
        await ApiService.post('/api/meetings', {
          'classroom_id': widget.classroomId,
          'title': titleCtrl.text.trim(),
          if (scheduledAt != null) 'scheduled_at': scheduledAt,
        });
        _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
  }

  Future<void> _joinMeeting(Meeting meeting) async {
    final myName = context.read<AuthService>().user?.name;
    try {
      final data = await ApiService.post(
        '/api/meetings/${meeting.id}/join',
        {},
      );
      await JitsiService.joinFromResponse(data,
          displayName: myName, fallbackUrl: meeting.jitsiUrl);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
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

    if (_meetings.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.videocam_outlined,
                size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            const Text('No meetings yet'),
            if (isTeacher) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _createMeeting(instant: true),
                icon: const Icon(Icons.videocam),
                label: const Text('Start Instant Meeting'),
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
          itemCount: _meetings.length,
          itemBuilder: (ctx, i) {
            final m = _meetings[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Icon(
                  m.isActive ? Icons.videocam : Icons.videocam_off,
                  color: m.isActive ? Colors.green : theme.colorScheme.outline,
                  size: 32,
                ),
                title: Text(m.title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (m.scheduledAt != null)
                      Text('Scheduled: ${m.scheduledAt!.split('T')[0]}'),
                    Text('Duration: ${m.duration} min'),
                    if (isTeacher && m.code != null)
                      Text('Code: ${m.code}'),
                    if (m.isActive)
                      const Text('LIVE',
                          style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold)),
                  ],
                ),
                trailing: (isTeacher || m.isActive)
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isTeacher)
                            IconButton(
                              tooltip: 'Attendance',
                              icon: const Icon(Icons.groups_outlined),
                              onPressed: () =>
                                  showAttendanceSheet(context, m.id, m.title),
                            ),
                          if (m.isActive)
                            FilledButton(
                              onPressed: () => _joinMeeting(m),
                              child: const Text('Join'),
                            ),
                        ],
                      )
                    : null,
              ),
            );
          },
        ),
      ),
      floatingActionButton: isTeacher
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'schedule',
                  onPressed: () => _createMeeting(),
                  child: const Icon(Icons.schedule),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.extended(
                  heroTag: 'instant',
                  onPressed: () => _createMeeting(instant: true),
                  icon: const Icon(Icons.videocam),
                  label: const Text('Start'),
                ),
              ],
            )
          : null,
    );
  }
}
