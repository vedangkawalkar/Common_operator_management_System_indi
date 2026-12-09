import 'dart:io';

import 'package:coms_cable/main.dart';
import 'package:coms_cable/repositories/in_memory_cable_repository.dart';
import 'package:coms_cable/services/plan_attachment_service.dart';
import 'package:coms_cable/state/cable_store.dart';
import 'package:coms_cable/state/plan_attachments_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App navigates across Home, Customers, Plans, and Viewer cleanly',
      (WidgetTester tester) async {
    final repo = InMemoryCableRepository();
    addTearDown(repo.dispose);
    // Prepare a real temporary image file synchronously so FakeAsync doesn't stall.
    final tempDir = Directory.systemTemp.createTempSync('coms_widget_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final imgFile = File('${tempDir.path}${Platform.pathSeparator}sample.png');
    imgFile.writeAsBytesSync(const <int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);
    final attachmentRepo = InMemoryPlanAttachmentRepository(
      initialAttachments: {
        'plan_basic': PlanAttachment(
          planId: 'plan_basic',
          filePath: imgFile.path,
          fileName: 'sample.png',
          type: PlanAttachmentType.image,
          updatedAt: DateTime(2026, 12, 8),
        ),
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cableRepositoryProvider.overrideWithValue(repo),
          planAttachmentRepositoryProvider.overrideWithValue(attachmentRepo),
        ],
        child: const ComsCableApp(),
      ),
    );

    // Wait for async stream initialization & seed data.
    await tester.pumpAndSettle();

    // Home screen displays insights, best-sellers, overdue, and export at bottom.
    expect(find.text('Operator Insights'), findsOneWidget);
    expect(find.text('Total Revenue'), findsOneWidget);

    final homeScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;

    await tester.scrollUntilVisible(
      find.text('Monthly Revenue (Last 6 Months)'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('Monthly Revenue (Last 6 Months)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Best-Seller Plans'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('Best-Seller Plans'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Overdue & Expired Plans'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('Overdue & Expired Plans'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Download Operator Data'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('Download Operator Data'), findsOneWidget);
    expect(find.text('Excel (.xlsx)'), findsOneWidget);
    expect(find.text('PDF (.pdf)'), findsOneWidget);

    // Navigate to Customers page.
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();

    expect(find.text('Customers (8)'), findsOneWidget);
    expect(find.text('Amit Verma'), findsOneWidget);

    // Filter by Overdue and verify Priya Nair is visible while Amit Verma is hidden.
    await tester.tap(find.widgetWithText(FilterChip, 'Overdue'));
    await tester.pumpAndSettle();
    expect(find.text('Priya Nair'), findsOneWidget);
    expect(find.text('Amit Verma'), findsNothing);

    // Tap Priya Nair to open full Customer Profile.
    await tester.tap(find.text('Priya Nair'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Payment History'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('Plan History'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('Plan History'), findsOneWidget);

    // Delete Priya Nair via the Delete button on Customer Profile.
    await tester.tap(find.byTooltip('Delete Customer'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Customer?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Customers (7)'), findsOneWidget);
    expect(find.text('Priya Nair'), findsNothing);

    // Navigate to Plans page.
    await tester.tap(find.text('Plans'));
    await tester.pumpAndSettle();

    expect(find.text('Plans (4)'), findsOneWidget);
    expect(find.text('Basic Starter'), findsOneWidget);
    expect(find.text('View Image'), findsOneWidget);

    // Open image brochure viewer and verify top Back button returns to Plans.
    await tester.tap(find.text('View Image'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Back to Plans'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to Plans'));
    await tester.pumpAndSettle();
    expect(find.text('Plans (4)'), findsOneWidget);

    // Open New Customer / Payment sheet from Customers page and verify cycles multiplier.
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Customer'));
    await tester.pumpAndSettle();

    expect(find.text('Number of Cycles'), findsOneWidget);
    // Default cycles is 1 and Basic Starter (lowest-price plan) is 199.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('199'), findsOneWidget);

    // Tap '+' to increase cycles to 2 -> amount auto-calculates to 398.
    await tester.tap(find.byTooltip('Increase cycles'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('398'), findsOneWidget);
  });
}
