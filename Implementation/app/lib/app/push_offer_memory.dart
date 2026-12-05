// push_offer_memory.dart — M11-F. Whether the post-match notifications offer has been made on this
// install, so it is made once and never nags.

import 'package:shared_preferences/shared_preferences.dart';

abstract class PushOfferMemory {
  Future<bool> wasOffered();
  Future<void> markOffered();
}

class SharedPrefsPushOfferMemory implements PushOfferMemory {
  static const _key = 'push_offer.v1.shown';

  @override
  Future<bool> wasOffered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key) ?? false;
    } catch (_) {
      // FAILS SAFE: storage we cannot read is treated as "already offered", so a broken store can
      // never turn into a prompt on every match. The Notifications setting still turns push on.
      return true;
    }
  }

  @override
  Future<void> markOffered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } catch (_) {
      // Not remembering is not a failure of the screen in front of the person.
    }
  }
}
