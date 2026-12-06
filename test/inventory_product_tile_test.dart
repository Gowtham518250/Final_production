import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/features/inventory/widgets/inventory_product_tile.dart';

void main() {
  testWidgets('inventory product tile stays usable on a narrow screen', (
    tester,
  ) async {
    var editCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: SingleChildScrollView(
              child: SizedBox(
                width: 360,
                child: InventoryProductTile(
                  product: const {
                    'product_name': 'Long product name for a small shop',
                    'sku': '8901234567890',
                    'category': 'Grocery',
                    'unit_price': 49.5,
                    'current_stock': 2,
                    'min_stock': 5,
                    'unit': 'pcs',
                  },
                  image: const Icon(Icons.inventory_2_outlined),
                  onEdit: () => editCount++,
                  onEditImage: () {},
                  onDelete: () {},
                  onShareLowStock: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Low stock'), findsOneWidget);
    expect(find.byTooltip('Edit product'), findsOneWidget);
    expect(find.byTooltip('Delete product'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit product'));
    expect(editCount, 1);
  });
}
