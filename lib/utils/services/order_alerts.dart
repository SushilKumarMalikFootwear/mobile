import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../config/constants/app_constants.dart';
import '../../modules/repository/website_orders_repo.dart';
import 'api_client.dart';
import 'auth_service.dart';

/// Tells the owner about new website orders: a notification when one is placed
/// and the number of orders not confirmed yet (see NewOrdersBadge).
/// Android app only; the web version has neither.
abstract class OrderAlerts {
  /// Orders with status "New". Confirming or cancelling one takes it off.
  static final ValueNotifier<int> newOrders = ValueNotifier(0);

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _channel = AndroidNotificationChannel(
    'new_orders', // same id as in the backend and AndroidManifest.xml
    'New orders',
    description: 'When a customer places an order on the website',
    importance: Importance.high,
  );
  // Firebase shows its notifications under id 0 and tells them apart by tag
  // (the order number). The app does the same, so [clear] works for both.
  static const _notificationId = 0;

  static final _notifications = FlutterLocalNotificationsPlugin();
  static bool _registered = false;

  /// Call once, after the app is on screen.
  static Future<void> start() async {
    if (!_supported) return;
    try {
      await _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
        onDidReceiveNotificationResponse: (_) => _openOrders(),
      );
      await _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);

      FirebaseMessaging.onMessage.listen(_showWhileOpen);
      FirebaseMessaging.onMessageOpenedApp.listen((_) => _openOrders());
      FirebaseMessaging.instance.onTokenRefresh.listen(_register);
      AppLifecycleListener(onResume: refresh);

      // The app was closed and a tap on a notification started it.
      final launch = await _notifications.getNotificationAppLaunchDetails();
      final tapped = await FirebaseMessaging.instance.getInitialMessage();
      if (tapped != null || (launch?.didNotificationLaunchApp ?? false)) {
        _openOrders();
      }
    } catch (e) {
      debugPrint('Order notifications could not start: $e');
    }
    await loggedIn();
  }

  /// Turns notifications on for this phone and loads the number of new orders.
  static Future<void> loggedIn() async {
    if (!_supported || !AuthService.isLoggedIn) return;
    await refresh();
    try {
      await FirebaseMessaging.instance.requestPermission();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _register(token);
    } catch (e) {
      // No internet or no Google Play services; tried again by [refresh].
      debugPrint('Order notifications are not on: $e');
    }
  }

  /// Stops notifications on this phone. Call before the login is removed.
  /// (An expired login keeps them on, so no order is missed.)
  static Future<void> loggingOut() async {
    if (!_supported) return;
    newOrders.value = 0;
    _registered = false;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      await ApiClient.post(ApiUrls.pushDeviceDelete, {
        'token': token,
      }).timeout(const Duration(seconds: 5));
      await _notifications.cancelAll();
    } catch (e) {
      debugPrint('Order notifications could not be turned off: $e');
    }
  }

  static Future<void> _register(String token) async {
    if (!AuthService.isLoggedIn) return;
    final res = await ApiClient.post(ApiUrls.pushDevices, {'token': token});
    _registered = res is Map && res['ok'] == true;
  }

  /// Loads the number of new orders from the backend.
  static Future<void> refresh() async {
    if (!_supported || !AuthService.isLoggedIn) return;
    try {
      final page = await WebsiteOrdersRepository().list(limit: 1);
      setCount(page.byStatus['NEW'] ?? 0);
      if (!_registered) {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null) await _register(token);
      }
    } catch (e) {
      debugPrint('New orders could not be counted: $e'); // keeps the last number
    }
  }

  static void setCount(int count) {
    if (!_supported) return;
    newOrders.value = count;
    // Nothing left to confirm, maybe done on another phone.
    if (count == 0) _ignoreErrors(_notifications.cancelAll());
  }

  /// Removes an order's notification once it has been dealt with.
  static void clear(String orderNo) {
    if (!_supported) return;
    _ignoreErrors(_notifications.cancel(id: _notificationId, tag: orderNo));
  }

  /// A notification that could not be removed is harmless.
  static void _ignoreErrors(Future<void> work) => work.catchError((_) {});

  /// Android shows nothing by itself while the app is open.
  static Future<void> _showWhileOpen(RemoteMessage message) async {
    final n = message.notification;
    if (n != null) {
      await _notifications.show(
        id: _notificationId,
        title: n.title,
        body: n.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            tag: message.data['order_no'] as String?,
          ),
        ),
      );
    }
    await refresh();
  }

  static void _openOrders() {
    final nav = AuthService.navigatorKey.currentState;
    if (nav == null || !AuthService.isLoggedIn) return;
    String? current;
    nav.popUntil((route) {
      current = route.settings.name;
      return true; // only looks, closes nothing
    });
    // Already there: the screen reloads itself when the number changes.
    if (current != RouteConstants.websiteOrders) {
      nav.pushNamed(RouteConstants.websiteOrders);
    }
  }
}
