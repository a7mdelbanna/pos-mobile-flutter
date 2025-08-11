import '../../data/models/user.dart';
import '../../data/models/device_license.dart';
import '../../data/models/auth_session.dart';

/// Demo data for the POS mobile app
class DemoData {
  // Sample users
  static final List<User> users = [
    User(
      userId: 'demo_admin',
      username: 'admin',
      fullName: 'System Administrator',
      email: 'admin@posstore.com',
      role: UserRole.admin,
      isActive: true,
      createdDate: DateTime(2024, 1, 1),
      lastLoginDate: DateTime.now(),
    ),
    User(
      userId: 'demo_manager',
      username: 'manager',
      fullName: 'Store Manager',
      email: 'manager@posstore.com',
      role: UserRole.manager,
      isActive: true,
      createdDate: DateTime(2024, 1, 15),
      lastLoginDate: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    User(
      userId: 'demo_cashier',
      username: 'cashier',
      fullName: 'John Smith',
      email: 'cashier@posstore.com',
      role: UserRole.cashier,
      isActive: true,
      createdDate: DateTime(2024, 2, 1),
      lastLoginDate: DateTime.now().subtract(const Duration(minutes: 30)),
    ),
    User(
      userId: 'demo_viewer',
      username: 'auditor',
      fullName: 'Jane Doe',
      email: 'auditor@posstore.com',
      role: UserRole.viewer,
      isActive: true,
      createdDate: DateTime(2024, 3, 1),
      lastLoginDate: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  // Sample device license
  static final DeviceLicense deviceLicense = DeviceLicense(
    licenseId: 'DEMO-LICENSE-001',
    deviceId: 'DEMO-DEVICE-001',
    licenseName: 'POS Demo License',
    companyName: 'Demo Store Inc.',
    maxUsers: 10,
    isActive: true,
    issuedDate: DateTime(2024, 1, 1),
    expiryDate: DateTime(2025, 12, 31),
    features: [
      LicenseFeature.pos,
      LicenseFeature.inventory,
      LicenseFeature.reports,
      LicenseFeature.auditCount,
      LicenseFeature.multiUser,
    ],
    lastValidationDate: DateTime.now(),
    validationCount: 156,
    metadata: {
      'store_name': 'Demo Store',
      'store_address': '123 Main St, Demo City',
      'registration_number': 'REG-123456789',
    },
  );

  // Sample products
  static final List<Product> products = [
    Product(
      id: 'PROD_001',
      name: 'Coca Cola 330ml',
      barcode: '7622210992474',
      category: 'Beverages',
      brand: 'Coca Cola',
      unitPrice: 1.50,
      costPrice: 0.80,
      stockQuantity: 150,
      minStockLevel: 20,
      maxStockLevel: 200,
      unit: 'Bottle',
      taxRate: 0.05,
      isActive: true,
      description: 'Classic Coca Cola 330ml bottle',
      createdDate: DateTime(2024, 1, 1),
      lastUpdated: DateTime.now(),
    ),
    Product(
      id: 'PROD_002',
      name: 'Bread - White Sliced',
      barcode: '1234567890123',
      category: 'Bakery',
      brand: 'Local Bakery',
      unitPrice: 2.99,
      costPrice: 1.50,
      stockQuantity: 45,
      minStockLevel: 10,
      maxStockLevel: 100,
      unit: 'Loaf',
      taxRate: 0.00,
      isActive: true,
      description: 'Fresh white sliced bread',
      createdDate: DateTime(2024, 1, 5),
      lastUpdated: DateTime.now(),
    ),
    Product(
      id: 'PROD_003',
      name: 'Milk - Whole 1L',
      barcode: '2345678901234',
      category: 'Dairy',
      brand: 'Fresh Farm',
      unitPrice: 3.49,
      costPrice: 2.10,
      stockQuantity: 78,
      minStockLevel: 15,
      maxStockLevel: 120,
      unit: 'Carton',
      taxRate: 0.00,
      isActive: true,
      description: 'Fresh whole milk 1 liter',
      createdDate: DateTime(2024, 1, 10),
      lastUpdated: DateTime.now(),
    ),
    Product(
      id: 'PROD_004',
      name: 'Banana - Organic',
      barcode: '3456789012345',
      category: 'Fresh Produce',
      brand: 'Organic Farm',
      unitPrice: 0.89,
      costPrice: 0.45,
      stockQuantity: 120,
      minStockLevel: 20,
      maxStockLevel: 200,
      unit: 'per pound',
      taxRate: 0.00,
      isActive: true,
      description: 'Fresh organic bananas',
      createdDate: DateTime(2024, 1, 15),
      lastUpdated: DateTime.now(),
    ),
    Product(
      id: 'PROD_005',
      name: 'Smartphone Case - Clear',
      barcode: '4567890123456',
      category: 'Electronics',
      brand: 'Tech Pro',
      unitPrice: 19.99,
      costPrice: 8.50,
      stockQuantity: 25,
      minStockLevel: 5,
      maxStockLevel: 50,
      unit: 'Piece',
      taxRate: 0.10,
      isActive: true,
      description: 'Clear protective smartphone case',
      createdDate: DateTime(2024, 2, 1),
      lastUpdated: DateTime.now(),
    ),
    Product(
      id: 'PROD_006',
      name: 'Coffee Beans - Arabica',
      barcode: '5678901234567',
      category: 'Beverages',
      brand: 'Coffee Master',
      unitPrice: 12.99,
      costPrice: 7.50,
      stockQuantity: 35,
      minStockLevel: 8,
      maxStockLevel: 60,
      unit: 'Bag (500g)',
      taxRate: 0.05,
      isActive: true,
      description: 'Premium Arabica coffee beans',
      createdDate: DateTime(2024, 2, 5),
      lastUpdated: DateTime.now(),
    ),
  ];

  // Sample inventory counts
  static final List<InventoryCount> inventoryCounts = [
    InventoryCount(
      id: 'COUNT_001',
      productId: 'PROD_001',
      productName: 'Coca Cola 330ml',
      systemCount: 150,
      actualCount: 147,
      variance: -3,
      countedBy: 'demo_cashier',
      countedDate: DateTime.now().subtract(const Duration(hours: 2)),
      notes: 'Found 3 damaged bottles',
      status: CountStatus.completed,
    ),
    InventoryCount(
      id: 'COUNT_002',
      productId: 'PROD_002',
      productName: 'Bread - White Sliced',
      systemCount: 45,
      actualCount: 45,
      variance: 0,
      countedBy: 'demo_cashier',
      countedDate: DateTime.now().subtract(const Duration(hours: 1)),
      notes: 'Count matches system',
      status: CountStatus.completed,
    ),
    InventoryCount(
      id: 'COUNT_003',
      productId: 'PROD_003',
      productName: 'Milk - Whole 1L',
      systemCount: 78,
      actualCount: 80,
      variance: 2,
      countedBy: 'demo_manager',
      countedDate: DateTime.now().subtract(const Duration(minutes: 30)),
      notes: 'Found 2 additional cartons in storage',
      status: CountStatus.completed,
    ),
    InventoryCount(
      id: 'COUNT_004',
      productId: 'PROD_004',
      productName: 'Banana - Organic',
      systemCount: 120,
      actualCount: null,
      variance: null,
      countedBy: null,
      countedDate: null,
      notes: null,
      status: CountStatus.pending,
    ),
  ];

  // Sample purchase bills
  static final List<PurchaseBill> purchaseBills = [
    PurchaseBill(
      id: 'BILL_001',
      billNumber: 'PB-2024-001',
      supplierId: 'SUP_001',
      supplierName: 'ABC Wholesale Ltd',
      billDate: DateTime.now().subtract(const Duration(days: 3)),
      dueDate: DateTime.now().add(const Duration(days: 27)),
      totalAmount: 1250.75,
      taxAmount: 62.54,
      discountAmount: 50.00,
      netAmount: 1263.29,
      status: BillStatus.received,
      createdBy: 'demo_manager',
      createdDate: DateTime.now().subtract(const Duration(days: 3)),
      items: [
        PurchaseBillItem(
          productId: 'PROD_001',
          productName: 'Coca Cola 330ml',
          quantity: 100,
          unitCost: 0.80,
          totalCost: 80.00,
          taxRate: 0.05,
        ),
        PurchaseBillItem(
          productId: 'PROD_003',
          productName: 'Milk - Whole 1L',
          quantity: 60,
          unitCost: 2.10,
          totalCost: 126.00,
          taxRate: 0.00,
        ),
        PurchaseBillItem(
          productId: 'PROD_006',
          productName: 'Coffee Beans - Arabica',
          quantity: 20,
          unitCost: 7.50,
          totalCost: 150.00,
          taxRate: 0.05,
        ),
      ],
    ),
    PurchaseBill(
      id: 'BILL_002',
      billNumber: 'PB-2024-002',
      supplierId: 'SUP_002',
      supplierName: 'Fresh Foods Supply',
      billDate: DateTime.now().subtract(const Duration(days: 1)),
      dueDate: DateTime.now().add(const Duration(days: 29)),
      totalAmount: 456.30,
      taxAmount: 0.00,
      discountAmount: 15.30,
      netAmount: 441.00,
      status: BillStatus.pending,
      createdBy: 'demo_cashier',
      createdDate: DateTime.now().subtract(const Duration(days: 1)),
      items: [
        PurchaseBillItem(
          productId: 'PROD_002',
          productName: 'Bread - White Sliced',
          quantity: 50,
          unitCost: 1.50,
          totalCost: 75.00,
          taxRate: 0.00,
        ),
        PurchaseBillItem(
          productId: 'PROD_004',
          productName: 'Banana - Organic',
          quantity: 80,
          unitCost: 0.45,
          totalCost: 36.00,
          taxRate: 0.00,
        ),
      ],
    ),
  ];

  // Sample reports data
  static final ReportsData reportsData = ReportsData(
    totalProducts: products.length,
    totalStockValue: products.fold(0.0, (sum, p) => sum + (p.stockQuantity * p.costPrice)),
    lowStockItems: products.where((p) => p.stockQuantity <= p.minStockLevel).length,
    outOfStockItems: products.where((p) => p.stockQuantity == 0).length,
    todaySales: 2450.75,
    weeklySales: 12890.50,
    monthlySales: 54230.25,
    topSellingProducts: [
      TopSellingProduct('Coca Cola 330ml', 450, 675.00),
      TopSellingProduct('Milk - Whole 1L', 230, 802.70),
      TopSellingProduct('Bread - White Sliced', 180, 538.20),
    ],
    salesByCategory: {
      'Beverages': 2100.50,
      'Dairy': 1890.25,
      'Bakery': 1250.75,
      'Fresh Produce': 890.50,
      'Electronics': 450.75,
    },
    lastUpdated: DateTime.now(),
  );

  // Helper method to get user by username
  static User? getUserByUsername(String username) {
    try {
      return users.firstWhere((user) => user.username == username);
    } catch (e) {
      return null;
    }
  }

  // Helper method to get product by barcode
  static Product? getProductByBarcode(String barcode) {
    try {
      return products.firstWhere((product) => product.barcode == barcode);
    } catch (e) {
      return null;
    }
  }

  // Helper method to get product by ID
  static Product? getProductById(String id) {
    try {
      return products.firstWhere((product) => product.id == id);
    } catch (e) {
      return null;
    }
  }
}

// Demo data models
class Product {
  final String id;
  final String name;
  final String barcode;
  final String category;
  final String brand;
  final double unitPrice;
  final double costPrice;
  final int stockQuantity;
  final int minStockLevel;
  final int maxStockLevel;
  final String unit;
  final double taxRate;
  final bool isActive;
  final String description;
  final DateTime createdDate;
  final DateTime lastUpdated;

  Product({
    required this.id,
    required this.name,
    required this.barcode,
    required this.category,
    required this.brand,
    required this.unitPrice,
    required this.costPrice,
    required this.stockQuantity,
    required this.minStockLevel,
    required this.maxStockLevel,
    required this.unit,
    required this.taxRate,
    required this.isActive,
    required this.description,
    required this.createdDate,
    required this.lastUpdated,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'barcode': barcode,
      'category': category,
      'brand': brand,
      'unitPrice': unitPrice,
      'costPrice': costPrice,
      'stockQuantity': stockQuantity,
      'minStockLevel': minStockLevel,
      'maxStockLevel': maxStockLevel,
      'unit': unit,
      'taxRate': taxRate,
      'isActive': isActive,
      'description': description,
      'createdDate': createdDate.toIso8601String(),
      'lastUpdated': lastUpdated.toIso8601String(),
    };
  }
}

class InventoryCount {
  final String id;
  final String productId;
  final String productName;
  final int systemCount;
  final int? actualCount;
  final int? variance;
  final String? countedBy;
  final DateTime? countedDate;
  final String? notes;
  final CountStatus status;

  InventoryCount({
    required this.id,
    required this.productId,
    required this.productName,
    required this.systemCount,
    this.actualCount,
    this.variance,
    this.countedBy,
    this.countedDate,
    this.notes,
    required this.status,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'productId': productId,
      'productName': productName,
      'systemCount': systemCount,
      'actualCount': actualCount,
      'variance': variance,
      'countedBy': countedBy,
      'countedDate': countedDate?.toIso8601String(),
      'notes': notes,
      'status': status.name,
    };
  }
}

enum CountStatus { pending, inProgress, completed, cancelled }

class PurchaseBill {
  final String id;
  final String billNumber;
  final String supplierId;
  final String supplierName;
  final DateTime billDate;
  final DateTime dueDate;
  final double totalAmount;
  final double taxAmount;
  final double discountAmount;
  final double netAmount;
  final BillStatus status;
  final String createdBy;
  final DateTime createdDate;
  final List<PurchaseBillItem> items;

  PurchaseBill({
    required this.id,
    required this.billNumber,
    required this.supplierId,
    required this.supplierName,
    required this.billDate,
    required this.dueDate,
    required this.totalAmount,
    required this.taxAmount,
    required this.discountAmount,
    required this.netAmount,
    required this.status,
    required this.createdBy,
    required this.createdDate,
    required this.items,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'billNumber': billNumber,
      'supplierId': supplierId,
      'supplierName': supplierName,
      'billDate': billDate.toIso8601String(),
      'dueDate': dueDate.toIso8601String(),
      'totalAmount': totalAmount,
      'taxAmount': taxAmount,
      'discountAmount': discountAmount,
      'netAmount': netAmount,
      'status': status.name,
      'createdBy': createdBy,
      'createdDate': createdDate.toIso8601String(),
      'items': items.map((item) => item.toMap()).toList(),
    };
  }
}

class PurchaseBillItem {
  final String productId;
  final String productName;
  final int quantity;
  final double unitCost;
  final double totalCost;
  final double taxRate;

  PurchaseBillItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCost,
    required this.totalCost,
    required this.taxRate,
  });

  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'productName': productName,
      'quantity': quantity,
      'unitCost': unitCost,
      'totalCost': totalCost,
      'taxRate': taxRate,
    };
  }
}

