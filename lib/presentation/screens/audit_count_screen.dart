import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/mocks/demo_data.dart';
import '../widgets/common/loading_overlay.dart';

class AuditCountScreen extends StatefulWidget {
  const AuditCountScreen({super.key});

  @override
  State<AuditCountScreen> createState() => _AuditCountScreenState();
}

class _AuditCountScreenState extends State<AuditCountScreen> with TickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _countController = TextEditingController();
  
  List<InventoryCount> _inventoryCounts = [];
  List<Product> _products = [];
  Product? _selectedProduct;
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
    _countController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    try {
      // Simulate loading delay
      await Future.delayed(const Duration(milliseconds: 800));
      
      setState(() {
        _inventoryCounts = DemoData.inventoryCounts;
        _products = DemoData.products;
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

  Future<void> _scanBarcode() async {
    // Simulate barcode scanning
    final mockBarcodes = DemoData.products.map((p) => p.barcode).toList();
    final randomBarcode = mockBarcodes[DateTime.now().millisecond % mockBarcodes.length];
    
    final product = DemoData.getProductByBarcode(randomBarcode);
    if (product != null) {
      setState(() {
        _selectedProduct = product;
      });
      _showCountDialog(product);
    }
  }

  void _showCountDialog(Product product) {
    _countController.clear();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Count: ${product.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Barcode: ${product.barcode}'),
            Text('System Count: ${product.stockQuantity}'),
            const SizedBox(height: 16),
            TextField(
              controller: _countController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Actual Count',
                border: OutlineInputBorder(),
              ),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
              ],
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => _saveCount(product),
            child: const Text('Save Count'),
          ),
        ],
      ),
    );
  }

  void _saveCount(Product product) {
    final actualCount = int.tryParse(_countController.text);
    if (actualCount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid count')),
      );
      return;
    }

    // Create new count entry
    final newCount = InventoryCount(
      id: 'COUNT_${DateTime.now().millisecondsSinceEpoch}',
      productId: product.id,
      productName: product.name,
      systemCount: product.stockQuantity,
      actualCount: actualCount,
      variance: actualCount - product.stockQuantity,
      countedBy: 'demo_user',
      countedDate: DateTime.now(),
      notes: actualCount != product.stockQuantity ? 'Variance detected' : 'Count matches system',
      status: CountStatus.completed,
    );

    setState(() {
      _inventoryCounts.add(newCount);
    });

    Navigator.of(context).pop();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Count saved for ${product.name}'),
        backgroundColor: newCount.variance == 0 ? Colors.green : Colors.orange,
      ),
    );
    
    HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Audit Count'),
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Pending', icon: Icon(Icons.pending_actions)),
              Tab(text: 'Completed', icon: Icon(Icons.check_circle)),
              Tab(text: 'Products', icon: Icon(Icons.inventory)),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _scanBarcode,
              tooltip: 'Scan Barcode',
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
                  labelText: 'Search products...',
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
                  _buildPendingTab(),
                  _buildCompletedTab(),
                  _buildProductsTab(),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _scanBarcode,
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Scan'),
        ),
      ),
    );
  }

  Widget _buildPendingTab() {
    final pendingCounts = _inventoryCounts
        .where((c) => c.status == CountStatus.pending)
        .toList();

    if (pendingCounts.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 64, color: Colors.green),
            SizedBox(height: 16),
            Text('All items have been counted!'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: pendingCounts.length,
      itemBuilder: (context, index) {
        final count = pendingCounts[index];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: const Icon(Icons.pending, color: Colors.white),
            ),
            title: Text(count.productName),
            subtitle: Text('System Count: ${count.systemCount}'),
            trailing: IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                final product = DemoData.getProductById(count.productId);
                if (product != null) {
                  _showCountDialog(product);
                }
              },
            ),
          ),
        ).animate(delay: Duration(milliseconds: index * 50))
         .fadeIn()
         .slideX(begin: -0.1);
      },
    );
  }

  Widget _buildCompletedTab() {
    final completedCounts = _inventoryCounts
        .where((c) => c.status == CountStatus.completed)
        .toList();

    if (completedCounts.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No completed counts yet'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: completedCounts.length,
      itemBuilder: (context, index) {
        final count = completedCounts[index];
        final hasVariance = (count.variance ?? 0) != 0;
        
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: hasVariance ? Colors.orange : Colors.green,
              child: Icon(
                hasVariance ? Icons.warning : Icons.check,
                color: Colors.white,
              ),
            ),
            title: Text(count.productName),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('System: ${count.systemCount} | Actual: ${count.actualCount}'),
                if (hasVariance)
                  Text(
                    'Variance: ${count.variance! > 0 ? '+' : ''}${count.variance}',
                    style: const TextStyle(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                if (count.countedDate != null)
                  Text(
                    'Counted: ${count.countedDate!.day}/${count.countedDate!.month}/${count.countedDate!.year}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
              ],
            ),
            isThreeLine: true,
          ),
        ).animate(delay: Duration(milliseconds: index * 50))
         .fadeIn()
         .slideX(begin: 0.1);
      },
    );
  }

  Widget _buildProductsTab() {
    final filteredProducts = _products.where((product) {
      if (_searchQuery.isEmpty) return true;
      return product.name.toLowerCase().contains(_searchQuery) ||
             product.barcode.contains(_searchQuery) ||
             product.category.toLowerCase().contains(_searchQuery);
    }).toList();

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filteredProducts.length,
      itemBuilder: (context, index) {
        final product = filteredProducts[index];
        final isCounted = _inventoryCounts.any(
          (c) => c.productId == product.id && c.status == CountStatus.completed,
        );
        
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isCounted ? Colors.green : Colors.grey,
              child: Icon(
                isCounted ? Icons.check : Icons.inventory_2,
                color: Colors.white,
              ),
            ),
            title: Text(product.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${product.category} • ${product.brand}'),
                Text('Stock: ${product.stockQuantity} ${product.unit}'),
                Text('Barcode: ${product.barcode}'),
              ],
            ),
            trailing: IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _showCountDialog(product),
            ),
            isThreeLine: true,
          ),
        ).animate(delay: Duration(milliseconds: index * 30))
         .fadeIn()
         .slideY(begin: 0.05);
      },
    );
  }
}