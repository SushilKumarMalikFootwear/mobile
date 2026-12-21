import 'package:flutter/material.dart';

import '../../utils/services/order_alerts.dart';

/// Puts the number of new website orders on [child]; nothing when there are none.
class NewOrdersBadge extends StatelessWidget {
  final Widget child;
  const NewOrdersBadge({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: OrderAlerts.newOrders,
    child: child,
    builder: (_, count, child) => Badge.count(
      count: count,
      isLabelVisible: count > 0,
      child: child,
    ),
  );
}
