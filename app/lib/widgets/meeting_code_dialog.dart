import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/jitsi_service.dart';

/// Shown after a teacher starts a meeting: displays the code to share,
/// with Copy and Open buttons.
Future<void> showMeetingCodeDialog(
    BuildContext context, Map<String, dynamic> data, String? myName) async {
  final code = (data['code'] ?? data['meeting']?['code'] ?? '') as String;
  final fallback = data['meeting']?['jitsi_url'] as String?;
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Meeting started'),
      content: SizedBox(width: double.maxFinite, child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Share this code with your students:'),
          const SizedBox(height: 16),
          SelectableText(
            code,
            style: Theme.of(ctx)
                .textTheme
                .headlineLarge
                ?.copyWith(letterSpacing: 6, fontWeight: FontWeight.bold),
          ),
        ],
      )),
      actions: [
        TextButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copy'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: code));
            ScaffoldMessenger.of(ctx)
                .showSnackBar(const SnackBar(content: Text('Code copied')));
          },
        ),
        FilledButton.icon(
          icon: const Icon(Icons.videocam),
          label: const Text('Open meeting'),
          onPressed: () {
            Navigator.pop(ctx);
            JitsiService.joinFromResponse(data,
                displayName: myName, fallbackUrl: fallback);
          },
        ),
      ],
    ),
  );
}
