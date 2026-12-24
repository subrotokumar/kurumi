import 'dart:convert';

import 'package:anilist/anilist.dart';
import 'package:ferry/ferry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kurumi/src/core/utils/utils.functions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:workmanager/workmanager.dart';

final notificationProvider = Provider((ref) => NotificationService());

/// Unique name for the periodic background task.
const String kFetchNotificationsTask = 'fetchAniListNotificationsTask';

/// Tagged logger. Wrapped in try/catch because this may run inside a
/// headless background isolate spawned by Workmanager, where the app's
/// normal `log` (from utils.functions.dart) may depend on state that only
/// exists in the main isolate (Firebase, DI containers, etc.). If the
/// custom logger throws, we fall back to `debugPrint` so a broken logger
/// can never itself be the reason a background task silently fails.
void _log(String message) {
  try {
    log.i('[NotificationService] $message');
  } catch (_) {
    debugPrint('[NotificationService] $message');
  }
}

/// Entry point for background execution. Must be top-level (or static) and
/// annotated with `@pragma('vm:entry-point')` so release-mode tree-shaking
/// doesn't strip it — without the annotation this silently never fires.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    _log('callbackDispatcher invoked for task: $task');
    try {
      switch (task) {
        case kFetchNotificationsTask:
          _log('Scheduled task fired: $kFetchNotificationsTask');
          // Background runs always use the incremental "only new since
          // last check" logic — never re-notify for everything.
          await NotificationService.fetch(checkLast: true);
          break;
        default:
          _log('Unknown task received: $task');
          break;
      }
      return await Future.value(true);
    } catch (e, st) {
      _log('Background task "$task" failed: $e\n$st');
      return Future.value(false);
    }
  });
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// Call once from `main()`, before `runApp`.
  static Future<void> init() async {
    try {
      // initialise the plugin. app_icon needs to be added as a drawable
      // resource to the Android head project
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      final DarwinInitializationSettings initializationSettingsDarwin =
          DarwinInitializationSettings();

      final InitializationSettings initializationSettings =
          InitializationSettings(
            android: initializationSettingsAndroid,
            iOS: initializationSettingsDarwin,
          );

      // v22: `initialize` now takes the settings as a named parameter.
      await _notificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: (details) {},
        // onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );

      // Android 13+ runtime notification permission prompt.
      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();

      await initBackgroundFetch();
    } catch (e, st) {
      _log('init() failed: $e\n$st');
    }
  }

  /// Sets up WorkManager and registers the periodic 30-minute task.
  /// Safe to call repeatedly — `existingWorkPolicy: keep` means calling this
  /// on every app launch won't create duplicate periodic tasks.
  ///
  /// IMPORTANT: Android's WorkManager enforces a hard 15-minute floor for
  /// periodic tasks. Passing a `frequency` below `Duration(minutes: 15)`
  /// causes the native `PeriodicWorkRequest.Builder` to throw when the
  /// request is constructed — this can fail SILENTLY from Dart's
  /// perspective (the task simply never gets registered, and therefore
  /// never fires). Always keep this at 15 minutes or above.
  static Future<void> initBackgroundFetch() async {
    await Workmanager().initialize(callbackDispatcher);

    try {
      await Workmanager().registerPeriodicTask(
        kFetchNotificationsTask,
        kFetchNotificationsTask,
        frequency: const Duration(minutes: 25),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        backoffPolicy: BackoffPolicy.linear,
        backoffPolicyDelay: const Duration(minutes: 5),
      );
      _log('Registered periodic task "$kFetchNotificationsTask" every 30m');
    } catch (e, st) {
      _log('Failed to register periodic task: $e\n$st');
    }
  }

  /// Cancels the periodic background fetch (e.g. on logout).
  static Future<void> cancelBackgroundFetch() async {
    await Workmanager().cancelByUniqueName(kFetchNotificationsTask);
    _log('Cancelled periodic task "$kFetchNotificationsTask"');
  }

  static Future<void> cancelAll() async {
    await _notificationsPlugin.cancelAll();
  }

  /// Fetches AniList notifications and shows a local notification for
  /// each newly-aired episode.
  ///
  /// Set [checkLast] to `true` (the default) to only notify for items
  /// newer than the stored `last_update_timestamp` — this is the normal
  /// incremental behaviour used by the background task, so the user isn't
  /// re-notified for things they've already seen.
  ///
  /// Set [checkLast] to `false` to skip that filter and notify for every
  /// airing notification currently returned by the query, regardless of
  /// timestamp — useful for a manual "resync" / "show all" action
  /// triggered from the UI.
  ///
  /// Every run logs: the last recorded check time, how many notifications
  /// came back from the API, and how many were eligible to be shown.
  ///
  /// Creates its own plugin instance since this may run in a background
  /// isolate that doesn't share state with the foreground singleton.
  static Future<void> fetch({bool checkLast = true}) async {
    final notificationsPlugin = FlutterLocalNotificationsPlugin();

    final InitializationSettings initializationSettings =
        InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        );

    await notificationsPlugin.initialize(settings: initializationSettings);

    final pref = await SharedPreferences.getInstance();
    final isLoggedIn = pref.getBool('isLoggedIn') ?? false;
    if (!isLoggedIn) {
      _log('Skipped: user not logged in');
      return;
    }
    const flutterSecureStorage = FlutterSecureStorage();
    final accessToken = await flutterSecureStorage.read(
      key: 'AniListAccessToken',
      aOptions: const AndroidOptions(),
    );
    if (accessToken == null) {
      _log('Skipped: no access token');
      return;
    }
    await Hive.initFlutter();
    final box = await Hive.openBox('anilist_graphql');
    final last = DateTime.tryParse(pref.getString('lastCacheCleared') ?? '');
    final now = DateTime.now();
    if (last == null) {
    } else if (now.month != last.month || now.difference(last).inDays >= 1) {
      await box.clear();
      pref.setString('lastCacheCleared', now.toString());
    }
    final mediaListBox = await Hive.openBox('mediaListBox');

    final lastTimestamp =
        pref.getInt("last_update_timestamp") ??
        DateTime.now().millisecondsSinceEpoch;
    final lastUpdateTime = DateTime.fromMillisecondsSinceEpoch(lastTimestamp);

    _log(
      'Starting fetch(checkLast: $checkLast) — '
      'last check time: $lastUpdateTime',
    );

    final response = await Client(
      link: HttpLink(
        'https://graphql.anilist.co',
        defaultHeaders: {'Authorization': 'Bearer $accessToken'},
      ),
      cache: Cache(
        store: HiveStore(mediaListBox),
        possibleTypes: possibleTypesMap,
      ),
      defaultFetchPolicies: {OperationType.query: FetchPolicy.CacheAndNetwork},
    ).request(GNotificationsQueryReq((b) => b..vars.reset = false)).first;

    final data = response.data?.Page?.notifications;
    if (data == null) {
      _log('Fetch returned no data (null notifications page)');
      return;
    }

    final int fetchedCount = data.length;
    int eligibleCount = 0;
    DateTime max = lastUpdateTime;

    for (int i = 0; i < data.length; i++) {
      final item = data.elementAt(i);
      final type = item?.G__typename;
      bool isAiring = type == 'AiringNotification';
      if (isAiring) {
        item
            as GNotificationsQueryData_Page_notifications__asAiringNotification;
        DateTime time = DateTime.fromMillisecondsSinceEpoch(
          (item.createdAt ?? 0) * 1000,
        );

        max = max.compareTo(time) > 0 ? max : time;

        // When checkLast is true, only notify for items newer than the
        // last recorded timestamp. When false, notify for everything.
        final bool shouldNotify =
            !checkLast || time.compareTo(lastUpdateTime) > 0;

        if (shouldNotify) {
          eligibleCount++;

          final http.Response response = await http.get(
            Uri.parse(item.media?.coverImage?.large ?? ''),
          );
          StyleInformation bigPictureStyleInformation =
              BigPictureStyleInformation(
                ByteArrayAndroidBitmap.fromBase64String(
                  base64Encode(response.bodyBytes),
                ),
                largeIcon: ByteArrayAndroidBitmap.fromBase64String(
                  base64Encode(response.bodyBytes),
                ),
              );

          // v22: `show` now takes named parameters.
          await notificationsPlugin.show(
            id: item.id,
            title: item.media?.title?.userPreferred ?? 'New episode aired',
            body: 'Episode ${item.episode} aired',
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                "kurumi-new-ep",
                "kurumi-new-ep-channel",
                channelDescription: 'New Episode Alert!',
                importance: Importance.max,
                priority: Priority.high,
                ticker: 'ticker',
                styleInformation: bigPictureStyleInformation,
              ),
            ),
          );
        }
      } else {
        item
            as GNotificationsQueryData_Page_notifications__asRelatedMediaAdditionNotification;
      }
    }

    _log(
      'Finished fetch(checkLast: $checkLast) — '
      'last check time: $lastUpdateTime, '
      'fetched: $fetchedCount, '
      'eligible for show: $eligibleCount',
    );

    // Only advance the stored checkpoint when doing an incremental check.
    // A full "notify all" resync shouldn't move the checkpoint forward,
    // since it wasn't driven by the timestamp filter in the first place.
    if (checkLast) {
      await pref.setInt("last_update_timestamp", max.millisecondsSinceEpoch);
    }
  }
}
