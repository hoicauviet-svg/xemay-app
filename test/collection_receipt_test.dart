import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xemay_app/models/finance/opening_debt.dart';
import 'package:xemay_app/models/orders/order_details.dart';
import 'package:xemay_app/models/pawn/pawn_models.dart';
import 'package:xemay_app/models/printing/collection_receipt_data.dart';
import 'package:xemay_app/services/collection_receipt_pdf.dart';
import 'package:xemay_app/views/printing/collection_receipt_preview_popup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Collection receipts keep payment amounts and remaining balances', () {
    final order = CollectionReceiptData.order(
      orderId: 42,
      order: OrderDetails(
        header: const {'IdHoaDon': 42},
        customer: const {
          'TenKhachHang': 'Nguyễn Văn Bình',
          'SoDienThoai': '0901234567',
          'DiaChiHienThi': 'Mậu A',
        },
        lines: const [],
        debts: const [
          {'SoTienConNo': 60000},
        ],
        payments: const [],
      ),
      payment: {
        'IdTraNo': 9,
        'NgayTra': DateTime.utc(2026, 12, 31),
        'SotienTra': 40000,
        'SoTienLai': 2000,
        'LaiThu': 2000,
        'SoCoNo': 60000,
        'GhiChu': 'Thu tiền thử',
        'NguoiTao': 'Lan Anh',
      },
    );
    expect(order.title, 'PHIẾU THU NỢ');
    expect(order.collected, 42000);
    expect(order.remaining, 60000);
    expect(order.collector, 'Lan Anh');
    expect(order.fileName, 'phieu-thu-no-9.pdf');

    final pawn = CollectionReceiptData.pawn(
      details: PawnDetails(
        contract: const {
          'IdCamDo': 7,
          'SoTienVay': 5000000,
          'TaiSanTheChap': 'Xe Wave',
        },
        customer: const {'TenKhachHang': 'Khách cầm'},
        payments: [
          {
            '_id': 'pawn-payment-a',
            'IdTraNoCamDo': 10,
            'NgayTra': DateTime.utc(2026, 12, 31),
            'TienGoc': 1000000,
            'LaiThu': 150000,
            'SoTienLai': 100000,
          },
        ],
      ),
      payment: {
        '_id': 'pawn-payment-a',
        'IdTraNoCamDo': 10,
        'NgayTra': DateTime.utc(2026, 12, 31),
        'TienGoc': 1000000,
        'LaiThu': 150000,
        'SoTienLai': 100000,
      },
    );
    expect(pawn.interest, 150000);
    expect(pawn.collectedInterest, 100000);
    expect(pawn.collected, 1100000);
    expect(pawn.remaining, 4000000);

    final opening = CollectionReceiptData.opening(
      details: const OpeningDebtDetails(
        {'Id': 17, 'GhiChu': 'Mua xe'},
        {'TenKhachHang': 'Khách nợ cũ', 'DiaChiChiTiet': 'Văn Yên'},
        [],
      ),
      payment: {
        'Id': 1,
        'NgayTra': DateTime.utc(2026, 12, 30),
        'SoTienTra': 100000,
        'TienLai': 10000,
        'LaiThu': 5000,
        'ConNo': 700000,
      },
    );
    expect(opening.title, 'PHIẾU THU NỢ CŨ');
    expect(opening.address, 'Văn Yên');
    expect(opening.collected, 105000);
  });

  test('Collection receipt PDFs are generated for each payment kind', () async {
    final order = CollectionReceiptData.order(
      orderId: 42,
      order: const OrderDetails(
        header: {'IdHoaDon': 42},
        customer: {'TenKhachHang': 'Nguyễn Văn Bình'},
        lines: [],
        debts: [],
        payments: [],
      ),
      payment: {
        'IdTraNo': 9,
        'NgayTra': DateTime.utc(2026, 12, 31),
        'SotienTra': 40000,
        'LaiThu': 2000,
        'SoCoNo': 60000,
      },
    );
    final bytes = await CollectionReceiptPdf.build(order);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(order.customerName, 'Nguyễn Văn Bình');
  });

  testWidgets('Saved collection receipt opens a printable preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final data = CollectionReceiptData.order(
      orderId: 42,
      order: const OrderDetails(
        header: {'IdHoaDon': 42},
        customer: {'TenKhachHang': 'Nguyễn Văn Bình'},
        lines: [],
        debts: [],
        payments: [],
      ),
      payment: {
        'IdTraNo': 9,
        'NgayTra': DateTime.utc(2026, 12, 31),
        'SotienTra': 40000,
        'LaiThu': 0,
        'SoCoNo': 60000,
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => CollectionReceiptPreviewPopup(
                data: data,
                buildPdf: (_) async => Uint8List.fromList('%PDF-1.4'.codeUnits),
              ),
            ),
            child: const Text('Mở phiếu'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở phiếu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('PHIẾU THU NỢ #9'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('print-collection-receipt')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('PHIẾU THU NỢ #9'), findsNothing);
  });
}
