import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/classroom.dart';
import '../services/api_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load(quiet: true));
  }

  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _isLoading = true);
    try {
      final data = await ApiService.get('/api/notifications');
      final list = data['notifications'] as List;
      if (!mounted) return;
      setState(() {
        _notifications =
            list.map((j) => AppNotification.fromJson(j)).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markRead(int id) async {
    try {
      await ApiService.post('/api/notifications/$id/read', {});
      _load();
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    try {
      await ApiService.post('/api/notifications/read-all', {});
      _load();
    } catch (_) {}
  }

  IconData _getIcon(String type) {
    switch (type) {
      case 'assignment':
        return Icons.assignment;
      case 'meeting':
        return Icons.videocam;
      case 'grade':
        return Icons.grading;
      case 'announcement':
        return Icons.campaign;
      default:
        return Icons.notifications;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_notifications.any((n) => !n.isRead))
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Mark All Read'),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.notifications_none,
                          size: 64, color: theme.colorScheme.outline),
                      const SizedBox(height: 16),
                      Text('No notifications',
                          style: theme.textTheme.titleMedium),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _notifications.length,
                    itemBuilder: (ctx, i) {
                      final n = _notifications[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: n.isRead
                            ? null
                            : theme.colorScheme.primaryContainer
                                .withValues(alpha: 0.3),
                        child: ListTile(
                          leading: Icon(_getIcon(n.type),
                              color: n.isRead
                                  ? theme.colorScheme.outline
                                  : theme.colorScheme.primary),
                          title: Text(
                            n.title,
                            style: TextStyle(
                              fontWeight:
                                  n.isRead ? FontWeight.normal : FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(n.message),
                              Text(
                                n.createdAt.split('T')[0],
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                          trailing: n.isRead
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.check_circle_outline),
                                  onPressed: () => _markRead(n.id),
                                ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
