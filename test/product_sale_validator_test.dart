import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/product_sale_validator.dart';

void main() {
  final sampleCatalog = <Map<String, dynamic>>[
    {
      'id': 101,
      'product_name': 'Milk',
      'barcode': 'MILK001',
      'sku': 'MILK001',
      'barcodes': ['MILK001', '890123456001'],
      'selling_price': 10.0,
      'current_stock': 5.0,
      'shop_id': 1,
      'is_active': true,
    },
    {
      'id': 102,
      'product_name': 'Ghee',
      'barcode': 'GHEE001',
      'sku': 'GHEE001',
      'selling_price': 20.0,
      'current_stock': 12.0,
      'shop_id': 1,
      'is_active': true,
    },
    {
      'id': 103,
      'product_name': 'Archived Biscuit',
      'barcode': 'BISC001',
      'selling_price': 15.0,
      'current_stock': 10.0,
      'shop_id': 1,
      'is_active': false,
    },
    {
      'id': 104,
      'product_name': 'Other Shop Sugar',
      'barcode': 'SUG001',
      'selling_price': 45.0,
      'current_stock': 20.0,
      'shop_id': 2,
      'owner_id': 99,
      'is_active': true,
    },
    {
      'id': 105,
      'product_name': 'Leading Zero Oil',
      'barcode': '0012345',
      'sku': '0012345',
      'selling_price': 120.0,
      'current_stock': 8.0,
      'shop_id': 1,
      'is_active': true,
    },
  ];

  group('ProductSaleValidator', () {
    test('Case A: accepts valid manual product sale with matching ID, name, barcode, price', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          scannedBarcode: 'MILK001',
          sellingPrice: 10.0,
          quantity: 2,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isTrue);
      expect(result.status, ProductValidationStatus.valid);
      expect(result.resolvedProductId, 101);
      expect(result.resolvedProductName, 'Milk');
      expect(result.catalogPrice, 10.0);
    });

    test('accepts valid barcode-only lookup from local catalogue', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productName: 'Milk',
          scannedBarcode: 'milk001',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isTrue);
      expect(result.resolvedProductId, 101);
      expect(result.resolvedBarcode, 'MILK001');
    });

    test('Case B: rejects wrong barcode for selected product', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          scannedBarcode: 'GHEE001',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.barcodeMismatch);
    });

    test('Case C: rejects wrong product name for selected product ID', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Ghee',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.productNameMismatch);
    });

    test('Case D: rejects unknown product ID without silently creating product', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 999,
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.productNotFound);
    });

    test('Case E: rejects unknown scanned barcode', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productName: '',
          scannedBarcode: 'UNKNOWN999',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.barcodeNotFound);
    });

    test('Case F: rejects product belonging to another shop', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 104,
          productName: 'Other Shop Sugar',
          sellingPrice: 45.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.shopMismatch);
    });

    test('rejects inactive product', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 103,
          productName: 'Archived Biscuit',
          sellingPrice: 15.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.productInactive);
    });

    test('rejects unauthorized price override', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 8.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.priceMismatch);
    });

    test('accepts legitimate line discount while preserving catalogue unit price', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: 2,
          discountAmount: 2.0,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isTrue);
      expect(result.catalogPrice, 10.0);
    });

    test('accepts authorized price override when price matches authorized override', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 8.0,
          quantity: 1,
          activeShopId: 1,
          priceOverrideAuthorized: true,
          authorizedOverridePrice: 8.0,
          priceOverrideReason: 'Near expiry discount',
        ),
        sampleCatalog,
      );

      expect(result.isValid, isTrue);
      expect(result.validatedSellingPrice, 8.0);
    });

    test('rejects zero or negative quantity', () {
      final zeroQty = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: 0,
          activeShopId: 1,
        ),
        sampleCatalog,
      );
      final negQty = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: -2,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(zeroQty.status, ProductValidationStatus.invalidQuantity);
      expect(negQty.status, ProductValidationStatus.invalidQuantity);
    });

    test('rejects insufficient local stock when negative stock is disabled', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: 10,
          activeShopId: 1,
          allowNegativeStock: false,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.insufficientLocalStock);
    });

    test('allows sale when negative stock is explicitly enabled', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: 10,
          activeShopId: 1,
          allowNegativeStock: true,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isTrue);
    });

    test('enforces cumulative stock across multiple cart lines for the same product', () {
      final cartResult = ProductSaleValidator.validateCart(
        const [
          ProductSaleValidationInput(
            productId: 101,
            productName: 'Milk',
            sellingPrice: 10.0,
            quantity: 3,
          ),
          ProductSaleValidationInput(
            productId: 101,
            productName: 'Milk',
            sellingPrice: 10.0,
            quantity: 3,
          ),
        ],
        sampleCatalog,
        activeShopId: 1,
      );

      expect(cartResult.isValid, isFalse);
      expect(
        cartResult.firstError?.status,
        ProductValidationStatus.insufficientLocalStock,
      );
    });

    test('preserves leading zeros in barcode matching', () {
      final valid = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productName: 'Leading Zero Oil',
          scannedBarcode: '0012345',
          sellingPrice: 120.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );
      final stripped = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productName: 'Leading Zero Oil',
          scannedBarcode: '12345',
          sellingPrice: 120.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(valid.isValid, isTrue);
      expect(valid.resolvedProductId, 105);
      expect(stripped.isValid, isFalse);
      expect(stripped.status, ProductValidationStatus.barcodeNotFound);
    });

    test('supports multiple barcodes per product', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          scannedBarcode: '890123456001',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isTrue);
    });

    test('never identifies stock-tracked products by name alone', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
          isCustomItem: false,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.productNotFound);
    });

    test('rejects stock-tracked sale when local catalogue is unavailable', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productId: 101,
          productName: 'Milk',
          sellingPrice: 10.0,
          quantity: 1,
          activeShopId: 1,
        ),
        const [],
      );

      expect(result.isValid, isFalse);
      expect(result.status, ProductValidationStatus.catalogueUnavailable);
    });

    test('allows explicit custom item without catalogue link', () {
      final result = ProductSaleValidator.validateItem(
        const ProductSaleValidationInput(
          productName: 'Custom Gift Wrap',
          sellingPrice: 25.0,
          quantity: 1,
          isCustomItem: true,
        ),
        sampleCatalog,
      );

      expect(result.isValid, isTrue);
    });
  });
}
