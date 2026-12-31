import '../goods_receipt/goods_receipt_models.dart';

class DuplicateVehicleMatch {
  const DuplicateVehicleMatch({
    required this.frameNumber,
    required this.engineNumber,
    this.vehicleId,
  });
  final String frameNumber, engineNumber;
  final int? vehicleId;
}

abstract class ReceiptRepository {
  Future<List<DuplicateVehicleMatch>> findDuplicateIdentities({
    required Iterable<String> frames,
    required Iterable<String> engines,
  });
  Future<void> save(ReceiptPreview receipt, String requestId);
  Future<void> close();
}
