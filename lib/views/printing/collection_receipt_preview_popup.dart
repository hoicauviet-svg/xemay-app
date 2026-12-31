import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../../models/printing/collection_receipt_data.dart';
import '../../services/collection_receipt_pdf.dart';
import '../widgets/form_popup.dart';

Future<void> showCollectionReceipt(
  BuildContext context,
  CollectionReceiptData data,
) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => CollectionReceiptPreviewPopup(data: data),
);

class CollectionReceiptPreviewPopup extends StatefulWidget {
  const CollectionReceiptPreviewPopup({
    super.key,
    required this.data,
    this.buildPdf,
    this.printDocument,
  });
  final CollectionReceiptData data;
  final Future<Uint8List> Function(CollectionReceiptData)? buildPdf;
  final Future<void> Function(Uint8List bytes, String name)? printDocument;

  @override
  State<CollectionReceiptPreviewPopup> createState() =>
      _CollectionReceiptPreviewPopupState();
}

class _CollectionReceiptPreviewPopupState
    extends State<CollectionReceiptPreviewPopup> {
  late Future<Uint8List> _document;
  bool _printing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _document = _build();
  }

  Future<Uint8List> _build() =>
      (widget.buildPdf ?? CollectionReceiptPdf.build)(widget.data);

  Future<void> _print() async {
    if (_printing) return;
    setState(() {
      _printing = true;
      _error = null;
    });
    try {
      final bytes = await _document;
      await (widget.printDocument ?? _systemPrint)(bytes, widget.data.fileName);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Không in được phiếu thu. Kiểm tra máy in và thử lại. Phiếu #${widget.data.receiptId} đã được lưu.';
        });
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _systemPrint(Uint8List bytes, String name) => Printing.layoutPdf(
    onLayout: (_) async => bytes,
    name: name,
    format: PdfPageFormat.a4,
    dynamicLayout: false,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_printing,
    child: FormPopup(
      title: widget.data.popupTitle,
      canClose: !_printing,
      child: Stack(
        children: [
          Column(
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: FutureBuilder<Uint8List>(
                  future: _document,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Không tạo được bản xem trước.'),
                            TextButton(
                              onPressed: () => setState(() {
                                _error = null;
                                _document = _build();
                              }),
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return PdfPreview(
                      key: const ValueKey('print-collection-receipt-preview'),
                      build: (_) async => snapshot.data!,
                      initialPageFormat: PdfPageFormat.a4,
                      useActions: false,
                      canChangeOrientation: false,
                      canChangePageFormat: false,
                      canDebug: false,
                      allowSharing: false,
                      allowPrinting: false,
                      onError: (_, _) => const Center(
                        child: Text(
                          'Không hiển thị được bản xem trước. Vui lòng thử mở lại.',
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              key: const ValueKey('print-collection-receipt'),
              heroTag: 'print-collection-receipt',
              tooltip: _printing ? 'Đang in…' : 'In',
              onPressed: _printing ? null : _print,
              backgroundColor: const Color(0xFF176455),
              foregroundColor: Colors.white,
              child: _printing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.print_outlined),
            ),
          ),
        ],
      ),
    ),
  );
}
