import '../finance/opening_debt.dart';
import '../orders/order_details.dart';
import '../pawn/pawn_models.dart';

enum CollectionReceiptKind { orderDebt, openingDebt, pawn }

/// Frozen collection receipt used for preview and printing after a payment is saved.
class CollectionReceiptData {
  const CollectionReceiptData({
    required this.kind,
    required this.receiptId,
    required this.parentId,
    required this.date,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.principal,
    required this.interest,
    required this.collectedInterest,
    required this.remaining,
    this.notes = '',
    this.asset = '',
    this.nextAppointment,
    this.collector = '',
  });

  final CollectionReceiptKind kind;
  final int receiptId, parentId;
  final DateTime date;
  final String customerName, phone, address, notes, asset, collector;
  final num principal, interest, collectedInterest, remaining;
  final DateTime? nextAppointment;

  num get collected => principal + collectedInterest;

  String get title => switch (kind) {
    CollectionReceiptKind.orderDebt => 'PHIẾU THU NỢ',
    CollectionReceiptKind.openingDebt => 'PHIẾU THU NỢ CŨ',
    CollectionReceiptKind.pawn => 'PHIẾU THU CẦM ĐỒ',
  };

  String get parentLabel => switch (kind) {
    CollectionReceiptKind.orderDebt => 'Đơn hàng',
    CollectionReceiptKind.openingDebt => 'Nợ cũ',
    CollectionReceiptKind.pawn => 'Phiếu cầm đồ',
  };

  String get principalLabel => switch (kind) {
    CollectionReceiptKind.pawn => 'Tiền gốc',
    _ => 'Tiền trả nợ',
  };

  String get remainingLabel => switch (kind) {
    CollectionReceiptKind.pawn => 'Gốc còn lại',
    _ => 'Còn nợ',
  };

  String get fileName => switch (kind) {
    CollectionReceiptKind.orderDebt => 'phieu-thu-no-$receiptId.pdf',
    CollectionReceiptKind.openingDebt => 'phieu-thu-no-cu-$receiptId.pdf',
    CollectionReceiptKind.pawn => 'phieu-thu-cam-do-$receiptId.pdf',
  };

  String get popupTitle => '$title #$receiptId';

  factory CollectionReceiptData.order({
    required int orderId,
    required OrderDetails order,
    required Map<String, dynamic> payment,
  }) {
    final customer = order.customer;
    return CollectionReceiptData(
      kind: CollectionReceiptKind.orderDebt,
      receiptId: _id(payment['IdTraNo']),
      parentId: orderId,
      date: _date(payment['NgayTra']),
      customerName: _text(customer?['TenKhachHang']),
      phone: _text(customer?['SoDienThoai']),
      address: _address(customer),
      principal: _money(payment['SotienTra']),
      interest: _money(payment['SoTienLai'] ?? payment['LaiThu']),
      collectedInterest: _money(payment['LaiThu']),
      remaining: _money(payment['SoCoNo'] ?? order.due),
      notes: _text(payment['GhiChu']),
      nextAppointment: payment['NgayHenSauTra'] is DateTime
          ? payment['NgayHenSauTra'] as DateTime
          : null,
      collector: _collector(payment),
    );
  }

  factory CollectionReceiptData.opening({
    required OpeningDebtDetails details,
    required Map<String, dynamic> payment,
  }) {
    final customer = details.customer;
    return CollectionReceiptData(
      kind: CollectionReceiptKind.openingDebt,
      receiptId: _id(payment['Id']),
      parentId: _id(details.debt['Id']),
      date: _date(payment['NgayTra']),
      customerName: _text(customer?['TenKhachHang']),
      phone: _text(customer?['SoDienThoai']),
      address: _address(customer),
      principal: _money(payment['SoTienTra']),
      interest: _money(payment['TienLai']),
      collectedInterest: _money(payment['LaiThu']),
      remaining: _money(payment['ConNo'] ?? details.remaining),
      notes: _text(details.debt['GhiChu']),
      collector: _collector(payment),
    );
  }

  factory CollectionReceiptData.pawn({
    required PawnDetails details,
    required Map<String, dynamic> payment,
  }) {
    final customer = details.customer;
    final contract = details.contract;
    return CollectionReceiptData(
      kind: CollectionReceiptKind.pawn,
      receiptId: _id(payment['IdTraNoCamDo']),
      parentId: _id(contract['IdCamDo']),
      date: _date(payment['NgayTra']),
      customerName: _text(
        customer?['TenKhachHang'] ?? contract['TenKhachHang'],
      ),
      phone: _text(customer?['SoDienThoai'] ?? contract['SoDienThoai']),
      address: _address(customer),
      principal: _money(payment['TienGoc']),
      // TraNoCamDo stores calculated interest in LaiThu and collected interest
      // in SoTienLai.
      interest: _money(payment['LaiThu']),
      collectedInterest: _money(payment['SoTienLai']),
      remaining: _pawnRemaining(details, payment),
      asset: _text(contract['TaiSanTheChap']),
      nextAppointment: payment['NgayHen'] is DateTime
          ? payment['NgayHen'] as DateTime
          : null,
      collector: _collector(payment),
    );
  }

  static Map<String, dynamic>? findPayment(
    List<Map<String, dynamic>> payments,
    String id,
  ) {
    for (final payment in payments) {
      if ('${payment['_id']}' == id) return payment;
    }
    return null;
  }

  static num _pawnRemaining(PawnDetails details, Map<String, dynamic> payment) {
    final loan = details.contract['SoTienVay'];
    if (loan is! num || !loan.isFinite) return 0;
    var paid = 0.0;
    for (final row in details.payments) {
      if (!_paidByReceipt(row, payment)) continue;
      final amount = row['TienGoc'];
      if (amount is num && amount.isFinite) paid += amount.toDouble();
    }
    final remaining = loan - paid;
    return remaining < 0 ? 0 : remaining;
  }

  static bool _paidByReceipt(
    Map<String, dynamic> row,
    Map<String, dynamic> payment,
  ) {
    if (identical(row, payment) || '${row['_id']}' == '${payment['_id']}') {
      return true;
    }
    final rowDate = row['NgayTra'], paidOn = payment['NgayTra'];
    if (rowDate is! DateTime || paidOn is! DateTime) return false;
    if (rowDate.isBefore(paidOn)) return true;
    if (!rowDate.isAtSameMomentAs(paidOn)) return false;
    final rowId = row['IdTraNoCamDo'], paidId = payment['IdTraNoCamDo'];
    return rowId is num && paidId is num && rowId <= paidId;
  }
}

int _id(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

num _money(dynamic value) =>
    value is num && value.isFinite && value >= 0 ? value : 0;

DateTime _date(dynamic value) => value is DateTime ? value : DateTime.now();

String _text(dynamic value) => value == null ? '' : '$value'.trim();

String _address(Map<String, dynamic>? customer) {
  final display = _text(customer?['DiaChiHienThi']);
  if (display.isNotEmpty) return display;
  final detail = _text(customer?['DiaChiChiTiet']);
  if (detail.isNotEmpty) return detail;
  return _text(customer?['DiaChi']);
}

String _collector(Map<String, dynamic> payment) {
  final saved = _text(payment['NguoiTao']);
  if (saved.isNotEmpty) return saved;
  return _text(payment['NguoiCapNhat']);
}
