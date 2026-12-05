/// push.dart — what the app needs from a push transport, and nothing of who
/// provides it.
///
/// THE SAME BOUNDARY THE CALLING LAYER HAS, for the same reason: exactly one
/// file in this client imports the vendor SDK (`fcm_push.dart`), so the vendor
/// can be replaced, stubbed in a test, or absent in a fixture build without the
/// rest of the app knowing it exists. A widget test cannot run Firebase, and a
/// product whose notification logic can only be exercised on a device is a
/// product whose notification logic is not tested.
///
/// WHAT A PUSH IS ALLOWED TO BE, in this product: a title, built server-side
/// from a reviewed template plus a display name, and opaque routing ids. There
/// is no field here for message content, a game answer, a chemistry value, a
/// consent decision or a report narrative, because there is no path by which
/// one could arrive — `app.claim_notifications` builds the sentence and the
/// client never writes one.
///
/// AND A NOTIFICATION IS NOT A CAPABILITY. `PushOpen` carries ids that grant
/// nothing: opening the target re-asks the server, which decides whether this
/// account may see it. A stale push for a conversation the person has since
/// been blocked out of opens a refusal, not a conversation.
library;

/// What a tapped notification asks the app to open.
class PushOpen {
  const PushOpen({required this.notificationClass, this.conversationId});

  /// The class, e.g. `chat.message`. Routing only.
  final String notificationClass;

  /// Opaque. Re-authorized at the server when the target is opened.
  final String? conversationId;
}

/// Whether the person has granted the platform permission to post at all.
enum PushPermission {
  granted,
  denied,

  /// Asked and not yet answered, or a platform that does not require it.
  undetermined,
}

abstract class PushTokens {
  /// Asks the platform, at the moment the person turns push on.
  ///
  /// NEVER AT LAUNCH. A permission dialog on a splash screen is a question
  /// about a feature the person has not met yet, and the usual answer is no —
  /// which on Android 13+ is sticky.
  Future<PushPermission> requestPermission();

  /// What the platform has ALREADY decided — never asks (M11-F). Re-registration at launch reads
  /// this, so a launch can never raise the system dialog; only a person's own action, or the
  /// post-match offer they accept, calls [requestPermission].
  Future<PushPermission> currentPermission();

  /// This device's token, or null if there is none to give.
  ///
  /// Null is a real answer: permission refused, no Play services, or a build
  /// with no Firebase configuration. The caller registers nothing rather than
  /// inventing a token, and the person is simply not reachable by push.
  Future<String?> token();

  /// A token can rotate without anybody tapping anything — a restore, a
  /// reinstall, or the platform's own schedule. A client that reads the token
  /// once at install is a client that silently stops receiving notifications
  /// weeks later.
  Stream<String> get tokenRefreshes;

  /// Taps. Includes the one that launched the app from cold, which arrives
  /// before any listener could exist and is therefore replayed on subscribe.
  Stream<PushOpen> get opens;

  /// Messages that arrive while the app is in the foreground.
  ///
  /// The platform does not post these itself on Android. The product decision
  /// is deliberate and lives in the controller: a notification for the
  /// conversation already on screen would be noise about something the person
  /// is already reading.
  Stream<PushOpen> get foregroundMessages;

  /// Drops this device's token at the provider.
  ///
  /// Sign-out revokes server-side too; this is the other half, so a handed-on
  /// phone stops being addressable rather than merely being unregistered in a
  /// table it can no longer read.
  Future<void> discard();
}

/// Built lazily and asynchronously, because constructing it initializes the
/// vendor SDK — which must not happen at launch in a build that may never ask
/// for push at all.
typedef PushTokensFactory = Future<PushTokens> Function();
