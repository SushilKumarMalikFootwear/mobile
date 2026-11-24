import 'package:flutter/material.dart';
import 'package:footwear/modules/repository/trader_finances_logs.dart';
import '../../config/constants/app_constants.dart';
import '../../utils/widgets/custom_checkbox.dart';

/// Add a trader finance log, or edit/delete one when [log] is given.
/// Balances, pending bills and total cost are worked out on the server.
class AddTraderFinancesLogs extends StatefulWidget {
  final Function? switchChild;
  final Map<String, dynamic>? log;
  final Function? onSaved;
  const AddTraderFinancesLogs(
      {super.key, this.switchChild, this.log, this.onSaved});

  @override
  State<AddTraderFinancesLogs> createState() => _AddTraderFinancesLogsState();
}

class _AddTraderFinancesLogsState extends State<AddTraderFinancesLogs> {
  final _formKey = GlobalKey<FormState>();
  TraderFinancesLogs traderFinancesLogs = TraderFinancesLogs();
  Map<String, int> traderWisePending = {};

  DateTime _selectedDate = DateTime.now();
  String _selectedPaymentMode = 'UPI';
  String? _selectedTrader;
  String _selectedType = 'PURCHASE';
  bool markAsPaid = false;
  bool saving = false;

  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  final List<String> _types = ['PURCHASE', 'PAYMENT', 'CLAIM'];

  bool get isEdit => widget.log != null;
  bool get isLocked => widget.log?['locked'] == true;

  List<String> get _traders => [
        ...Constants.vendorList,
        if (_selectedTrader != null &&
            !Constants.vendorList.contains(_selectedTrader))
          _selectedTrader!,
      ];

  @override
  void initState() {
    super.initState();
    final log = widget.log;
    if (log != null) {
      // Stored dates are wall-clock time; keep the same fields locally
      final d = DateTime.parse(log['date'].toString());
      _selectedDate = DateTime(
          d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond);
      _selectedTrader = log['trader_name'];
      _selectedType = log['type'];
      _selectedPaymentMode = log['payment_mode'] ?? 'UPI';
      _amountController.text = (log['amount'] as num).toString();
      _descriptionController.text = log['description'] ?? '';
    }
    traderFinancesLogs.getTraderWisePendingPayments().then((value) {
      if (mounted) setState(() => traderWisePending = value);
    });
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    final Map<String, dynamic> log = {
      "date": _selectedDate.toIso8601String(),
      "trader_name": _selectedTrader,
      "type": _selectedType,
      "amount": double.parse(_amountController.text),
      "description": _descriptionController.text.trim(),
      if (_selectedType == 'PAYMENT' || markAsPaid)
        "payment_mode": _selectedPaymentMode,
      if (_selectedType == 'PURCHASE' && markAsPaid) "mark_as_paid": true,
    };
    setState(() => saving = true);
    String? error;
    if (isEdit) {
      log['_id'] = widget.log!['_id'];
      error = await traderFinancesLogs.updateLog(log);
    } else {
      Constants.invoiceDate = _selectedDate;
      error = await traderFinancesLogs.createLog(log);
    }
    if (!mounted) return;
    setState(() => saving = false);
    if (error != null) {
      showMessage(error);
      return;
    }
    showMessage(isEdit ? 'Log updated' : 'Log saved successfully');
    if (isEdit) {
      widget.onSaved?.call();
      return;
    }
    Constants.invoiceDate =
        Constants.invoiceDate.add(const Duration(seconds: 1));
    _formKey.currentState!.reset();
    setState(() {
      _selectedTrader = null;
      _selectedType = 'PURCHASE';
      _selectedDate = DateTime.now();
      markAsPaid = false;
      _amountController.clear();
      _descriptionController.clear();
    });
    widget.switchChild?.call();
  }

  void handleDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete entry?'),
        content: Text(
            '${widget.log!['type']} of ₹${widget.log!['amount']} for ${widget.log!['trader_name']} will be deleted and balances recalculated.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => saving = true);
    final error = await traderFinancesLogs.deleteLog(widget.log!['_id']);
    if (!mounted) return;
    setState(() => saving = false);
    if (error != null) {
      showMessage(error);
      return;
    }
    showMessage('Log deleted');
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final bool editable = !isLocked;
    final int? pending =
        _selectedTrader == null ? null : traderWisePending[_selectedTrader] ?? 0;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(15.0, 15, 15, 15),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isLocked)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lock_outline, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                        child: Text(
                            'Old entry: only the description can be changed')),
                  ],
                ),
              ),
            Text('Date', style: Theme.of(context).textTheme.labelLarge),
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: editable,
              title: Text(
                _selectedDate.toString().split(' ')[0],
                style: const TextStyle(fontSize: 16),
              ),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime(2023),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  setState(() {
                    _selectedDate = picked;
                  });
                }
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: 'Trader Name',
                border: OutlineInputBorder(),
              ),
              value: _selectedTrader,
              items: _traders
                  .map((trader) => DropdownMenuItem(
                        value: trader,
                        child: Text(trader),
                      ))
                  .toList(),
              onChanged: editable
                  ? (value) => setState(() => _selectedTrader = value)
                  : null,
              validator: (value) =>
                  value == null ? 'Please select a trader' : null,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: 'Type',
                border: OutlineInputBorder(),
              ),
              value: _selectedType,
              items: _types
                  .map((type) => DropdownMenuItem(
                        value: type,
                        child: Text(type),
                      ))
                  .toList(),
              onChanged: editable
                  ? (value) => setState(() {
                        _selectedType = value!;
                        if (_selectedType != 'PURCHASE') markAsPaid = false;
                      })
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _amountController,
              enabled: editable,
              decoration: const InputDecoration(
                labelText: 'Amount',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.isEmpty) return 'Enter amount';
                final amount = double.tryParse(value);
                if (amount == null) return 'Enter valid number';
                if (amount <= 0) return 'Amount must be more than 0';
                return null;
              },
            ),
            if (_selectedType == 'PAYMENT' && pending != null && editable)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Pays oldest pending bills first. Pending for $_selectedTrader: ₹$pending',
                  style: TextStyle(color: Colors.grey[700], fontSize: 13),
                ),
              ),
            const SizedBox(height: 10),
            if (_selectedType == 'PURCHASE' && !isEdit)
              CustomCheckBox(
                  isSelected: markAsPaid,
                  label: 'Mark as Paid',
                  onClicked: (val) => setState(() => markAsPaid = val)),
            if (_selectedType == 'PAYMENT' || markAsPaid) ...[
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(
                  labelText: 'Payment Mode',
                  border: OutlineInputBorder(),
                ),
                value: _selectedPaymentMode,
                items: const [
                  DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                  DropdownMenuItem(value: 'CASH', child: Text('CASH'))
                ],
                onChanged: editable
                    ? (value) => setState(() => _selectedPaymentMode = value!)
                    : null,
              ),
              const SizedBox(height: 10),
            ],
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: saving ? null : handleSubmit,
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check),
              label: Text(isEdit ? 'Save Changes' : 'Submit'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: const TextStyle(fontSize: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            if (isEdit && !isLocked) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: saving ? null : handleDelete,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('Delete',
                    style: TextStyle(color: Colors.red, fontSize: 16)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
