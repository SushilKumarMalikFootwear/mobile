import 'package:flutter/material.dart';

import '../../config/constants/app_constants.dart';
import '../../config/theme/app_theme.dart';
import '../../utils/services/auth_service.dart';
import '../../utils/services/order_alerts.dart';
import '../models/drawer_option.dart';
import 'new_orders_badge.dart';

class MyDrawer extends StatelessWidget {
  final String userid;
  const MyDrawer(this.userid, this.drawerOptions, {super.key});
  final List<DrawerOption> drawerOptions;

  void _navigateTo(BuildContext context, String route) {
    Navigator.pushNamed(context, route, arguments: {'userid': userid});
  }

  static IconData _iconFor(String route) {
    if (route == RouteConstants.manageProducts)
      return Icons.inventory_2_outlined;
    if (route == RouteConstants.websiteOrders)
      return Icons.shopping_bag_outlined;
    if (route == RouteConstants.websitePosters)
      return Icons.view_carousel_outlined;
    if (route == RouteConstants.invoices) return Icons.receipt_long_outlined;
    if (route == RouteConstants.traderFinances)
      return Icons.account_balance_wallet_outlined;
    if (route == RouteConstants.salesReport) return Icons.bar_chart_rounded;
    if (route == RouteConstants.monthlySales)
      return Icons.calendar_month_outlined;
    if (route == RouteConstants.traderFinancesLogs)
      return Icons.menu_book_outlined;
    if (route == RouteConstants.salesInsights) return Icons.insights_outlined;
    return Icons.circle_outlined;
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need your password and an email code to log in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await OrderAlerts.loggingOut();
    AuthService.logout();
  }

  @override
  Widget build(BuildContext context) {
    final email = AuthService.email ?? userid;
    return Column(
      children: [
        GlossyPanel(
          borderRadius: const BorderRadius.only(
            bottomRight: Radius.circular(28),
            topRight: Radius.circular(24),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'N.D.',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'N.D. Footwear',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: drawerOptions.length,
            itemBuilder: (context, index) {
              final option = drawerOptions[index];
              final active = option.isActive;
              final icon = Icon(
                _iconFor(option.route),
                color: active ? AppColors.blue : AppColors.textMuted,
              );
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Material(
                  color: active ? AppColors.blueSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: option.route == RouteConstants.websiteOrders
                        ? NewOrdersBadge(child: icon)
                        : icon,
                    title: Text(
                      option.name,
                      style: TextStyle(
                        color: active ? AppColors.blue : AppColors.text,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 15.5,
                      ),
                    ),
                    trailing: active
                        ? Container(
                            width: 6,
                            height: 22,
                            decoration: BoxDecoration(
                              gradient: AppColors.gloss,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          )
                        : null,
                    onTap: () {
                      if (active) {
                        Navigator.pop(context);
                      } else {
                        _navigateTo(context, option.route);
                      }
                    },
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.logout_rounded, color: AppColors.danger),
            title: const Text(
              'Log out',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: () => _confirmLogout(context),
          ),
        ),
      ],
    );
  }
}
