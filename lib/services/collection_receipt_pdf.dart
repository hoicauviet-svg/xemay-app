import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/printing/collection_receipt_data.dart';
import 'staff_actor.dart';

class CollectionReceiptPdf {
  static Future<Uint8List> build(CollectionReceiptData data) async {
    final regular = await rootBundle.load('assets/fonts/NotoSerif-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/NotoSerif-Bold.ttf');
    final theme = pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
    );
    final doc = pw.Document(title: data.popupTitle, theme: theme);
    String money(num value) =>
        '${NumberFormat('#,##0', 'vi_VN').format(value)} đ';
    String date(DateTime value) => DateFormat('dd/MM/yyyy').format(value);
    pw.Widget text(String value, {bool bold = false, double size = 10}) =>
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: size,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        );
    pw.Widget line(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: text('$label: $value'),
    );
    pw.Widget amount(String label, num value, {bool bold = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Row(
            children: [
              pw.Expanded(child: text(label, bold: bold)),
              text(money(value), bold: bold),
            ],
          ),
        );
    final collector = data.collector.isNotEmpty
        ? data.collector
        : StaffActor.displayName;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: theme,
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            text('${data.title} #${data.receiptId}', size: 8),
            text('Trang ${context.pageNumber}/${context.pagesCount}', size: 8),
          ],
        ),
        build: (_) => [
          text('CỬA HÀNG XE MÁY TOÀN HỢP', bold: true, size: 14),
          pw.SizedBox(height: 5),
          text('Số 008, Tổ 3, Khu phố II, TT Mậu A, Văn Yên, Yên Bái'),
          text('Điện thoại: 0216 3835 512 • 0912 506 369'),
          pw.Divider(height: 22),
          pw.Center(child: text(data.title, bold: true, size: 17)),
          pw.Center(child: text('Số phiếu: #${data.receiptId}', size: 9)),
          pw.SizedBox(height: 14),
          line('Ngày thu', date(data.date)),
          line(data.parentLabel, '#${data.parentId}'),
          line('Khách hàng', data.customerName),
          line('Điện thoại', data.phone),
          line('Địa chỉ', data.address),
          if (data.asset.isNotEmpty) line('Tài sản thế chấp', data.asset),
          pw.SizedBox(height: 12),
          amount(data.principalLabel, data.principal),
          amount('Tiền lãi', data.interest),
          amount('Lãi thực thu', data.collectedInterest),
          amount('Tổng tiền thu', data.collected, bold: true),
          amount(data.remainingLabel, data.remaining, bold: true),
          if (data.nextAppointment != null)
            line('Ngày hẹn tiếp theo', date(data.nextAppointment!)),
          if (data.notes.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10),
              child: text('Ghi chú: ${data.notes}'),
            ),
          pw.SizedBox(height: 28),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _signature(text, 'Người nộp tiền', data.customerName),
              _signature(text, 'Người thu tiền', collector),
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _signature(
    pw.Widget Function(String value, {bool bold, double size}) text,
    String role,
    String name,
  ) => pw.Column(
    children: [
      text(role, bold: true),
      pw.SizedBox(height: 72),
      text(name),
    ],
  );
}
