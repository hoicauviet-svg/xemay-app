import 'package:flutter/foundation.dart';
import '../models/goods_receipt/goods_receipt_models.dart';
import '../models/inventory/inventory_models.dart';
import '../models/repositories/directory_repository.dart';

/// Manages receipt drafts and validation.
class GoodsReceiptController extends ChangeNotifier {
  GoodsReceiptController(
    this.type, {
    this.targetBatchId,
    this.existingDeclaredQuantity,
    this.existingEnteredQuantity,
    this.directoryRepository,
  }) {
    _single = [ReceiptLineDraft(_nextId++)];
    _batch = [ReceiptLineDraft(_nextId++)];
  }
  final ReceiptProductType type;
  final DirectoryRepository? directoryRepository;
  List<VehicleBrand> brands = [];
  bool brandsLoading = false, _disposed = false;
  String? brandsError;
  Future<void> loadBrands() async {
    if (!type.isVehicle ||
        directoryRepository == null ||
        brandsLoading ||
        _disposed) {
      return;
    }
    brandsLoading = true;
    brandsError = null;
    notifyListeners();
    try {
      final result = await directoryRepository!.vehicleBrands();
      if (_disposed) return;
      brands = result;
    } catch (_) {
      if (_disposed) return;
      brandsError = 'Chưa tải được hãng xe. Bấm thử lại.';
    }
    brandsLoading = false;
    notifyListeners();
  }

  void selectBrand(ReceiptLineDraft line, int? id) => updateLine(line, (d) {
    d.brandId = id;
    d.brandName = id == null ? '' : brands.firstWhere((b) => b.id == id).name;
  });
  static String? optionalMoneyError(String text) {
    if (text.trim().isEmpty) return null;
    final value = int.tryParse(text.trim());
    return RegExp(r'^\d+$').hasMatch(text.trim()) && value != null && value >= 0
        ? null
        : 'Nhập số tiền không âm hoặc để trống';
  }

  final int? targetBatchId;
  final int? existingDeclaredQuantity;
  final int? existingEnteredQuantity;
  int? _raisedDeclaredQuantity;
  ReceiptMode _mode = ReceiptMode.single;
  int _nextId = 1;
  late final List<ReceiptLineDraft> _single, _batch;
  DateTime date = DateTime.now();
  String partner = '', notes = '', carrier = '';
  String? _enteredPaidAmount;
  String get paidAmount => _enteredPaidAmount ?? '$total';
  set paidAmount(String value) => _enteredPaidAmount = value;
  String? carrierId;
  int get singlePaid => int.tryParse(paidAmount.trim()) ?? 0;
  int get singleRemaining => total - singlePaid;
  void setPaidAmount(String value) {
    paidAmount = value;
    notifyListeners();
  }

  void selectCarrier(String id, String name) {
    carrierId = id;
    carrier = name;
    notifyListeners();
  }

  void changeCarrier(String name) {
    carrierId = null;
    carrier = name;
    notifyListeners();
  }

  String? singlePaymentError(String? value) {
    final text = (value ?? '').trim();
    final amount = int.tryParse(text);
    if (!RegExp(r'^\d+$').hasMatch(text) || amount == null || amount < 0) {
      return 'Nhập số tiền không âm';
    }
    if (amount > total) return 'Số tiền đã trả không được vượt tổng tiền nhập';
    return null;
  }

  String? partnerId;
  final batch = BatchReceiptDraft();
  bool _batchConfirmed = false;
  bool get isBatchConfirmed => _batchConfirmed;
  bool get showProductForm => _mode == ReceiptMode.single || _batchConfirmed;
  int get batchQuantity => int.tryParse(batch.quantity) ?? 0;
  int get batchTotal => int.tryParse(batch.totalAmount) ?? 0;
  int get batchPaid => int.tryParse(batch.paidAmount) ?? 0;
  int get batchRemaining => batchTotal - batchPaid;
  bool get canAddLine => _mode == ReceiptMode.batch && _batchConfirmed;

