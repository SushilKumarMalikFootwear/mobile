import 'package:footwear/config/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/constants/app_constants.dart';
import '../../config/constants/drawer_options_list.dart';
import '../../utils/services/order_alerts.dart';
import '../../utils/widgets/toast.dart';
import '../models/website_order.dart';
import '../repository/website_orders_repo.dart';
import '../widgets/drawer.dart';

/// Orders placed on the customer website. Changing a status here does not
/// change stock; create the invoice as usual when the pair is sold.
class WebsiteOrdersScreen extends StatefulWidget {
  const WebsiteOrdersScreen({super.key});

  @override
  State<WebsiteOrdersScreen> createState() => _WebsiteOrdersScreenState();
}

class _WebsiteOrdersScreenState extends State<WebsiteOrdersScreen> {
  final repo = WebsiteOrdersRepository();
  final DrawerOptionList drawerList = DrawerOptionList();
  final TextEditingController searchCtrl = TextEditingController();
  final money = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  String status = 'NEW';
  List<WebsiteOrder> orders = [];
  Map<String, int> counts = {};
  int total = 0;
  int page = 1;
  bool loading = true;
  bool loadingMore = false;
  String? error;

  @override
  void initState() {
    super.initState();
    OrderAlerts.newOrders.addListener(_onNewOrders);
    _load();
  }

  @override
  void dispose() {
    OrderAlerts.newOrders.removeListener(_onNewOrders);
    super.dispose();
  }

  /// An order came in (or was handled elsewhere) while this screen is open.
  void _onNewOrders() {
    if (!loading && OrderAlerts.newOrders.value != (counts['NEW'] ?? 0)) _load();
  }

