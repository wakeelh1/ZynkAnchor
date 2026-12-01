import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/jitsi_service.dart';
//import '../../models/classroom.dart';
import '../../services/api_service.dart';

class MeetingsOverviewScreen extends StatefulWidget {
  const MeetingsOverviewScreen({super.key});

  @override
  State<MeetingsOverviewScreen> createState() => _MeetingsOverviewScreenState();
}

class _MeetingsOverviewScreenState extends State<MeetingsOverviewScreen> {
  List<Map<String, dynamic>> _activeMeetings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final classData = await ApiService.get('/api/classrooms');
      final classrooms = classData['classrooms'] as List;
      List<Map<String, dynamic>> active = [];

      for (final c in classrooms) {
        try {
          final meetData = await ApiService.get(
              '/api/meetings/classroom/${c['id']}');
          final meetings = meetData['meetings'] as List;
          for (final m in meetings) {
            if (m['is_active'] == true) {
              active.add({
                ...m,
                'classroom_name': c['name'],
              });
            }
          }
        } catch (_) {}
      }

      setState(() {
        _activeMeetings = active;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Active Meetings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _activeMeetings.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.videocam_off_outlined,
                          size: 64, color: theme.colorScheme.outline),
                      const SizedBox(height: 16),
                      Text('No active meetings',
                          style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text(
                        'Active meetings will appear here',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _activeMeetings.length,
                    itemBuilder: (ctx, i) {
                      final m = _activeMeetings[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          leading: const Icon(Icons.videocam,
                              color: Colors.green, size: 32),
                          title: Text(m['title'] ?? '',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text(m['classroom_name'] ?? ''),
                          trailing: FilledButton(
                            onPressed: () {
                              final url = m['jitsi_url'];
                              if (url != null) {
                                JitsiService.join(url,
                                    displayName: context
                                        .read<AuthService>()
                                        .user
                                        ?.name);
                              }
                            },
                            child: const Text('Join'),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