  bool get tracksLotQuantity =>
      targetBatchId != null || _mode == ReceiptMode.batch;

  int get declaredLotQuantity {
    if (_raisedDeclaredQuantity != null) return _raisedDeclaredQuantity!;
    if (targetBatchId != null) return existingDeclaredQuantity ?? 0;
    return batchQuantity;
  }

  int get pendingLotQuantity {
    if (targetBatchId == null) return totalQuantity;
    return _single
        .where((line) => !_blankLine(line))
        .fold(0, (sum, line) => sum + quantityOf(line));
  }

  int get enteredLotQuantity {
    final already = targetBatchId != null ? (existingEnteredQuantity ?? 0) : 0;
    return already + pendingLotQuantity;
  }

  bool get quantityExceedsDeclared =>
      tracksLotQuantity &&
      hasDetailLines &&
      enteredLotQuantity > declaredLotQuantity;

  void acceptEnteredQuantity() {
    if (!quantityExceedsDeclared) return;
    _raisedDeclaredQuantity = enteredLotQuantity;
    if (targetBatchId == null && _mode == ReceiptMode.batch) {
      batch.quantity = '$_raisedDeclaredQuantity';
    }
    notifyListeners();
  }

  List<String> localDuplicateWarnings() {
    if (type != ReceiptProductType.newVehicle) return const [];
    final frames = <String>{}, engines = <String>{};
    final warnings = <String>[];
    for (final line in _detailLines) {
      final frame = line.frameNumber.trim().toUpperCase();
      final engine = line.engineNumber.trim().toUpperCase();
      if (frame.isNotEmpty && !frames.add(frame)) {
        warnings.add(
          'Số khung ${line.frameNumber.trim()} bị trùng trong phiếu nhập.',
        );
      }
      if (engine.isNotEmpty && !engines.add(engine)) {
        warnings.add(
          'Số máy ${line.engineNumber.trim()} bị trùng trong phiếu nhập.',
        );
      }
    }
    return warnings;
  }

  Iterable<String> get enteredFrames => type == ReceiptProductType.newVehicle
      ? _detailLines
            .map((line) => line.frameNumber.trim())
            .where((value) => value.isNotEmpty)
      : const [];

  Iterable<String> get enteredEngines => type == ReceiptProductType.newVehicle
      ? _detailLines
            .map((line) => line.engineNumber.trim())
            .where((value) => value.isNotEmpty)
      : const [];

  ReceiptMode get mode => _mode;
  List<ReceiptLineDraft> get lines =>
      List.unmodifiable(_mode == ReceiptMode.single ? _single : _batch);

  /// A lot row that the user never touched must not block saving the lot.
  /// Product details can be added later from the lot details screen.
  static bool _blankLine(ReceiptLineDraft line) =>
      line.name.trim().isEmpty &&
      line.quantity == '1' &&
      line.unitPrice.trim().isEmpty &&
      line.salePrice.trim().isEmpty &&
      line.productCode.trim().isEmpty &&
      line.frameNumber.trim().isEmpty &&
      line.engineNumber.trim().isEmpty &&
      line.plate.trim().isEmpty &&
      line.color.trim().isEmpty &&
      line.vehicleNotes.trim().isEmpty &&
      line.registrationFee.trim().isEmpty &&
      line.brandId == null &&
      line.costs.isEmpty;

  /// True when a lot row has not been touched yet.
  bool isBlankLine(ReceiptLineDraft line) => _blankLine(line);

  /// Rows that actually carry detail data. Blank lot rows are ignored so a
  /// header-only lot can be stored now and completed later.
  List<ReceiptLineDraft> get _detailLines => _mode == ReceiptMode.batch
      ? _batch.where((line) => !_blankLine(line)).toList(growable: false)
      : _single;
  bool get hasDetailLines => _detailLines.isNotEmpty;

  int quantityOf(ReceiptLineDraft line) =>
      type.isVehicle ? 1 : int.tryParse(line.quantity.trim()) ?? 0;
  int amountOf(ReceiptLineDraft line) =>
      quantityOf(line) * (int.tryParse(line.unitPrice.trim()) ?? 0);
  int get total => _detailLines.fold(0, (sum, line) => sum + amountOf(line));
  int get totalQuantity =>
      _detailLines.fold(0, (sum, line) => sum + quantityOf(line));