  Future<void> _load({bool more = false}) async {
    setState(() {
      if (more) {
        loadingMore = true;
      } else {
        loading = true;
        error = null;
      }
    });
    try {
      final next = more ? page + 1 : 1;
      final res = await repo.list(
        status: status,
        search: searchCtrl.text,
        page: next,
      );
      if (!mounted) return;
      setState(() {
        page = next;
        orders = more ? [...orders, ...res.orders] : res.orders;
        total = res.total;
        counts = res.byStatus;
      });
      OrderAlerts.setCount(counts['NEW'] ?? 0);
    } catch (e) {
      if (mounted)
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          loadingMore = false;
        });
      }
    }
  }

  Future<void> _changeStatus(WebsiteOrder order, String newStatus) async {
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Mark ${order.orderNo} as ${WebsiteOrder.statusLabels[newStatus]}?',
        ),
        content: TextField(
          controller: noteCtrl,
          decoration: const InputDecoration(
            labelText: 'Note (optional)',
            hintText: 'e.g. delivered by Porter',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await repo.updateStatus(
        order.orderNo,
        newStatus,
        note: noteCtrl.text.trim(),
      );
      if (newStatus != 'NEW') OrderAlerts.clear(order.orderNo);
      if (!mounted) return;
      createToast(
        '${order.orderNo} marked ${WebsiteOrder.statusLabels[newStatus]}',
        context,
      );
      _load();
    } catch (e) {
      if (mounted)
        createToast(e.toString().replaceFirst('Exception: ', ''), context);
    }
  }

  Future<void> _setDelivery(WebsiteOrder order) async {
    final ctrl = TextEditingController(
      text: order.deliveryCharge?.toString() ?? '',
    );
    String? error;
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text('Delivery charge for ${order.orderNo}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  labelText: 'Amount',
                  hintText: 'e.g. 30',
                  errorText: error,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter 0 for free delivery. Leave empty if not decided yet.',
                style: TextStyle(color: Colors.grey[700], fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final t = ctrl.text.trim();
                if (t.isNotEmpty && int.tryParse(t) == null) {
                  setDialog(() => error = 'Enter a whole number of rupees');
                  return;
                }
                Navigator.pop(ctx, t);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (value == null) return;
    try {
      final saved = await repo.setDeliveryCharge(
        order.orderNo,
        value.isEmpty ? null : int.parse(value),
      );
      if (!mounted) return;
      setState(() => order.deliveryCharge = saved);
      createToast(
        saved == null
            ? 'Delivery charge removed'
            : 'Delivery charge ${money.format(saved)} saved',
        context,
      );
    } catch (e) {
      if (mounted)
        createToast(e.toString().replaceFirst('Exception: ', ''), context);
    }
  }

  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      createToast(
        'Could not open ${uri.scheme == 'tel' ? 'the dialler' : 'WhatsApp'}',
        context,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final drawerOptions = drawerList.drawerOptions
        .map((o) => o..isActive = o.name == AppBarTitle.websiteOrders)
        .toList();
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: GlossyAppBar(
          title: Text(AppBarTitle.websiteOrders),
          actions: [
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
            ),
          ],
        ),
        drawer: Drawer(child: MyDrawer('Sushil', drawerOptions)),
        body: SafeArea(
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                child: Row(
                  children: WebsiteOrder.statuses.map((s) {
                    final n = counts[s] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${WebsiteOrder.statusLabels[s]} ($n)'),
                        selected: status == s,
                        onSelected: (_) {
                          status = s;
                          _load();
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: TextField(
                  controller: searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                    hintText: 'Search order no., name or phone',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    if (orders.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            Center(
              child: Text(
                'No ${WebsiteOrder.statusLabels[status]!.toLowerCase()} orders.',
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 24),
        itemCount: orders.length + (orders.length < total ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == orders.length) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: loadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton(
                        onPressed: () => _load(more: true),
                        child: const Text('Load more'),
                      ),
              ),
            );
          }
          return _orderCard(orders[i]);
        },
      ),
    );
  }

  static const _statusColors = {
    'NEW': AppColors.blue,
    'CONFIRMED': Color(0xFF6A3FD1),
    'DELIVERED': AppColors.success,
    'CANCELLED': AppColors.danger,
  };

  Widget _statusPill(String s) {
    final c = _statusColors[s] ?? AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        WebsiteOrder.statusLabels[s] ?? s,
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _orderCard(WebsiteOrder o) {
    final date = DateFormat('d MMM, h:mm a').format(o.createdAt);
    final waText =
        'Hi ${o.name}, this is N.D. Footwear about your order ${o.orderNo}.';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  o.orderNo,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 8),
                _statusPill(o.status),
                const Spacer(),
                Text(
                  date,
                  style: TextStyle(color: Colors.grey[700], fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...o.items.map(
              (it) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: it.image != null
                            ? Image.network(
                                it.image!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    Container(color: Colors.grey[200]),
                              )
                            : Container(
                                color: Colors.grey[200],
                                child: const Icon(
                                  Icons.image_not_supported,
                                  size: 18,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${it.name}\n${it.color} · Size ${it.size} × ${it.quantity}',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    Text(
                      money.format(it.price * it.quantity),
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            Row(
              children: [
                Text('${o.pairs} ${o.pairs == 1 ? 'pair' : 'pairs'}'),
                const Spacer(),
                Text(money.format(o.total)),
              ],
            ),
            Row(
              children: [
                const Text('Delivery'),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => _setDelivery(o),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          o.deliveryCharge == null ? Icons.add : Icons.edit,
                          size: 16,
                          color: AppColors.blue,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          o.deliveryCharge == null ? 'Add' : 'Change',
                          style: const TextStyle(
                            color: AppColors.blue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  o.deliveryCharge == null
                      ? 'Not set'
                      : o.deliveryCharge == 0
                      ? 'Free'
                      : money.format(o.deliveryCharge),
                  style: TextStyle(
                    color: o.deliveryCharge == null ? Colors.orange[800] : null,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Spacer(),
                Text(
                  'Total ${money.format(o.grandTotal)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(o.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(o.phone),
            Text(o.address, style: TextStyle(color: Colors.grey[800])),
            if (o.note != null && o.note!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Note: ${o.note}',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _open(Uri.parse('tel:${o.phone}')),
                  icon: const Icon(Icons.call, size: 18),
                  label: const Text('Call'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _open(
                    Uri.parse(
                      'https://wa.me/91${o.phone}?text=${Uri.encodeComponent(waText)}',
                    ),
                  ),
                  icon: const Icon(Icons.chat, size: 18),
                  label: const Text('WhatsApp'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: WebsiteOrder.statuses
                  .where((s) => s != o.status)
                  .map(
                    (s) => TextButton(
                      onPressed: () => _changeStatus(o, s),
                      style: TextButton.styleFrom(
                        foregroundColor: s == 'CANCELLED'
                            ? Colors.red[700]
                            : null,
                      ),
                      child: Text('Mark ${WebsiteOrder.statusLabels[s]}'),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
