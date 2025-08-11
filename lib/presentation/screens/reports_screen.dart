import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
// Note: fl_chart package needs to be added to pubspec.yaml for charts to work
// import 'package:fl_chart/fl_chart.dart';

import '../../core/mocks/demo_data.dart';
import '../widgets/common/loading_overlay.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with TickerProviderStateMixin {
  late final TabController _tabController;
  
  ReportsData? _reportsData;
  bool _isLoading = false;
  DateTimeRange _dateRange = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 30)),
    end: DateTime.now(),
  );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    try {
      // Simulate loading delay
      await Future.delayed(const Duration(milliseconds: 800));
      
      setState(() {
        _reportsData = DemoData.reportsData;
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

  Future<void> _selectDateRange() async {
    final dateRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _dateRange,
    );
    
    if (dateRange != null) {
      setState(() {
        _dateRange = dateRange;
      });
      _loadData(); // Reload with new date range
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Reports'),
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: const [
              Tab(text: 'Overview', icon: Icon(Icons.dashboard)),
              Tab(text: 'Sales', icon: Icon(Icons.trending_up)),
              Tab(text: 'Inventory', icon: Icon(Icons.inventory)),
              Tab(text: 'Products', icon: Icon(Icons.category)),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.date_range),
              onPressed: _selectDateRange,
              tooltip: 'Date Range',
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadData,
              tooltip: 'Refresh',
            ),
          ],
        ),
        body: _reportsData == null
            ? const Center(child: Text('No data available'))
            : Column(
                children: [
                  // Date range indicator
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: theme.colorScheme.onSurface.withOpacity(0.6),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Period: ${_dateRange.start.day}/${_dateRange.start.month}/${_dateRange.start.year} - ${_dateRange.end.day}/${_dateRange.end.month}/${_dateRange.end.year}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Updated: ${_reportsData!.lastUpdated.hour}:${_reportsData!.lastUpdated.minute.toString().padLeft(2, '0')}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn().slideY(begin: -0.1),
                  
                  // Tab content
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildOverviewTab(),
                        _buildSalesTab(),
                        _buildInventoryTab(),
                        _buildProductsTab(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    if (_reportsData == null) return const SizedBox.shrink();
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Key metrics cards
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  title: 'Today\'s Sales',
                  value: '\$${_reportsData!.todaySales.toStringAsFixed(2)}',
                  icon: Icons.today,
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MetricCard(
                  title: 'Weekly Sales',
                  value: '\$${_reportsData!.weeklySales.toStringAsFixed(2)}',
                  icon: Icons.calendar_view_week,
                  color: Colors.blue,
                ),
              ),
            ],
          ).animate().fadeIn().slideY(begin: 0.1),
          
          const SizedBox(height: 16),
          
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  title: 'Monthly Sales',
                  value: '\$${_reportsData!.monthlySales.toStringAsFixed(2)}',
                  icon: Icons.calendar_view_month,
                  color: Colors.purple,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MetricCard(
                  title: 'Stock Value',
                  value: '\$${_reportsData!.totalStockValue.toStringAsFixed(2)}',
                  icon: Icons.inventory,
                  color: Colors.orange,
                ),
              ),
            ],
          ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1),
          
          const SizedBox(height: 16),
          
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  title: 'Total Products',
                  value: '${_reportsData!.totalProducts}',
                  icon: Icons.category,
                  color: Colors.teal,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MetricCard(
                  title: 'Low Stock Items',
                  value: '${_reportsData!.lowStockItems}',
                  icon: Icons.warning,
                  color: _reportsData!.lowStockItems > 0 ? Colors.red : Colors.grey,
                ),
              ),
            ],
          ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
          
          const SizedBox(height: 24),
          
          // Sales by category pie chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sales by Category',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 200,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Text(
                          'Chart placeholder\n(fl_chart package needed)',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Legend
                  Wrap(
                    children: _reportsData!.salesByCategory.entries.map((entry) {
                      final color = _getCategoryColor(entry.key);
                      return Padding(
                        padding: const EdgeInsets.only(right: 16, bottom: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              entry.key,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ).animate().fadeIn(delay: 300.ms).scale(begin: const Offset(0.9, 0.9)),
        ],
      ),
    );
  }

  Widget _buildSalesTab() {
    if (_reportsData == null) return const SizedBox.shrink();
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Sales chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sales Trend',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 200,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Text(
                          'Sales Trend Chart\n(fl_chart package needed)',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ).animate().fadeIn().slideY(begin: 0.1),
          
          const SizedBox(height: 16),
          
          // Top selling products
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Top Selling Products',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ..._reportsData!.topSellingProducts.asMap().entries.map((entry) {
                    final index = entry.key;
                    final product = entry.value;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _getTopProductColor(index),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(product.name),
                      subtitle: Text('${product.quantitySold} units sold'),
                      trailing: Text(
                        '\$${product.totalRevenue.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ).animate().fadeIn(delay: Duration(milliseconds: index * 100)).slideX(begin: 0.1);
                  }),
                ],
              ),
            ),
          ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
        ],
      ),
    );
  }

  Widget _buildInventoryTab() {
    if (_reportsData == null) return const SizedBox.shrink();
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Inventory summary cards
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  title: 'Total Products',
                  value: '${_reportsData!.totalProducts}',
                  icon: Icons.inventory_2,
                  color: Colors.blue,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MetricCard(
                  title: 'Total Stock Value',
                  value: '\$${_reportsData!.totalStockValue.toStringAsFixed(2)}',
                  icon: Icons.attach_money,
                  color: Colors.green,
                ),
              ),
            ],
          ).animate().fadeIn().slideY(begin: 0.1),
          
          const SizedBox(height: 16),
          
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  title: 'Low Stock Items',
                  value: '${_reportsData!.lowStockItems}',
                  icon: Icons.warning,
                  color: _reportsData!.lowStockItems > 0 ? Colors.orange : Colors.grey,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MetricCard(
                  title: 'Out of Stock',
                  value: '${_reportsData!.outOfStockItems}',
                  icon: Icons.error,
                  color: _reportsData!.outOfStockItems > 0 ? Colors.red : Colors.grey,
                ),
              ),
            ],
          ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1),
          
          const SizedBox(height: 24),
          
          // Stock by category
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Stock Value by Category',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ..._reportsData!.salesByCategory.entries.map((entry) {
                    // Mock stock value calculation
                    final stockValue = entry.value * 0.6; // Assuming 60% of sales value in stock
                    return _StockCategoryItem(
                      category: entry.key,
                      value: stockValue,
                      color: _getCategoryColor(entry.key),
                    );
                  }),
                ],
              ),
            ),
          ).animate().fadeIn(delay: 200.ms).scale(begin: const Offset(0.9, 0.9)),
        ],
      ),
    );
  }

  Widget _buildProductsTab() {
    if (_reportsData == null) return const SizedBox.shrink();
    
    // Mock product performance data
    final productPerformance = [
      {'name': 'Coca Cola 330ml', 'sales': 450, 'stock': 147, 'status': 'Good'},
      {'name': 'Milk - Whole 1L', 'sales': 230, 'stock': 80, 'status': 'Good'},
      {'name': 'Bread - White Sliced', 'sales': 180, 'stock': 45, 'status': 'Good'},
      {'name': 'Banana - Organic', 'sales': 120, 'stock': 120, 'status': 'Good'},
      {'name': 'Coffee Beans - Arabica', 'sales': 85, 'stock': 35, 'status': 'Low Stock'},
      {'name': 'Smartphone Case - Clear', 'sales': 25, 'stock': 25, 'status': 'Low Stock'},
    ];
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Product performance table
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Product Performance',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Table(
                    columnWidths: const {
                      0: FlexColumnWidth(3),
                      1: FlexColumnWidth(1),
                      2: FlexColumnWidth(1),
                      3: FlexColumnWidth(1.5),
                    },
                    children: [
                      // Header
                      TableRow(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        ),
                        children: [
                          _TableCell('Product', isHeader: true),
                          _TableCell('Sales', isHeader: true),
                          _TableCell('Stock', isHeader: true),
                          _TableCell('Status', isHeader: true),
                        ],
                      ),
                      // Data rows
                      ...productPerformance.asMap().entries.map((entry) {
                        final index = entry.key;
                        final product = entry.value;
                        return TableRow(
                          children: [
                            _TableCell(product['name']! as String),
                            _TableCell('${product['sales']}'),
                            _TableCell('${product['stock']}'),
                            _TableCell(
                              product['status']! as String,
                              color: product['status'] == 'Low Stock' ? Colors.orange : Colors.green,
                            ),
                          ],
                        );
                      }).toList(),
                    ],
                  ),
                ],
              ),
            ),
          ).animate().fadeIn().slideY(begin: 0.1),
        ],
      ),
    );
  }

  Color _getCategoryColor(String category) {
    final colors = [
      Colors.blue, Colors.green, Colors.orange, Colors.purple,
      Colors.teal, Colors.red, Colors.indigo, Colors.pink,
    ];
    return colors[category.hashCode % colors.length];
  }

  Color _getTopProductColor(int index) {
    const colors = [Colors.gold, Colors.grey, Colors.orange];
    if (index < colors.length) return colors[index];
    return Colors.blue;
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 16),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockCategoryItem extends StatelessWidget {
  final String category;
  final double value;
  final Color color;

  const _StockCategoryItem({
    required this.category,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(category),
          ),
          Text(
            '\$${value.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _TableCell extends StatelessWidget {
  final String text;
  final bool isHeader;
  final Color? color;

  const _TableCell(this.text, {this.isHeader = false, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
          color: color,
        ),
      ),
    );
  }
}

// Add this to pubspec.yaml dependencies:
// fl_chart: ^0.65.0