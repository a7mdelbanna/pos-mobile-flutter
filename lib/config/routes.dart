/// Named routes for the POS mobile application
abstract class AppRoutes {
  // Authentication routes
  static const String splash = '/';
  static const String login = '/login';
  static const String biometricSetup = '/biometric-setup';
  
  // Main application routes
  static const String dashboard = '/dashboard';
  static const String home = '/home';
  static const String pos = '/pos';
  static const String inventory = '/inventory';
  static const String reports = '/reports';
  static const String settings = '/settings';
  
  // Additional main routes
  static const String auditCount = '/audit-count';
  static const String purchaseBill = '/purchase-bill';
  static const String products = '/products';
  
  // Product management routes
  static const String productList = '/products';
  static const String productDetail = '/product-detail';
  static const String addProduct = '/add-product';
  static const String editProduct = '/edit-product';
  
  // Transaction routes
  static const String transactionHistory = '/transactions';
  static const String transactionDetail = '/transaction-detail';
  static const String receipt = '/receipt';
  
  // Customer management routes
  static const String customerList = '/customers';
  static const String customerDetail = '/customer-detail';
  static const String addCustomer = '/add-customer';
  
  // Settings routes
  static const String profile = '/profile';
  static const String deviceSettings = '/device-settings';
  static const String printerSettings = '/printer-settings';
  static const String taxSettings = '/tax-settings';
  static const String backupRestore = '/backup-restore';
  
  // Error and utility routes
  static const String error = '/error';
  static const String offline = '/offline';
  static const String maintenance = '/maintenance';
  
  /// Get all available routes
  static List<String> get allRoutes => [
    splash,
    login,
    biometricSetup,
    dashboard,
    home,
    pos,
    inventory,
    reports,
    settings,
    auditCount,
    purchaseBill,
    products,
    productList,
    productDetail,
    addProduct,
    editProduct,
    transactionHistory,
    transactionDetail,
    receipt,
    customerList,
    customerDetail,
    addCustomer,
    profile,
    deviceSettings,
    printerSettings,
    taxSettings,
    backupRestore,
    error,
    offline,
    maintenance,
  ];
  
  /// Check if a route requires authentication
  static bool requiresAuthentication(String route) {
    const publicRoutes = [
      splash,
      login,
      biometricSetup,
      error,
      offline,
      maintenance,
    ];
    return !publicRoutes.contains(route);
  }
  
  /// Check if a route is a main navigation route
  static bool isMainNavigationRoute(String route) {
    const mainRoutes = [
      dashboard,
      home,
      pos,
      inventory,
      reports,
      settings,
      auditCount,
      purchaseBill,
      products,
    ];
    return mainRoutes.contains(route);
  }
  
  /// Get the parent route for nested routes
  static String? getParentRoute(String route) {
    if (route.startsWith('/product')) return productList;
    if (route.startsWith('/transaction')) return transactionHistory;
    if (route.startsWith('/customer')) return customerList;
    if (route == profile || 
        route == deviceSettings || 
        route == printerSettings ||
        route == taxSettings ||
        route == backupRestore) {
      return settings;
    }
    return null;
  }
  
  /// Get route title for display
  static String getRouteTitle(String route) {
    switch (route) {
      case splash:
        return 'Loading';
      case login:
        return 'Sign In';
      case biometricSetup:
        return 'Biometric Setup';
      case dashboard:
        return 'Dashboard';
      case home:
        return 'Home';
      case pos:
        return 'Point of Sale';
      case inventory:
        return 'Inventory';
      case reports:
        return 'Reports';
      case settings:
        return 'Settings';
      case auditCount:
        return 'Audit Count';
      case purchaseBill:
        return 'Purchase Bill';
      case products:
        return 'Products';
      case productList:
        return 'Products';
      case productDetail:
        return 'Product Details';
      case addProduct:
        return 'Add Product';
      case editProduct:
        return 'Edit Product';
      case transactionHistory:
        return 'Transaction History';
      case transactionDetail:
        return 'Transaction Details';
      case receipt:
        return 'Receipt';
      case customerList:
        return 'Customers';
      case customerDetail:
        return 'Customer Details';
      case addCustomer:
        return 'Add Customer';
      case profile:
        return 'Profile';
      case deviceSettings:
        return 'Device Settings';
      case printerSettings:
        return 'Printer Settings';
      case taxSettings:
        return 'Tax Settings';
      case backupRestore:
        return 'Backup & Restore';
      case error:
        return 'Error';
      case offline:
        return 'Offline Mode';
      case maintenance:
        return 'Maintenance';
      default:
        return 'POS Mobile';
    }
  }
}