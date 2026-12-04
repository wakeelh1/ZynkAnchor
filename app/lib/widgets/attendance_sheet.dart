import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';

String _clock(String? iso) {
  if (iso == null) return '-';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '-';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour >= 12 ? 'PM' : 'AM'}';
}

/// Bottom sheet listing who joined a meeting (teachers only).
Future<void> showAttendanceSheet(
    BuildContext context, int meetingId, String title) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _AttendanceSheet(meetingId: meetingId, title: title),
  );
}

class _AttendanceSheet extends StatefulWidget {
  final int meetingId;
  final String title;
  const _AttendanceSheet({required this.meetingId, required this.title});

  @override
  State<_AttendanceSheet> createState() => _AttendanceSheetState();
}

class _AttendanceSheetState extends State<_AttendanceSheet> {
  List<dynamic> _people = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d =
          await ApiService.get('/api/meetings/${widget.meetingId}/attendance');
      if (!mounted) return;
      setState(() {
        _people = d['attendees'] as List;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxH = MediaQuery.of(context).size.height * 0.6;

    Widget body;
    if (_loading) {
      body = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_error != null) {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
      );
    } else if (_people.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: Text('Nobody has joined this meeting yet.')),
      );
    } else {
      body = Flexible(
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: _people.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final p = _people[i];
            final name = (p['name'] ?? '?') as String;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
                ),
              ),
              title: Text(name),
              subtitle: Text(
                  'Joined ${_clock(p['joined_at'])}  ·  ${(p['role'] ?? '').toString()}'),
            );
          },
        ),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Attendance', style: theme.textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(
                  _loading
                      ? widget.title
                      : '${widget.title}  ·  ${_people.length} joined',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          body,
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
