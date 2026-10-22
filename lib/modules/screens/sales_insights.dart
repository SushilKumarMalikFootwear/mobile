import 'package:flutter/material.dart';
import 'package:footwear/modules/repository/invoice_repo.dart';

import '../../config/constants/app_constants.dart';
import '../../config/constants/drawer_options_list.dart';
import '../../utils/widgets/custom_dropdown.dart';
import '../models/drawer_option.dart';
import '../widgets/drawer.dart';

class SalesInsightsScreen extends StatefulWidget {
  const SalesInsightsScreen({super.key});

  @override
  State<SalesInsightsScreen> createState() => _SalesInsightsScreenState();
}

class _SalesInsightsScreenState extends State<SalesInsightsScreen> {
  static const String _thisMonth = 'This month';
  static const String _nextMonth = 'Next month';
  static const String _next3Months = 'This + next 2 months';
  static const String _lastMonth = 'Last month';
  static const String _custom = 'Custom range';
  static const List<String> _presets = [
    _thisMonth,
    _nextMonth,
    _next3Months,
    _lastMonth,
    _custom,
  ];
  static const Map<String, String> _soldAtOptions = {
    'All': 'ALL',
    'Shop': 'SHOP',
    'Home': 'HOME',
  };
  static const List<String> _monthNames = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final InvoiceRepository invoiceRepo = InvoiceRepository();
  final DrawerOptionList list = DrawerOptionList();
  final TextEditingController growthController =
      TextEditingController(text: '10');

  String preset = _thisMonth;
  String soldAt = 'All';
  late DateTime startDate;
  late DateTime endDate;
  bool forceGrowth = false;
  bool adjustByPace = false;
  bool showStockPlan = false;
  String actionFilter = 'ALL';
  Future<Map<String, dynamic>?>? insightsFuture;

  @override
  void initState() {
    super.initState();
    _applyPreset(_thisMonth);
    _load();
  }

  @override
  void dispose() {
    growthController.dispose();
    super.dispose();
  }

  void _applyPreset(String value) {
    final now = DateTime.now();
    switch (value) {
      case _nextMonth:
        startDate = DateTime(now.year, now.month + 1, 1);
        endDate = DateTime(now.year, now.month + 2, 0);
        break;
      case _next3Months:
        startDate = DateTime(now.year, now.month, 1);
        endDate = DateTime(now.year, now.month + 3, 0);
        break;
      case _lastMonth:
        startDate = DateTime(now.year, now.month - 1, 1);
        endDate = DateTime(now.year, now.month, 0);
        break;
      default:
        startDate = DateTime(now.year, now.month, 1);
        endDate = DateTime(now.year, now.month + 1, 0);
    }
  }

  String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _pretty(DateTime d) => '${d.day} ${_monthNames[d.month]} ${d.year}';

  void _load() {
    setState(() {
      insightsFuture = invoiceRepo.fetchSalesInsights(
        startDate: _ymd(startDate),
        endDate: _ymd(endDate),
        soldAt: _soldAtOptions[soldAt]!,
        growthPct: num.tryParse(growthController.text),
        forceGrowth: forceGrowth,
        adjustByPace: adjustByPace,
      );
    });
  }

