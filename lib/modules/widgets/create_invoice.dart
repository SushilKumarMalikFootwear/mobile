import 'package:flutter/material.dart';
import 'package:footwear/config/constants/app_constants.dart';
import 'package:footwear/modules/repository/invoice_repo.dart';
import 'package:footwear/utils/widgets/custom_checkbox.dart';
import 'package:footwear/utils/widgets/custom_dropdown.dart';
import 'package:footwear/utils/widgets/custom_text.dart';
import 'package:footwear/utils/widgets/date_picker.dart';
import 'package:footwear/utils/widgets/searchable_dropdown.dart';

import '../models/Invoice.dart';
import '../models/product.dart';

class CreateInvoice extends StatefulWidget {
  final Invoice invoice;
  final String todo;
  final Function refreshChild;
  final Function switchChild;
  const CreateInvoice({
    super.key,
    required this.invoice,
    required this.refreshChild,
    required this.switchChild,
    required this.todo,
  });

  @override
  State<CreateInvoice> createState() => _CreateInvoiceState();
}

class _CreateInvoiceState extends State<CreateInvoice> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late Invoice invoice;
  TextEditingController costPriceCtrl = TextEditingController();
  TextEditingController pendingPaymentCtrl = TextEditingController();
  TextEditingController sellingPriceCtrl = TextEditingController();
  TextEditingController profitCtrl = TextEditingController();
  TextEditingController descriptionCtrl = TextEditingController();
  TextEditingController articleCtrl = TextEditingController();
  TextEditingController mrpCtrl = TextEditingController();
  bool addInTotalCost = false;
  bool showProductError = false;
  bool showVendorError = false;
  bool showSizeError = false;
  Product? product;

  InvoiceRepository invoiceRepo = InvoiceRepository();

  List<String> availableSizes = [];

  /// Pairs in stock, optionally only at one location and/or one size.
  static int pairsOf(Product p, {String? at, String? size}) {
    var n = 0;
    for (final e in p.pairs_in_stock) {
      if (at != null && e['available_at'] != at) continue;
      if (size != null && e['size'].toString() != size) continue;
      final q = num.tryParse(e['quantity'].toString()) ?? 0;
      if (q > 0) n += q.toInt();
    }
    return n;
  }

  /// Every size of the product at any location, in the order they are listed.
  void _loadSizes() {
    availableSizes = [];
    if (product == null) {
      availableSizes = [...Constants.allSizeList];
      return;
    }
    for (final e in product!.pairs_in_stock) {
      final s = e['size'].toString();
      if (!availableSizes.contains(s)) availableSizes.add(s);
    }
    if (invoice.size.isNotEmpty && !availableSizes.contains(invoice.size)) {
      availableSizes.add(invoice.size);
    }
  }

  /// Warning when the chosen size has no stock where it is being sold.
  String? get stockWarning {
    if (product == null || invoice.size.isEmpty) return null;
    // When editing, this invoice's own pair was already taken out of stock.
    if (widget.todo != Constants.create) return null;
    final here = pairsOf(product!, at: invoice.soldAt, size: invoice.size);
    if (here > 0) return null;
    final otherPlace = invoice.soldAt == Constants.home ? Constants.shop : Constants.home;
    final there = pairsOf(product!, at: otherPlace, size: invoice.size);
    return 'Size ${invoice.size} is not in stock at ${invoice.soldAt}.'
        '${there > 0 ? ' $otherPlace has $there.' : ' Not in stock at $otherPlace either.'}';
  }

  @override
  void initState() {
    super.initState();
    if (widget.todo == Constants.create) {
      invoice = Invoice();
      invoice.invoiceDate = Constants.invoiceDate;
      invoice.invoiceStatus = Constants.completed;
      invoice.paymentMode = Constants.cash;
      invoice.paymentStatus = Constants.paid;
      invoice.soldAt = Constants.soldAt;
      pendingPaymentCtrl.text = '0.0';
    } else {
      invoice = widget.invoice;
      articleCtrl.text = "${invoice.article} :${invoice.color}";
      product = Constants.articleWithColorToProduct[articleCtrl.text];
      _loadSizes();
      mrpCtrl.text = invoice.mrp.toString();
      costPriceCtrl.text = invoice.costPrice.toString();
      sellingPriceCtrl.text = invoice.sellingPrice.toString();
      profitCtrl.text = invoice.profit.toString();
      descriptionCtrl.text = invoice.description;
      pendingPaymentCtrl.text = invoice.pendingAmount.toString();
    }
  }

  saveInvoice() async {
    invoice.costPrice = double.parse(costPriceCtrl.text);
    invoice.sellingPrice = double.parse(sellingPriceCtrl.text);
    invoice.pendingAmount = double.parse(pendingPaymentCtrl.text);
    invoice.profit = double.parse(profitCtrl.text);
    invoice.mrp = double.tryParse(mrpCtrl.text) ?? 0;
    invoice.description = descriptionCtrl.text;
    if (widget.todo == Constants.create) {
      await invoiceRepo.saveInvoice(invoice);
      widget.switchChild();
    } else {
      await invoiceRepo.updateInvoice(invoice);
      Navigator.pop(context);
      widget.refreshChild();
    }
  }

  calculateProfit(val) {
    double? sp = double.tryParse(sellingPriceCtrl.text);
    double? cp = double.tryParse(costPriceCtrl.text);
    if (sp != null && cp != null) {
      profitCtrl.text = (sp - cp).toString();
    }
  }

  Widget _warning(String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange[800]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: Colors.orange[900])),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(5.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 20),
                        child: Text(
                          invoice.invoiceDate.toString().split(' ')[0],
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                      IconButton(
                        padding: const EdgeInsets.only(right: 20),
                        onPressed: () async {
                          invoice.invoiceDate = await selectDate(
                            context,
                            invoice.invoiceDate,
                          );
                          setState(() {});
                        },
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          color: Colors.blue,
                          size: 30,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(5.0),
                  child: SearchableDropdown(
                    onSelect: (val) {
                      showProductError = false;
                      product = Constants.articleWithColorToProduct[val];
                      invoice.article = val.toString().split(" : ")[0];
                      invoice.color = val.toString().split(" : ")[1];
                      if (product != null) {
                        invoice.vendor = product!.vendor;
                        sellingPriceCtrl.text = product!.sellingPrice;
                        costPriceCtrl.text = product!.costPrice;
                        profitCtrl.text =
                            (double.parse(product!.sellingPrice) -
                                    double.parse(product!.costPrice))
                                .toString();
                        mrpCtrl.text = product!.mrp;
                        invoice.productId = product!.footwear_id;
                        _loadSizes();
                        if (!availableSizes.contains(invoice.size)) invoice.size = '';
                      }
                      setState(() {});
                    },
                    controller: articleCtrl,
                    onChange: (String val) async{
                      List<String> articleList = [];
                      for (
                        int i = 0;
                        i < Constants.articleWithColorList.length;
                        i++
                      ) {
                        if (Constants.articleWithColorList[i]
                            .toUpperCase()
                            .contains(val.toUpperCase())) {
                          articleList.add(Constants.articleWithColorList[i]);
                        }
                      }
                      // In-stock articles first, then the rest (both keep their order).
                      int inStock(String a) {
                        final p = Constants.articleWithColorToProduct[a];
                        return p != null && pairsOf(p) > 0 ? 0 : 1;
                      }
                      final order = {for (var i = 0; i < articleList.length; i++) articleList[i]: i};
                      articleList.sort((a, b) {
                        final s = inStock(a) - inStock(b);
                        return s != 0 ? s : order[a]! - order[b]!;
                      });
                      if (articleList.isEmpty) {
                        final parts = val.toString().split(" : ");
                        invoice.article = parts[0];
                        invoice.color = parts.length > 1 ? parts[1] : '';
                        // Typed article no longer matches the previously selected product
                        if (product != null) {
                          product = null;
                          invoice.productId = '';
                          invoice.vendor = '';
                          sellingPriceCtrl.clear();
                          costPriceCtrl.clear();
                          profitCtrl.clear();
                          mrpCtrl.clear();
                        }
                        availableSizes = [...Constants.allSizeList];
                        setState(() {});
                      }
                      return articleList;
                    },
                    hintText: 'Select Product',
                    subtitle: (a) {
                      final p = Constants.articleWithColorToProduct[a];
                      if (p == null) return null;
                      final home = pairsOf(p, at: Constants.home);
                      final shop = pairsOf(p, at: Constants.shop);
                      if (home + shop == 0) {
                        return Text('Out of stock', style: TextStyle(color: Colors.red[700]));
                      }
                      return Text(
                        'In stock: ${Constants.home} $home · ${Constants.shop} $shop',
                        style: TextStyle(color: Colors.green[800]),
                      );
                    },
                  ),
                ),
                if (showProductError)
                  const Row(
                    children: [
                      Text(
                        '     Please Select Product',
                        style: TextStyle(color: Colors.red),
                      ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: CustomDropDown(
                    value: invoice.vendor.isEmpty ? null : invoice.vendor,
                    hint: 'Select a Vendor',
                    onChange: (value) {
                      invoice.vendor = value;
                      showVendorError = false;
                      setState(() {});
                    },
                    items: Constants.vendorList,
                  ),
                ),
                if (showVendorError)
                  const Row(
                    children: [
                      Text(
                        '     Please Select Vendor',
                        style: TextStyle(color: Colors.red),
                      ),
                    ],
                  ),
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: CustomDropDown(
                    value: invoice.size.isEmpty ? null : invoice.size,
                    hint: 'Select Size',
                    onChange: (val) {
                      invoice.size = val;
                      showSizeError = false;
                      setState(() {});
                    },
                    items: availableSizes,
                  ),
                ),
                if (showSizeError)
                  const Row(
                    children: [
                      Text(
                        '     Please Select Size',
                        style: TextStyle(color: Colors.red),
                      ),
                    ],
                  ),
                if (stockWarning != null) _warning(stockWarning!),
                const SizedBox(height: 5),
                CustomText(label: 'MRP', tc: mrpCtrl),
                const SizedBox(height: 5),
                CustomText(
                  label: 'Selling Price',
                  onChange: calculateProfit,
                  tc: sellingPriceCtrl,
                  required: true,
                ),
                const SizedBox(height: 5),
                CustomText(
                  label: 'Cost Price',
                  onChange: calculateProfit,
                  tc: costPriceCtrl,
                  required: true,
                ),
                const SizedBox(height: 5),
                CustomText(label: 'Profit', tc: profitCtrl, required: true),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: CustomDropDown(
                    value: invoice.soldAt,
                    hint: 'Sold At',
                    onChange: (val) {
                      invoice.soldAt = val;
                      setState(() {});
                    },
                    items: [Constants.shop, Constants.home],
                  ),
                ),
                if (stockWarning != null) _warning(stockWarning!),
                CustomText(
                  label: 'Description',
                  tc: descriptionCtrl,
                  isMultiLine: true,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: CustomDropDown(
                    value: invoice.paymentMode,
                    hint: 'Payment Mode',
                    onChange: (val) {
                      invoice.paymentMode = val;
                    },
                    items: [Constants.cash, Constants.upi],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: CustomDropDown(
                    value: invoice.paymentStatus,
                    hint: 'Payment Status',
                    onChange: (val) {
                      invoice.paymentStatus = val;
                      if (invoice.paymentStatus == 'PENDING') {
                        pendingPaymentCtrl.text = sellingPriceCtrl.text;
                      } else if (invoice.paymentStatus == 'PAID') {
                        pendingPaymentCtrl.text = '0';
                      }
                      setState(() {});
                    },
                    items: [Constants.paid, Constants.pending],
                  ),
                ),
                const SizedBox(height: 5),
                if (invoice.paymentStatus == 'PENDING')
                  CustomText(
                    label: 'Pending Payment Amount',
                    tc: pendingPaymentCtrl,
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: CustomDropDown(
                    value: invoice.invoiceStatus,
                    hint: 'Invoice Status',
                    onChange: (val) {
                      invoice.invoiceStatus = val;
                    },
                    items: [Constants.completed, Constants.returned],
                  ),
                ),
                CustomCheckBox(
                  isSelected: invoice.addInTotalCost,
                  onClicked: (val) {
                    invoice.addInTotalCost = val;
                  },
                  label: 'Add in Total Cost',
                ),
                ElevatedButton(
                  onPressed: () {
                    if (articleCtrl.text.isEmpty) {
                      showProductError = true;
                      setState(() {});
                      return;
                    }
                    if (invoice.vendor.isEmpty) {
                      showVendorError = true;
                      setState(() {});
                      return;
                    }
                    if (invoice.size.isEmpty) {
                      showSizeError = true;
                      setState(() {});
                      return;
                    }
                    if (_form.currentState!.validate()) {
                      if (widget.todo == Constants.create) {
                        Constants.soldAt = invoice.soldAt;
                        DateTime invoiceDate = DateTime(
                          invoice.invoiceDate.year,
                          invoice.invoiceDate.month,
                          invoice.invoiceDate.day,
                          DateTime.now().hour,
                          DateTime.now().minute,
                          DateTime.now().second,
                        );

                        Constants.invoiceDate = invoiceDate;
                      }
                      saveInvoice();
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