enum BillStatus { draft, pending, received, paid, cancelled }

class ReportsData {
  final int totalProducts;
  final double totalStockValue;
  final int lowStockItems;
  final int outOfStockItems;
  final double todaySales;
  final double weeklySales;
  final double monthlySales;
  final List<TopSellingProduct> topSellingProducts;
  final Map<String, double> salesByCategory;
  final DateTime lastUpdated;

  ReportsData({
    required this.totalProducts,
    required this.totalStockValue,
    required this.lowStockItems,
    required this.outOfStockItems,
    required this.todaySales,
    required this.weeklySales,
    required this.monthlySales,
    required this.topSellingProducts,
    required this.salesByCategory,
    required this.lastUpdated,
  });

  Map<String, dynamic> toMap() {
    return {
      'totalProducts': totalProducts,
      'totalStockValue': totalStockValue,
      'lowStockItems': lowStockItems,
      'outOfStockItems': outOfStockItems,
      'todaySales': todaySales,
      'weeklySales': weeklySales,
      'monthlySales': monthlySales,
      'topSellingProducts': topSellingProducts.map((p) => p.toMap()).toList(),
      'salesByCategory': salesByCategory,
      'lastUpdated': lastUpdated.toIso8601String(),
    };
  }
}

class TopSellingProduct {
  final String name;
  final int quantitySold;
  final double totalRevenue;

  TopSellingProduct(this.name, this.quantitySold, this.totalRevenue);

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'quantitySold': quantitySold,
      'totalRevenue': totalRevenue,
    };
  }
}