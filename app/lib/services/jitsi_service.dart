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
