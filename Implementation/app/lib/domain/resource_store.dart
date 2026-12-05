/// resource_store.dart — M9-D. The ONLY file that imports shared_preferences.
///
/// Keeps the last safety-resource list the server served, so emergency numbers still render
/// with no connection (M1 SF-06/07). What it holds is POLICY DATA — names and numbers of
/// public services — and never anything about the person: not their jurisdiction choice, not
/// a date, not a plan id in the clear (a plan's list is keyed by a scope string the caller
/// builds, and the value is only the public list).
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'safety_resources.dart';

class PrefsResourceStore implements ResourceStore {
  const PrefsResourceStore();

  static String _key(String scope) => 'safety_resources.v1.$scope';

  @override
  Future<SavedResources?> read(String scope) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(scope));
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return SavedResources(
        SafetyResources.fromJson(j['resources'] as Map<String, dynamic>),
        DateTime.parse(j['saved_at'] as String),
      );
    } catch (_) {
      // A damaged copy is no copy: the screen says so rather than showing a wrong number.
      return null;
    }
  }

  @override
  Future<void> write(
    String scope,
    SafetyResources resources,
    DateTime at,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key(scope),
        jsonEncode({
          'resources': resources.toJson(),
          'saved_at': at.toUtc().toIso8601String(),
        }),
      );
    } catch (_) {
      // Not saving is not a failure of the screen in front of the person.
    }
  }
}
