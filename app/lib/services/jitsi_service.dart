import 'package:flutter/foundation.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';
import 'package:url_launcher/url_launcher.dart';

/// Joins a Jitsi room inside the app on Android/iOS.
/// Falls back to opening the link in the browser (web, desktop, or any error).
class JitsiService {
  static final JitsiMeet _jitsi = JitsiMeet();

  static bool get _inAppSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Joins using the info the backend returns (JaaS token, server, room).
  /// [data] is the whole API response; uses data['jitsi'] when present.
  static Future<void> joinFromResponse(Map<String, dynamic> data,
      {String? displayName, String? fallbackUrl}) async {
    final info = data['jitsi'];
    if (info is Map && info['room'] != null) {
      final fallback = (info['url'] ?? fallbackUrl ?? '') as String;
      if (_inAppSupported) {
        try {
          final options = JitsiMeetConferenceOptions(
            serverURL: info['server'] as String,
            room: info['room'] as String,
            token: info['token'] as String?,
            userInfo: JitsiMeetUserInfo(displayName: displayName),
          );
          await _jitsi.join(options);
          return;
        } catch (_) {}
      }
      if (fallback.isNotEmpty) {
        await launchUrl(Uri.parse(fallback),
            mode: LaunchMode.externalApplication);
      }
      return;
    }
    final url = (data['jitsi_url'] ?? fallbackUrl) as String?;
    if (url != null) await join(url, displayName: displayName);
  }

  static Future<void> join(String url, {String? displayName}) async {
    final uri = Uri.parse(url);
    if (_inAppSupported && uri.pathSegments.isNotEmpty) {
      try {
        final options = JitsiMeetConferenceOptions(
          serverURL: '${uri.scheme}://${uri.host}',
          room: uri.pathSegments.last,
          userInfo: JitsiMeetUserInfo(displayName: displayName),
        );
        await _jitsi.join(options);
        return;
      } catch (_) {
        // fall through to the browser
      }
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