  Future<void> _onPresetChange(String value) async {
    if (value == _custom) {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(DateTime.now().year + 2, 12, 31),
        initialDateRange: DateTimeRange(start: startDate, end: endDate),
      );
      if (range == null) return;
      startDate = range.start;
      endDate = range.end;
    } else {
      _applyPreset(value);
    }
    preset = value;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    List<DrawerOption> drawerOptionList = list.drawerOptions.map((option) {
      option.isActive = option.name == AppBarTitle.salesInsights;
      return option;
    }).toList();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        appBar: AppBar(
          title: Text(
            AppBarTitle.salesInsights,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          centerTitle: true,
          backgroundColor: const Color(0xFF34B4FF),
          elevation: 1,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [Tab(text: 'Labels'), Tab(text: 'Categories')],
          ),
        ),
        drawer: Drawer(child: MyDrawer('Sushil', drawerOptionList)),
        body: Column(
          children: [
            _buildFilters(),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>?>(
                future: insightsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data = snapshot.data;
                  if (data == null) {
                    return Center(
                      child: TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Could not load insights. Retry'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      _buildSummary(data),
                      _buildViewSwitch(),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildTab(
                              Map<String, dynamic>.from(data['labels']),
                              data,
                            ),
                            _buildTab(
                              Map<String, dynamic>.from(data['categories']),
                              data,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // FILTERS
  // =====================================================

  Widget _buildFilters() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: CustomDropDown(
                  value: preset,
                  hint: 'Period',
                  items: _presets,
                  onChange: (value) => _onPresetChange(value),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: CustomDropDown(
                  value: soldAt,
                  hint: 'Sold at',
                  items: _soldAtOptions.keys.toList(),
                  onChange: (value) {
                    soldAt = value;
                    _load();
                  },
                ),
              ),
            ],
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                '${_pretty(startDate)} – ${_pretty(endDate)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Growth ${growthController.text}%${forceGrowth ? ' (all items)' : ' (default)'}'
                '${adjustByPace ? ' · pace adjusted' : ''}',
                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
              ),
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: growthController,
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Growth %',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _load(),
                      ),
                    ),
                    Expanded(
                      child: CheckboxListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 8),
                        value: forceGrowth,
                        title: const Text('Use for all items'),
                        subtitle: const Text(
                          'Otherwise only when there is 1 year of history',
                        ),
                        onChanged: (value) {
                          forceGrowth = value ?? false;
                          _load();
                        },
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: adjustByPace,
                  title: const Text('Adjust expected by current pace'),
                  subtitle: const Text(
                    'Scale expected demand by how this season is running vs last year so far',
                  ),
                  onChanged: (value) {
                    adjustByPace = value;
                    _load();
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _load,
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // SUMMARY
  // =====================================================

  Widget _buildSummary(Map<String, dynamic> data) {
    final totals = Map<String, dynamic>.from(data['totals']);
    final period = Map<String, dynamic>.from(data['period']);
    final num s = totals['S'] ?? 0;
    final num ly = totals['LY'] ?? 0;
    final num lyToDate = totals['LY_toDate'] ?? 0;
    final num? pace = totals['pace'];
    final bool started = period['started'] == true;
    final bool ended = period['ended'] == true;

    String status;
    if (!started) {
      status = 'Not started yet — planning view';
    } else if (ended) {
      status = 'Completed period';
    } else {
      status = 'Day ${period['daysElapsed']} of ${period['daysTotal']}';
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(status, style: TextStyle(color: Colors.grey[700])),
            const SizedBox(height: 8),
            Row(
              children: [
                _statTile('Sold so far', '$s pairs', '₹${totals['revenue']}'),
                _statTile(
                  'Last year (full)',
                  '$ly pairs',
                  '₹${totals['LY_revenue']}',
                ),
                if (started && !ended)
                  _statTile(
                    'Last year to date',
                    '$lyToDate pairs',
                    pace == null ? '' : 'pace ×$pace',
                    color: _paceColor(pace),
                  )
                else
                  _statTile('Profit', '₹${totals['profit']}', ''),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color? _paceColor(num? pace) {
    if (pace == null) return null;
    if (pace >= 1.3) return Colors.green[700];
    if (pace <= 0.7) return Colors.red[700];
    return null;
  }

  Widget _statTile(String title, String value, String sub, {Color? color}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          if (sub.isNotEmpty)
            Text(sub, style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }

  Widget _buildViewSwitch() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Most / Least')),
          ButtonSegment(value: true, label: Text('Stock plan')),
        ],
        selected: {showStockPlan},
        onSelectionChanged: (value) =>
            setState(() => showStockPlan = value.first),
      ),
    );
  }

  // =====================================================
  // TABS
  // =====================================================

  Widget _buildTab(Map<String, dynamic> section, Map<String, dynamic> data) {
    return showStockPlan
        ? _buildStockPlan(section)
        : _buildRanking(section, data);
  }

  Widget _buildRanking(
    Map<String, dynamic> section,
    Map<String, dynamic> data,
  ) {
    final top = List<Map<String, dynamic>>.from(
      (section['top'] as List).map((e) => Map<String, dynamic>.from(e)),
    );
    final bottom = List<Map<String, dynamic>>.from(
      (section['bottom'] as List).map((e) => Map<String, dynamic>.from(e)),
    );
    final zeroSales = List<String>.from(section['zeroSales'] ?? []);
    final bool byLastYear = section['rankedBy'] == 'LY';

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        if (byLastYear)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Period has not started — ranked by last year\'s sales for the same dates.',
              style: TextStyle(color: Colors.grey[700]),
            ),
          ),
        _sectionHeader('Most selling', Colors.green[700]!),
        if (top.isEmpty) _emptyText(),
        ...top.asMap().entries.map(
          (e) => _rankRow(e.key + 1, e.value, byLastYear),
        ),
        const SizedBox(height: 12),
        _sectionHeader('Least selling', Colors.orange[800]!),
        if (bottom.isEmpty) _emptyText(),
        ...bottom.asMap().entries.map(
          (e) => _rankRow(e.key + 1, e.value, byLastYear),
        ),
        if (zeroSales.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: ExpansionTile(
              title: Text('No sales in this period (${zeroSales.length})'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: zeroSales
                      .map(
                        (name) => Chip(
                          label: Text(name),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _rankRow(int rank, Map<String, dynamic> row, bool byLastYear) {
    final num s = row['S'] ?? 0;
    final num ly = row['LY'] ?? 0;
    final num value = byLastYear ? ly : s;
    String change = '';
    Color? changeColor;
    if (!byLastYear && ly > 0) {
      final pct = ((s - ly) / ly * 100).round();
      change = '${pct >= 0 ? '▲' : '▼'} ${pct.abs()}% vs LY';
      changeColor = pct >= 0 ? Colors.green[700] : Colors.red[700];
    }
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: ListTile(
        dense: true,
        leading: CircleAvatar(
          radius: 14,
          backgroundColor: const Color(0xFF34B4FF),
          child: Text(
            '$rank',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
        title: Text(
          row['key'].toString(),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('Last year $ly · In stock ${row['K']}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$value pairs',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (change.isNotEmpty)
              Text(change, style: TextStyle(fontSize: 11, color: changeColor)),
          ],
        ),
        onTap: () => _showDetails(row),
      ),
    );
  }

  static const Map<String, String> _actionNames = {
    'ALL': 'All',
    'STOCK_UP': 'Stock up',
    'REDUCE': 'Reduce',
    'DEAD': 'Dead stock',
    'OK': 'OK',
  };

  Color _actionColor(String action) {
    switch (action) {
      case 'STOCK_UP':
        return Colors.green[700]!;
      case 'REDUCE':
        return Colors.orange[800]!;
      case 'DEAD':
        return Colors.red[700]!;
      default:
        return Colors.grey[600]!;
    }
  }

  Widget _buildStockPlan(Map<String, dynamic> section) {
    final rows = List<Map<String, dynamic>>.from(
      (section['rows'] as List).map((e) => Map<String, dynamic>.from(e)),
    ).where((r) => r['key'] != '(no label)' && r['key'] != '(no category)');
    final counts = <String, int>{};
    for (final r in rows) {
      counts[r['action']] = (counts[r['action']] ?? 0) + 1;
    }
    final filtered = actionFilter == 'ALL'
        ? rows.toList()
        : rows.where((r) => r['action'] == actionFilter).toList();

    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: _actionNames.entries.map((e) {
              final count = e.key == 'ALL' ? rows.length : (counts[e.key] ?? 0);
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text('${e.value} ($count)'),
                  selected: actionFilter == e.key,
                  onSelected: (_) => setState(() => actionFilter = e.key),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _emptyText()
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) =>
                      _stockPlanRow(filtered[index]),
                ),
        ),
      ],
    );
  }

  Widget _stockPlanRow(Map<String, dynamic> row) {
    final String action = row['action'];
    final color = _actionColor(action);
    final String? paceFlag = row['paceFlag'];
    String actionText;
    switch (action) {
      case 'STOCK_UP':
        actionText = '+${row['qty']}';
        break;
      case 'REDUCE':
      case 'DEAD':
        actionText = '−${row['qty']}';
        break;
      default:
        actionText = 'OK';
    }
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      child: ListTile(
        dense: true,
        title: Row(
          children: [
            Expanded(
              child: Text(
                row['key'].toString(),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (paceFlag != null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  paceFlag == 'RISING' ? '▲ rising' : '▼ falling',
                  style: TextStyle(
                    fontSize: 11,
                    color: paceFlag == 'RISING'
                        ? Colors.green[700]
                        : Colors.red[700],
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          'LY ${row['LY']} → Exp ${row['E']} − Sold ${row['S']} − Stock ${row['K']} = ${row['need']}',
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionText,
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
              Text(
                _actionNames[action] ?? action,
                style: TextStyle(color: color, fontSize: 10),
              ),
            ],
          ),
        ),
        onTap: () => _showDetails(row),
      ),
    );
  }

  void _showDetails(Map<String, dynamic> row) {
    final history = Map<String, dynamic>.from(row['history'] ?? {});
    final years = history.keys.toList()..sort((a, b) => b.compareTo(a));
    const growthBasisText = {
      'HISTORY': 'from past years',
      'DEFAULT': 'default (not enough history)',
      'USER': 'set by you',
    };
    showModalBottomSheet(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row['key'].toString(),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(row['reason'].toString()),
            const Divider(height: 24),
            _detailLine('Sold this period', '${row['S']} pairs (₹${row['revenue']})'),
            _detailLine('Last year same dates', '${row['LY']}'),
            _detailLine(
              'Growth used',
              '${row['g']}% ${growthBasisText[row['growthBasis']] ?? ''}',
            ),
            _detailLine('Expected', '${row['E']}'),
            _detailLine('In stock', '${row['K']}'),
            if (row['pace'] != null)
              _detailLine(
                'Pace vs last year to date',
                '×${row['pace']} (LY to date ${row['LY_toDate']})',
              ),
            if (years.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Same period in past years',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              ...years.map((y) => _detailLine(y, '${history[y]} pairs')),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: Colors.grey[700])),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _emptyText() {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: Text('No data for this period')),
    );
  }
}