  void setMode(ReceiptMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
  }

  void setDate(DateTime value) {
    date = value;
    if (_mode == ReceiptMode.batch) _batchConfirmed = false;
    notifyListeners();
  }

  void updateLine(
    ReceiptLineDraft line,
    void Function(ReceiptLineDraft) update,
  ) {
    if (!showProductForm || !lines.contains(line)) return;
    update(line);
    notifyListeners();
  }

  void addLine() {
    if (!canAddLine) return;
    _batch.add(ReceiptLineDraft(_nextId++));
    notifyListeners();
  }

  void removeLine(ReceiptLineDraft line) {
    if (_mode != ReceiptMode.batch || !_batchConfirmed || _batch.length <= 1) {
      return;
    }
    _batch.remove(line);
    notifyListeners();
  }

  void updateBatch(void Function(BatchReceiptDraft) update) {
    update(batch);
    _batchConfirmed = false;
    notifyListeners();
  }

  void selectBatchPartner(String id, String name) => updateBatch((d) {
    d.partnerId = id;
    d.origin = name;
  });
  void selectBatchCarrier(String id, String name) => updateBatch((d) {
    d.carrierId = id;
    d.deliveredBy = name;
  });
  void changeBatchPartner(String name) => updateBatch((d) {
    d.partnerId = null;
    d.origin = name;
  });
  void changeBatchCarrier(String name) => updateBatch((d) {
    d.carrierId = null;
    d.deliveredBy = name;
  });
  void selectPartner(String id, String name) {
    partnerId = id;
    partner = name;
    notifyListeners();
  }

  void changePartner(String name) {
    partnerId = null;
    partner = name;
    notifyListeners();
  }

  String? validateBatch() {
    if (batchQuantity <= 0) return 'Số lượng lô phải lớn hơn 0.';
    final total = int.tryParse(batch.totalAmount);
    if (total == null || total < 0) return 'Vui lòng nhập tổng tiền lô hợp lệ.';
    if (batch.deliveredBy.trim().isEmpty || batch.carrierId == null) {
      return 'Vui lòng chọn vận chuyển từ danh mục hoặc bấm + để thêm.';
    }
    if (batch.origin.trim().isEmpty || batch.partnerId == null) {
      return 'Vui lòng chọn đối tác / nhà cung cấp từ danh mục hoặc bấm + để thêm.';
    }
    final paid = int.tryParse(batch.paidAmount);
    if (paid == null || paid < 0) return 'Số tiền đã trả không hợp lệ.';
    if (paid > total) return 'Số tiền đã trả không được lớn hơn tổng tiền lô.';
    return null;
  }

  String? confirmBatch() {
    final error = validateBatch();
    if (error != null) return error;
    _batchConfirmed = true;
    notifyListeners();
    return null;
  }

  void editBatch() {
    _batchConfirmed = false;
    notifyListeners();
  }

  BatchReceiptInfo get batchInfo => BatchReceiptInfo(
    quantity: batchQuantity,
    totalAmount: batchTotal,
    deliveredBy: batch.deliveredBy.trim(),
    origin: batch.origin.trim(),
    date: date,
    paidAmount: batchPaid,
    partnerId: batch.partnerId,
    carrierId: batch.carrierId,
  );

