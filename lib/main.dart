import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:math';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Automated Order Fulfillment',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A5F),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Segoe UI',
      ),
      home: const AutomatedFulfillmentDashboard(),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// PRODUCT MODEL
// ═══════════════════════════════════════════════════════════════════════════
class Product {
  final String id;
  final String name;
  final double price;
  final String category;
  final IconData icon;
  int stock;

  Product({
    required this.id,
    required this.name,
    required this.price,
    required this.category,
    required this.icon,
    required this.stock,
  });
}

// ═══════════════════════════════════════════════════════════════════════════
// CART ITEM MODEL
// ═══════════════════════════════════════════════════════════════════════════
class CartItem {
  final Product product;
  int quantity;

  CartItem({required this.product, this.quantity = 1});

  double get total => product.price * quantity;
}

// ═══════════════════════════════════════════════════════════════════════════
// LOG ENTRY MODEL
// ═══════════════════════════════════════════════════════════════════════════
class LogEntry {
  final String message;
  final LogType type;
  final DateTime timestamp;

  LogEntry({required this.message, required this.type, DateTime? timestamp})
    : timestamp = timestamp ?? DateTime.now();
}

enum LogType { info, success, warning, error, processing }

// ═══════════════════════════════════════════════════════════════════════════
// MAIN DASHBOARD WIDGET
// ═══════════════════════════════════════════════════════════════════════════
class AutomatedFulfillmentDashboard extends StatefulWidget {
  const AutomatedFulfillmentDashboard({super.key});

  @override
  State<AutomatedFulfillmentDashboard> createState() =>
      _AutomatedFulfillmentDashboardState();
}

