import 'package:web/web.dart' as web;

const _key = 'ranah.voice-navigation-hint.v1';

bool voiceHintDismissed() {
  try {
    return web.window.localStorage.getItem(_key) == 'dismissed';
  } catch (_) {
    return false;
  }
}

void dismissVoiceHint() {
  try {
    web.window.localStorage.setItem(_key, 'dismissed');
  } catch (_) {
    // Browsers can disable storage; closing the hint still works for this visit.
  }
}
