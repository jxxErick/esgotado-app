import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logging/logging.dart';
import 'package:timezone/timezone.dart';

/// Notices of the same kind. On Android the person can silence one of them and
/// keep the others.
typedef NoticeChannel = ({
  String id,
  String name,
  String detail,

  /// What the button of its notices says. It does the same as a touch on the
  /// rest of them.
  String button,

  /// Shows over whatever is on the screen.
  bool isUrgent,
});

/// The notifications of the phone. What they say, and when, is up to whoever
/// asks for them.
class NoticeService({
  /// Of the icon, where the system paints it.
  required final Color _color,
}) {
  static final _log = Logger('NoticeService');

  /// In `res/drawable`, and in the `keep.xml` that saves it from the cleaning
  /// of the release.
  static const icon = 'ic_notice';
  static const _button = 'open';

  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  IOSFlutterLocalNotificationsPlugin? get _iPhone =>
      _plugin.resolvePlatformSpecificImplementation();

  /// Comes before everything else. Gives what was in the notice that opened the
  /// app, when one did.
  Future<String?> open({
    required Iterable<NoticeChannel> channels,
    required ValueChanged<String> onTouched,
  }) => _try('open', otherwise: null, () async {
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings(icon),
        // Nobody is asked for anything before wanting something.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            for (final channel in channels)
              DarwinNotificationCategory(
                channel.id,
                actions: [
                  .plain(_button, channel.button, options: {.foreground}),
                ],
              ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: (touch) {
        if (touch.payload case final payload?) onTouched(payload);
      },
    );
    for (final channel in channels) {
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          channel.id,
          channel.name,
          description: channel.detail,
          importance: _importanceOf(channel),
        ),
      );
    }
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch != null && launch.didNotificationLaunchApp
        ? launch.notificationResponse?.payload
        : null;
  });

  Future<bool> isAllowed(NoticeChannel channel) =>
      _try('ask about', otherwise: false, () async {
        final android = _android;
        if (android == null) {
          final iPhone = await _iPhone?.checkPermissions();
          return iPhone?.isEnabled ?? false;
        }
        if (!(await android.areNotificationsEnabled() ?? false)) return false;
        final channels = await android.getNotificationChannels();
        return !(channels ?? const []).any(
          (it) => it.id == channel.id && it.importance == .none,
        );
      });

  /// An iPhone is always on time.
  Future<bool> canBeOnTime() => _try(
    'ask about the hour of',
    otherwise: false,
    () async => await _android?.canScheduleExactNotifications() ?? true,
  );

  Future<void> askToNotify() => _try('ask for', otherwise: null, () async {
    await _android?.requestNotificationsPermission();
    await _iPhone?.requestPermissions(alert: true, sound: true);
  });

  Future<void> askToBeOnTime() => _try(
    'ask for the hour of',
    otherwise: null,
    () async => await _android?.requestExactAlarmsPermission(),
  );

  Future<void> openSettings() => _try(
    'open the settings of',
    otherwise: null,
    _plugin.openAppNotificationSettings,
  );

  /// The one with the same [id] gives its place. The hour is of this phone.
  Future<void> schedule(
    int id, {
    required DateTime at,
    required String title,
    required String body,
    required String payload,
    required NoticeChannel channel,
    required bool isOnTime,
  }) => _try('schedule', otherwise: null, () async {
    Future<void> send(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      // An hour is the same everywhere, even for whoever is travelling.
      scheduledDate: TZDateTime.from(_wholeSecondFrom(at), UTC),
      title: title,
      body: body,
      payload: payload,
      notificationDetails: _detailsOf(channel, body: body),
      androidScheduleMode: mode,
    );
    if (!isOnTime) return await send(.inexactAllowWhileIdle);
    try {
      await send(.exactAllowWhileIdle);
    } on PlatformException {
      // The person took the permission back a moment ago.
      await send(.inexactAllowWhileIdle);
    }
  });

  Future<void> cancel(int id) =>
      _try('cancel', otherwise: null, () => _plugin.cancel(id: id));

  Future<void> cancelAll() =>
      _try('cancel', otherwise: null, _plugin.cancelAll);

  /// The package drops what goes over a second: the phone would ring before the
  /// hour.
  static DateTime _wholeSecondFrom(DateTime at) {
    final second = at.copyWith(millisecond: 0, microsecond: 0);
    return second == at ? at : second.add(const Duration(seconds: 1));
  }

  NotificationDetails _detailsOf(
    NoticeChannel channel, {
    required String body,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      channel.id,
      channel.name,
      channelDescription: channel.detail,
      importance: _importanceOf(channel),
      // What the ones before Android 8 have in the place of the channel.
      priority: channel.isUrgent ? .max : .defaultPriority,
      category: .reminder,
      color: _color,
      // The words may not fit in a line.
      styleInformation: BigTextStyleInformation(body),
      actions: [
        AndroidNotificationAction(
          _button,
          channel.button,
          showsUserInterface: true,
        ),
      ],
    ),
    iOS: DarwinNotificationDetails(categoryIdentifier: channel.id),
  );

  static Importance _importanceOf(NoticeChannel channel) =>
      channel.isUrgent ? .max : .defaultImportance;

  /// A phone that does not cooperate is no reason to stop the app: the hour is
  /// on the screen too.
  static Future<T> _try<T>(
    String what,
    Future<T> Function() ask, {
    required T otherwise,
  }) async {
    try {
      return await ask();
    } on PlatformException catch (error) {
      _log.warning('Could not $what the notices: ${error.code}');
      return otherwise;
    }
  }
}
