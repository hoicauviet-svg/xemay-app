class CashCategory {
  const CashCategory(this.id, this.name, this.income);
  final String id, name;
  final bool income;

  /// Danh mục do ứng dụng tự sinh. Không cho chọn tay ở màn Thu chi:
  /// chi phí sản phẩm chỉ nhập từ màn Sản phẩm.
  static const automaticIds = {'product-cost'};
  bool get automatic => automaticIds.contains(id);

  static const productCostId = 'product-cost';
  static const productCostWithCodeName = 'Chi phí sản phẩm có mã';
  static const productCostWithoutCodeName = 'Chi phí sản phẩm không có mã';
  Map<String, dynamic> toFields() => {
    '_id': id,
    'TenDanhMuc': name,
    'ThuChi': income,
    'HoatDong': true,
  };
  static const defaults = [
    CashCategory(productCostId, 'Chi phí sản phẩm', false),
    CashCategory('customer-interest', 'Lãi khách hàng trả nợ', true),
    CashCategory('store-cost', 'Chi phí cửa hàng', false),
    CashCategory('utilities', 'Điện nước', false),
    CashCategory('salary', 'Lương nhân viên', false),
    CashCategory('transport', 'Vận chuyển', false),
    CashCategory('other-income', 'Thu khác', true),
    CashCategory('other-expense', 'Chi khác', false),
  ];
  static String nameFor(Map<String, dynamic> row) {
    // Chi phí sản phẩm tách rõ khoản gắn với sản phẩm và khoản nhập tay.
    if (row['IdDanhMuc'] == productCostId) {
      final code = row['IdSanPhamNguon'];
      return code == null || '$code'.trim().isEmpty
          ? productCostWithoutCodeName
          : productCostWithCodeName;
    }
    final explicit = row['TenDanhMuc'];
    if (explicit is String && explicit.isNotEmpty) return explicit;
    final reason = '${row['LyDo'] ?? ''}'.toLowerCase();
    if (row['ThuChi'] == true &&
        reason.contains('lãi') &&
        reason.contains('khách') &&
        !reason.contains('cầm') &&
        !reason.contains('vay vốn')) {
      return 'Lãi khách hàng trả nợ';
    }
    return row['ThuChi'] == true ? 'Thu khác' : 'Chi khác';
  }
}
