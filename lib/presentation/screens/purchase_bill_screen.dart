import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/mocks/demo_data.dart';
import '../widgets/common/loading_overlay.dart';

class PurchaseBillScreen extends StatefulWidget {
  const PurchaseBillScreen({super.key});

  @override
  State<PurchaseBillScreen> createState() => _PurchaseBillScreenState();
}

class _PurchaseBillScreenState extends State<PurchaseBillScreen> with TickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  
  List<PurchaseBill> _purchaseBills = [];
  bool _isLoading = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    try {
      // Simulate loading delay
      await Future.delayed(const Duration(milliseconds: 600));
      
      setState(() {
        _purchaseBills = DemoData.purchaseBills;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
      }
    }
  }

  void _showCreateBillDialog() {
    showDialog(
      context: context,
      builder: (context) => const _CreateBillDialog(),
    ).then((result) {
      if (result == true) {
        _loadData(); // Refresh data
      }
    });
  }

  void _showBillDetails(PurchaseBill bill) {
    showDialog(
      context: context,
      builder: (context) => _BillDetailsDialog(bill: bill),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Purchase Bills'),
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'All', icon: Icon(Icons.list)),
              Tab(text: 'Pending', icon: Icon(Icons.pending)),
              Tab(text: 'Received', icon: Icon(Icons.check_circle)),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadData,
              tooltip: 'Refresh',
            ),
          ],
        ),
        body: Column(
          children: [
            // Search bar
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  labelText: 'Search bills...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.toLowerCase();
                  });
                },
              ),
            ).animate().fadeIn().slideY(begin: -0.1),
            
            // Tab content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildBillsList(_purchaseBills),
                  _buildBillsList(_purchaseBills.where((b) => b.status == BillStatus.pending).toList()),
                  _buildBillsList(_purchaseBills.where((b) => b.status == BillStatus.received).toList()),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showCreateBillDialog,
          icon: const Icon(Icons.add),
          label: const Text('New Bill'),
        ),
      ),
    );
  }

  Widget _buildBillsList(List<PurchaseBill> bills) {
    final filteredBills = bills.where((bill) {
      if (_searchQuery.isEmpty) return true;
      return bill.billNumber.toLowerCase().contains(_searchQuery) ||
             bill.supplierName.toLowerCase().contains(_searchQuery);
    }).toList();

    if (filteredBills.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No bills found'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filteredBills.length,
      itemBuilder: (context, index) {
        final bill = filteredBills[index];
        return _BillCard(
          bill: bill,
          onTap: () => _showBillDetails(bill),
        ).animate(delay: Duration(milliseconds: index * 50))
         .fadeIn()
         .slideY(begin: 0.1);
      },
    );
  }
}

class _BillCard extends StatelessWidget {
  final PurchaseBill bill;
  final VoidCallback onTap;

  const _BillCard({
    required this.bill,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    Color statusColor;
    IconData statusIcon;
    
    switch (bill.status) {
      case BillStatus.draft:
        statusColor = Colors.grey;
        statusIcon = Icons.draft;
        break;
      case BillStatus.pending:
        statusColor = Colors.orange;
        statusIcon = Icons.pending;
        break;
      case BillStatus.received:
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case BillStatus.paid:
        statusColor = Colors.blue;
        statusIcon = Icons.payment;
        break;
      case BillStatus.cancelled:
        statusColor = Colors.red;
        statusIcon = Icons.cancel;
        break;
    }

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    bill.billNumber,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      bill.status.name.toUpperCase(),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                bill.supplierName,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: 16,
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${bill.billDate.day}/${bill.billDate.month}/${bill.billDate.year}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '\$${bill.netAmount.toStringAsFixed(2)}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${bill.items.length} items',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  if (bill.status == BillStatus.pending)
                    Text(
                      'Due: ${bill.dueDate.day}/${bill.dueDate.month}/${bill.dueDate.year}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.orange,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateBillDialog extends StatefulWidget {
  const _CreateBillDialog();

  @override
  State<_CreateBillDialog> createState() => _CreateBillDialogState();
}

class _CreateBillDialogState extends State<_CreateBillDialog> {
  final _supplierController = TextEditingController();
  final _amountController = TextEditingController();
  DateTime _billDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));

  @override
  void dispose() {
    _supplierController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _createBill() {
    if (_supplierController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter supplier name')),
      );
      return;
    }

    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    // In a real app, this would save to database
    Navigator.of(context).pop(true);
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Purchase bill created successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create Purchase Bill'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _supplierController,
              decoration: const InputDecoration(
                labelText: 'Supplier Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total Amount',
                border: OutlineInputBorder(),
                prefixText: '\$ ',
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _billDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (date != null) {
                        setState(() => _billDate = date);
                      }
                    },
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      'Bill Date\n${_billDate.day}/${_billDate.month}/${_billDate.year}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _dueDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime(2030),
                      );
                      if (date != null) {
                        setState(() => _dueDate = date);
                      }
                    },
                    icon: const Icon(Icons.schedule),
                    label: Text(
                      'Due Date\n${_dueDate.day}/${_dueDate.month}/${_dueDate.year}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _createBill,
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _BillDetailsDialog extends StatelessWidget {
  final PurchaseBill bill;

  const _BillDetailsDialog({required this.bill});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(bill.billNumber),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InfoRow('Supplier', bill.supplierName),
            _InfoRow('Status', bill.status.name.toUpperCase()),
            _InfoRow('Bill Date', '${bill.billDate.day}/${bill.billDate.month}/${bill.billDate.year}'),
            _InfoRow('Due Date', '${bill.dueDate.day}/${bill.dueDate.month}/${bill.dueDate.year}'),
            _InfoRow('Total Amount', '\$${bill.totalAmount.toStringAsFixed(2)}'),
            _InfoRow('Tax Amount', '\$${bill.taxAmount.toStringAsFixed(2)}'),
            _InfoRow('Discount', '\$${bill.discountAmount.toStringAsFixed(2)}'),
            _InfoRow('Net Amount', '\$${bill.netAmount.toStringAsFixed(2)}', isHighlight: true),
            const SizedBox(height: 16),
            Text(
              'Items (${bill.items.length})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...bill.items.map((item) => Card(
              child: ListTile(
                title: Text(item.productName),
                subtitle: Text('Qty: ${item.quantity} × \$${item.unitCost.toStringAsFixed(2)}'),
                trailing: Text(
                  '\$${item.totalCost.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            )),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isHighlight;

  const _InfoRow(this.label, this.value, {this.isHighlight = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: isHighlight ? FontWeight.bold : null,
                color: isHighlight ? theme.colorScheme.primary : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}