class _AutomatedFulfillmentDashboardState
    extends State<AutomatedFulfillmentDashboard> {
  // ─────────────────────────────────────────────────────────────────────────
  // STATE VARIABLES
  // ─────────────────────────────────────────────────────────────────────────
  late SharedPreferences _prefs;
  bool _isLoading = true;
  bool _isProcessing = false;
  bool _showReceipt = false;

  // Inventory Products
  final List<Product> _products = [
    Product(
      id: 'WH001',
      name: 'Wireless Headphones Pro',
      price: 129.99,
      category: 'Electronics',
      icon: Icons.headphones,
      stock: 50,
    ),
    Product(
      id: 'SW002',
      name: 'Smart Watch Series X',
      price: 299.99,
      category: 'Wearables',
      icon: Icons.watch,
      stock: 30,
    ),
    Product(
      id: 'UC003',
      name: 'USB-C Fast Charger',
      price: 24.99,
      category: 'Accessories',
      icon: Icons.cable,
      stock: 100,
    ),
    Product(
      id: 'KB004',
      name: 'Mechanical Keyboard RGB',
      price: 89.99,
      category: 'Peripherals',
      icon: Icons.keyboard,
      stock: 45,
    ),
    Product(
      id: 'MS005',
      name: 'Ergonomic Mouse',
      price: 49.99,
      category: 'Peripherals',
      icon: Icons.mouse,
      stock: 60,
    ),
  ];

  // Shopping Cart
  List<CartItem> _cart = [];

  // Automation Logs
  List<LogEntry> _logs = [];

  // Receipt Data
  Map<String, dynamic> _receiptData = {};

  // Tax Rate
  static const double _taxRate = 0.08;

  // ─────────────────────────────────────────────────────────────────────────
  // INITIALIZATION
  // ─────────────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    _prefs = await SharedPreferences.getInstance();
    await _loadInventoryFromStorage();

    // Add initial cart items for demo
    _cart = [
      CartItem(product: _products[0], quantity: 1),
      CartItem(product: _products[1], quantity: 1),
      CartItem(product: _products[2], quantity: 2),
    ];

    _addLog('System initialized. Local Storage connected.', LogType.info);
    _addLog('Inventory loaded from persistent storage.', LogType.success);

    setState(() => _isLoading = false);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LOCAL STORAGE OPERATIONS
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> _loadInventoryFromStorage() async {
    for (var product in _products) {
      final storedStock = _prefs.getInt('stock_${product.id}');
      if (storedStock != null) {
        product.stock = storedStock;
      } else {
        // First time: save initial stock to Local Storage
        await _prefs.setInt('stock_${product.id}', product.stock);
      }
    }
  }

  Future<void> _saveStockToStorage(String productId, int newStock) async {
    await _prefs.setInt('stock_$productId', newStock);
  }

  Future<void> _resetInventory() async {
    final initialStocks = {
      'WH001': 50,
      'SW002': 30,
      'UC003': 100,
      'KB004': 45,
      'MS005': 60,
    };

    for (var product in _products) {
      product.stock = initialStocks[product.id] ?? 50;
      await _prefs.setInt('stock_${product.id}', product.stock);
    }

    setState(() {
      _showReceipt = false;
      _logs.clear();
    });

    _addLog('⚠️ INVENTORY RESET: All stock levels restored.', LogType.warning);
    _addLog('Local Storage updated with initial values.', LogType.info);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CALCULATIONS
  // ─────────────────────────────────────────────────────────────────────────
  double get _subtotal => _cart.fold(0, (sum, item) => sum + item.total);

  double get _taxAmount => _subtotal * _taxRate;

  double get _discount => _subtotal > 400 ? _subtotal * 0.10 : 0;

  double get _grandTotal => _subtotal + _taxAmount - _discount;

  // ─────────────────────────────────────────────────────────────────────────
  // LOGGING
  // ─────────────────────────────────────────────────────────────────────────
  void _addLog(String message, LogType type) {
    setState(() {
      _logs.insert(0, LogEntry(message: message, type: type));
    });
  }

  // ─────────────────────────────────────────────────────────────────────────
  // THE AUTOMATED FULFILLMENT ENGINE
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> _initiateAutomatedFulfillment() async {
    if (_cart.isEmpty) {
      _addLog('ERROR: Cart is empty. Cannot process.', LogType.error);
      return;
    }

    setState(() {
      _isProcessing = true;
      _showReceipt = false;
    });

    _addLog('═══════════════════════════════════════', LogType.info);
    _addLog('🚀 AUTOMATED FULFILLMENT INITIATED', LogType.info);
    _addLog('═══════════════════════════════════════', LogType.info);

    try {
      // ═══════════════════════════════════════════════════════════════════
      // STEP 1: REAL-TIME INVENTORY CHECK
      // ═══════════════════════════════════════════════════════════════════
      _addLog('📦 STEP 1: Inventory Availability Check...', LogType.processing);
      await Future.delayed(const Duration(milliseconds: 1500));

      for (var cartItem in _cart) {
        final product = cartItem.product;
        final currentStock =
            _prefs.getInt('stock_${product.id}') ?? product.stock;

        _addLog(
          '   └─ ${product.name}: Requested ${cartItem.quantity}, Available: $currentStock',
          LogType.info,
        );

        if (currentStock < cartItem.quantity) {
          throw Exception(
            'STOCKOUT: ${product.name} - Only $currentStock available!',
          );
        }
      }

      _addLog('✅ Inventory Check PASSED - All items in stock', LogType.success);
      await Future.delayed(const Duration(milliseconds: 500));

      // ═══════════════════════════════════════════════════════════════════
      // STEP 2: PRICING ENGINE (TAX & DISCOUNTS)
      // ═══════════════════════════════════════════════════════════════════
      _addLog('💰 STEP 2: Pricing Engine Processing...', LogType.processing);
      await Future.delayed(const Duration(milliseconds: 1500));

      _addLog(
        '   └─ Subtotal: \$${_subtotal.toStringAsFixed(2)}',
        LogType.info,
      );
      _addLog(
        '   └─ Tax (8%): \$${_taxAmount.toStringAsFixed(2)}',
        LogType.info,
      );

      if (_discount > 0) {
        _addLog(
          '   └─ 🎉 AUTO-DISCOUNT (10% for orders >\$400): -\$${_discount.toStringAsFixed(2)}',
          LogType.success,
        );
      }

      _addLog(
        '   └─ GRAND TOTAL: \$${_grandTotal.toStringAsFixed(2)}',
        LogType.info,
      );
      _addLog('✅ Pricing Calculation COMPLETE', LogType.success);
      await Future.delayed(const Duration(milliseconds: 500));

      // ═══════════════════════════════════════════════════════════════════
      // STEP 3: PAYMENT GATEWAY SIMULATION
      // ═══════════════════════════════════════════════════════════════════
      _addLog('💳 STEP 3: Payment Gateway Handshake...', LogType.processing);
      await Future.delayed(const Duration(milliseconds: 2000));

      // Simulate 95% success rate
      final random = Random();
      if (random.nextDouble() < 0.05) {
        throw Exception('PAYMENT_DECLINED: Card authorization failed');
      }

      final transactionId = 'TXN${DateTime.now().millisecondsSinceEpoch}';
      _addLog('   └─ Transaction ID: $transactionId', LogType.info);
      _addLog('   └─ Payment Method: **** **** **** 4242', LogType.info);
      _addLog('✅ Payment AUTHORIZED', LogType.success);
      await Future.delayed(const Duration(milliseconds: 500));

      // ═══════════════════════════════════════════════════════════════════
      // STEP 4: INVENTORY SYNC TO LOCAL STORAGE
      // ═══════════════════════════════════════════════════════════════════
      _addLog('🔄 STEP 4: Real-Time Inventory Sync...', LogType.processing);
      await Future.delayed(const Duration(milliseconds: 1500));

      for (var cartItem in _cart) {
        final product = cartItem.product;
        final oldStock = product.stock;
        final newStock = oldStock - cartItem.quantity;

        // Update in memory
        product.stock = newStock;

        // Persist to Local Storage
        await _saveStockToStorage(product.id, newStock);

        _addLog(
          '   └─ ${product.name}: $oldStock → $newStock (saved to LocalStorage)',
          LogType.info,
        );
      }

      _addLog('✅ Inventory Sync COMPLETE - Data Persisted', LogType.success);
      await Future.delayed(const Duration(milliseconds: 500));

      // ═══════════════════════════════════════════════════════════════════
      // STEP 5: GENERATE DIGITAL RECEIPT
      // ═══════════════════════════════════════════════════════════════════
      _addLog('📄 STEP 5: Generating Digital Receipt...', LogType.processing);
      await Future.delayed(const Duration(milliseconds: 1000));

      final orderId =
          'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';

      _receiptData = {
        'orderId': orderId,
        'transactionId': transactionId,
        'items': List.from(_cart),
        'subtotal': _subtotal,
        'tax': _taxAmount,
        'discount': _discount,
        'total': _grandTotal,
        'timestamp': DateTime.now(),
      };

      _addLog('═══════════════════════════════════════', LogType.success);
      _addLog('🎉 ORDER $orderId COMPLETED SUCCESSFULLY', LogType.success);
      _addLog('═══════════════════════════════════════', LogType.success);

      setState(() {
        _showReceipt = true;
        _cart.clear();
      });
    } catch (e) {
      _addLog('═══════════════════════════════════════', LogType.error);
      _addLog(
        '❌ FULFILLMENT FAILED: ${e.toString().replaceAll('Exception: ', '')}',
        LogType.error,
      );
      _addLog('═══════════════════════════════════════', LogType.error);
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // UI BUILD
  // ─────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Connecting to Local Storage...'),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEFT PANEL: Cart & Inventory
                  Expanded(flex: 5, child: _buildLeftPanel()),
                  const SizedBox(width: 24),
                  // RIGHT PANEL: Automation Logs
                  Expanded(flex: 4, child: _buildRightPanel()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // HEADER
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E3A5F),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.store, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Automated Order Fulfillment',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Real-Time Inventory Sync • Proof of Concept',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.green.withOpacity(0.5)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.storage, color: Colors.greenAccent, size: 16),
                SizedBox(width: 6),
                Text(
                  'LocalStorage: Connected',
                  style: TextStyle(color: Colors.greenAccent, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          OutlinedButton.icon(
            onPressed: _resetInventory,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Reset Inventory'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: const BorderSide(color: Colors.white30),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LEFT PANEL
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildLeftPanel() {
    return Column(
      children: [
        // Inventory Card
        Expanded(flex: 3, child: _buildInventoryCard()),
        const SizedBox(height: 16),
        // Cart Card
        Expanded(flex: 4, child: _buildCartCard()),
      ],
    );
  }

  Widget _buildInventoryCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.inventory_2, color: Colors.blue[700], size: 24),
                const SizedBox(width: 12),
                const Text(
                  'Current Inventory',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Persisted in LocalStorage',
                    style: TextStyle(color: Colors.blue[700], fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: _products.length,
                itemBuilder: (context, index) {
                  final product = _products[index];
                  final isLowStock = product.stock < 10;
                  final isOutOfStock = product.stock <= 0;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isOutOfStock
                          ? Colors.red[50]
                          : isLowStock
                          ? Colors.orange[50]
                          : Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isOutOfStock
                            ? Colors.red[200]!
                            : isLowStock
                            ? Colors.orange[200]!
                            : Colors.grey[200]!,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(product.icon, size: 20, color: Colors.grey[600]),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '\$${product.price.toStringAsFixed(2)} • ${product.category}',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isOutOfStock
                                ? Colors.red
                                : isLowStock
                                ? Colors.orange
                                : Colors.green,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isOutOfStock ? 'OUT' : '${product.stock}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.shopping_cart, color: Colors.green[700], size: 24),
                const SizedBox(width: 12),
                const Text(
                  'Shopping Cart',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (_cart.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green[700],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_cart.length} items',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _showReceipt ? _buildReceiptView() : _buildCartItems(),
            ),
            const Divider(),
            if (!_showReceipt) ...[
              _buildPriceSummary(),
              const SizedBox(height: 16),
              _buildFulfillmentButton(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCartItems() {
    if (_cart.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 48,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 12),
            Text(
              'Cart is empty',
              style: TextStyle(color: Colors.grey[500], fontSize: 16),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _cart = [
                    CartItem(product: _products[0], quantity: 1),
                    CartItem(product: _products[1], quantity: 1),
                    CartItem(product: _products[2], quantity: 2),
                  ];
                  _showReceipt = false;
                });
                _addLog('Cart reloaded with demo items.', LogType.info);
              },
              child: const Text('Load Demo Items'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _cart.length,
      itemBuilder: (context, index) {
        final item = _cart[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Icon(
                  item.product.icon,
                  size: 20,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.product.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '\$${item.product.price.toStringAsFixed(2)} × ${item.quantity}',
                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
                    ),
                  ],
                ),
              ),
              Text(
                '\$${item.total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPriceSummary() {
    return Column(
      children: [
        _buildPriceRow('Subtotal', _subtotal),
        const SizedBox(height: 4),
        _buildPriceRow('Tax (8%)', _taxAmount),
        if (_discount > 0) ...[
          const SizedBox(height: 4),
          _buildPriceRow('Auto-Discount (10%)', -_discount, isDiscount: true),
        ],
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Grand Total',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              '\$${_grandTotal.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.green[700],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPriceRow(
    String label,
    double amount, {
    bool isDiscount = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.grey[600])),
        Text(
          '${isDiscount ? '-' : ''}\$${amount.abs().toStringAsFixed(2)}',
          style: TextStyle(
            color: isDiscount ? Colors.green[700] : null,
            fontWeight: isDiscount ? FontWeight.w600 : null,
          ),
        ),
      ],
    );
  }

  Widget _buildFulfillmentButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: _isProcessing || _cart.isEmpty
            ? null
            : _initiateAutomatedFulfillment,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1E3A5F),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey[300],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        child: _isProcessing
            ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                  SizedBox(width: 12),
                  Text('PROCESSING...', style: TextStyle(fontSize: 16)),
                ],
              )
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.rocket_launch, size: 20),
                  SizedBox(width: 10),
                  Text(
                    'INITIATE AUTOMATED FULFILLMENT',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildReceiptView() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green[200]!),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 48),
          const SizedBox(height: 12),
          const Text(
            'Order Completed!',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Order ID: ${_receiptData['orderId']}',
            style: TextStyle(color: Colors.grey[700]),
          ),
          Text(
            'Transaction: ${_receiptData['transactionId']}',
            style: TextStyle(color: Colors.grey[600], fontSize: 12),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.storage, color: Colors.blue, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Total: \$${_receiptData['total']?.toStringAsFixed(2) ?? '0.00'}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.sync, color: Colors.green, size: 16),
              SizedBox(width: 6),
              Text(
                'Inventory synced to LocalStorage',
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // RIGHT PANEL: AUTOMATION LOGS
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildRightPanel() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.terminal, color: Colors.purple[700], size: 24),
                const SizedBox(width: 12),
                const Text(
                  'Automation Logs',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(() => _logs.clear()),
                  icon: const Icon(Icons.clear_all, size: 18),
                  label: const Text('Clear'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey[600],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _logs.isEmpty
                    ? Center(
                        child: Text(
                          'Awaiting automation...',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _logs.length,
                        itemBuilder: (context, index) {
                          final log = _logs[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${log.timestamp.hour.toString().padLeft(2, '0')}:${log.timestamp.minute.toString().padLeft(2, '0')}:${log.timestamp.second.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 11,
                                    fontFamily: 'Consolas',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    log.message,
                                    style: TextStyle(
                                      color: _getLogColor(log.type),
                                      fontSize: 13,
                                      fontFamily: 'Consolas',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getLogColor(LogType type) {
    switch (type) {
      case LogType.info:
        return Colors.grey[400]!;
      case LogType.success:
        return const Color(0xFF4ADE80);
      case LogType.warning:
        return const Color(0xFFFBBF24);
      case LogType.error:
        return const Color(0xFFF87171);
      case LogType.processing:
        return const Color(0xFF60A5FA);
    }
  }
}