  String? validate() {
    if (_mode == ReceiptMode.single && targetBatchId == null) {
      if (carrier.trim().isNotEmpty && carrierId == null) {
        return 'Vui lòng chọn vận chuyển từ danh mục hoặc bấm + để thêm.';
      }
      final paymentError = singlePaymentError(paidAmount);
      if (paymentError != null) return paymentError;
    }

    if (_mode == ReceiptMode.single &&
        targetBatchId == null &&
        partner.trim().isNotEmpty &&
        partnerId == null) {
      return 'Vui lòng chọn đối tác / nhà cung cấp từ danh mục.';
    }
    if (_mode == ReceiptMode.batch) {
      final error = validateBatch();
      if (error != null) return error;
      if (!_batchConfirmed) {
        return 'Vui lòng hoàn tất thông tin lô trước khi thêm sản phẩm.';
      }
    }
    for (final line in _detailLines) {
      if (line.name.trim().isEmpty) {
        return 'Vui lòng nhập tên cho từng dòng hàng.';
      }
      for (final cost in line.costs) {
        if (cost.amount.trim().isEmpty ||
            optionalMoneyError(cost.amount) != null) {
          return 'Vui lòng nhập số tiền chi phí hợp lệ.';
        }
      }
      final price = int.tryParse(line.unitPrice.trim());
      if (price == null || price < 0) {
        return 'Giá nhập phải là số nguyên không âm.';
      }
      if (quantityOf(line) <= 0) return 'Số lượng phải lớn hơn 0.';
      if (optionalMoneyError(line.salePrice) != null) {
        return 'Giá bán không hợp lệ.';
      }
      if (type == ReceiptProductType.newVehicle &&
          optionalMoneyError(line.registrationFee) != null) {
        return 'Tiền đăng ký không hợp lệ.';
      }
      if (!type.isVehicle && line.unit.trim().isEmpty) {
        return 'Vui lòng nhập đơn vị tính.';
      }
    }
    return null;
  }

  /// Builds the receipt to persist. Passing [batchOnly] stores the lot header
  /// alone, without requiring the product details step to be confirmed.
  ReceiptPreview preview({bool batchOnly = false}) {
    final error = batchOnly ? validateBatch() : validate();
    if (error != null) throw StateError(error);
    final detailLines = batchOnly ? const <ReceiptLineDraft>[] : _detailLines;
    return ReceiptPreview(
      type: type,
      batchId: targetBatchId,
      paidAmount: mode == ReceiptMode.single && targetBatchId == null
          ? singlePaid
          : 0,
      carrier: mode == ReceiptMode.single && targetBatchId == null
          ? carrier.trim()
          : '',
      carrierId: mode == ReceiptMode.single && targetBatchId == null
          ? carrierId
          : null,
      partnerId: mode == ReceiptMode.batch ? batch.partnerId : partnerId,
      mode: mode,
      date: date,
      partner: mode == ReceiptMode.batch ? batch.origin.trim() : partner.trim(),
      batchInfo: mode == ReceiptMode.batch ? batchInfo : null,
      declaredQuantity: targetBatchId != null ? _raisedDeclaredQuantity : null,
      notes: notes.trim(),
      lines: [
        for (final line in detailLines)
          ReceiptLine(
            costs: List.unmodifiable(
              line.costs.map(
                (c) => ReceiptCost(
                  c.date,
                  int.parse(c.amount.trim()),
                  c.notes.trim(),
                ),
              ),
            ),
            name: line.name.trim(),
            quantity: quantityOf(line),
            unitPrice: int.parse(line.unitPrice.trim()),
            frameNumber: type == ReceiptProductType.newVehicle
                ? line.frameNumber.trim()
                : '',
            engineNumber: type == ReceiptProductType.newVehicle
                ? line.engineNumber.trim()
                : '',
            plate: line.plate.trim(),
            color: type.isVehicle ? line.color.trim() : '',
            brandId: type.isVehicle ? line.brandId : null,
            brandName: type.isVehicle ? line.brandName : '',
            salePrice: line.salePrice.trim().isEmpty
                ? null
                : int.parse(line.salePrice.trim()),
            registrationFee:
                type == ReceiptProductType.newVehicle &&
                    line.registrationFee.trim().isNotEmpty
                ? int.parse(line.registrationFee.trim())
                : null,
            vehicleNotes: type == ReceiptProductType.usedVehicle
                ? line.vehicleNotes.trim()
                : '',
            productCode: type.isVehicle ? '' : line.productCode.trim(),
            unit: type.isVehicle ? 'chiếc' : line.unit.trim(),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
