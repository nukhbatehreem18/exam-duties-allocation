import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/time_utils.dart';
import '../models/roster_version.dart';
import 'roster_report.dart';
import 'my_duties.dart';
/// "1 duty" or "2 duties".
String dutyCountText(int count) => count == 1 ? '1 duty' : '$count duties';

/// Column titles of a duty sheet table. The column that the section title
/// already shows (staff, date or room) is left out.
List<String> sheetHeaders(ReportView view) {
  switch (view) {
    case ReportView.staff:
      return ['Course', 'Room', 'Date', 'Time'];
    case ReportView.date:
      return ['Course', 'Room', 'Time', 'Staff'];
    case ReportView.room:
      return ['Course', 'Date', 'Time', 'Staff'];
  }
}

/// The cells of one table row. Same order as [sheetHeaders].
List<String> sheetCells(ReportView view, ReportEntry e) {
  final date = DateFormat('EEE, d MMM yyyy').format(e.exam.start);
  final timeFmt = DateFormat('h:mm a');
  final time =
      '${timeFmt.format(e.exam.start)} - ${timeFmt.format(e.exam.end)}';

  switch (view) {
    case ReportView.staff:
      return [e.exam.course, e.exam.room, date, time];
    case ReportView.date:
      return [e.exam.course, e.exam.room, time, e.staffName];
    case ReportView.room:
      return [e.exam.course, date, time, e.staffName];
  }
}

/// For example "duty_sheet_v3_by_staff.pdf".
String dutySheetFileName(RosterVersion version, ReportView view) {
  return 'duty_sheet_v${version.number}_by_${view.name}.pdf';
}

String _viewTitle(ReportView view) {
  switch (view) {
    case ReportView.staff:
      return 'By staff';
    case ReportView.date:
      return 'By date';
    case ReportView.room:
      return 'By room';
  }
}

pw.TableRow _row(List<String> cells, {bool header = false}) {
  return pw.TableRow(
    decoration: header ? const pw.BoxDecoration(color: PdfColors.grey300) : null,
    children: [
      for (final cell in cells)
        pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text(
            cell,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
    ],
  );
}

List<pw.Widget> _section(
    ReportSection section, ReportView view, List<String> headers) {
  return [
    pw.Text(
      section.title,
      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
    ),
    pw.Text(
      '${dutyCountText(section.entries.length)}, '
      '${formatMinutes(section.totalMinutes)}',
      style: pw.TextStyle(fontSize: 9),
    ),
    pw.SizedBox(height: 4),
    if (section.entries.isEmpty)
      pw.Text('No duties', style: pw.TextStyle(fontSize: 10))
    else
      pw.Table(
        border: pw.TableBorder.all(),
        children: [
          _row(headers, header: true),
          for (final e in section.entries) _row(sheetCells(view, e)),
        ],
      ),
    pw.SizedBox(height: 14),
  ];
}

/// Builds the printable duty sheet (FR-11) of one published roster version.
/// It uses the same report data as the Reports screen.
Future<Uint8List> buildDutySheetPdf({
  required RosterVersion version,
  required ReportView view,
}) async {
  final sections = buildReport(version, view);
  final headers = sheetHeaders(view);
  final published =
      DateFormat('d MMM yyyy, h:mm a').format(toKarachi(version.publishedAt));

  final doc = pw.Document(title: 'Duty sheet, version ${version.number}');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${context.pageNumber} of ${context.pagesCount}',
          style: pw.TextStyle(fontSize: 9),
        ),
      ),
      build: (context) => [
        pw.Text(
          'Exam Duties Allocation: Duty Sheet',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Roster version ${version.number} | ${_viewTitle(view)} | '
          'published $published by ${version.publishedBy}',
          style: pw.TextStyle(fontSize: 10),
        ),
        if (version.vacancyCount > 0)
          pw.Text(
            '${version.vacancyCount} vacancies in this version',
            style: pw.TextStyle(fontSize: 10),
          ),
        pw.SizedBox(height: 12),
        if (sections.isEmpty) pw.Text('Nothing to show.'),
        for (final s in sections) ..._section(s, view, headers),
      ],
    ),
  );

  return doc.save();
}

/// For example "my_duty_sheet_sara_ahmed_v3.pdf".
String staffDutySheetFileName(RosterVersion version, String staffName) {
  final cleaned = staffName
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final who = cleaned.isEmpty ? 'staff' : cleaned;
  return 'my_duty_sheet_${who}_v${version.number}.pdf';
}

/// The duty sheet of ONE staff member: only their own duties in [version].
Future<Uint8List> buildStaffDutySheetPdf({
  required RosterVersion version,
  required String staffId,
  required String staffName,
}) async {
  final exams = examsForStaff(version, staffId);
  final total = exams.fold<int>(0, (sum, e) => sum + e.durationMinutes);
  final published =
      DateFormat('d MMM yyyy, h:mm a').format(toKarachi(version.publishedAt));
  final dateFmt = DateFormat('EEE, d MMM yyyy');
  final timeFmt = DateFormat('h:mm a');

  final doc = pw.Document(title: 'Duty sheet of $staffName');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${context.pageNumber} of ${context.pagesCount}',
          style: pw.TextStyle(fontSize: 9),
        ),
      ),
      build: (context) => [
        pw.Text(
          'Exam Duties Allocation: My Duty Sheet',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Roster version ${version.number} | published $published',
          style: pw.TextStyle(fontSize: 10),
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          staffName,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          '${dutyCountText(exams.length)}, ${formatMinutes(total)}',
          style: pw.TextStyle(fontSize: 9),
        ),
        pw.SizedBox(height: 6),
        if (exams.isEmpty)
          pw.Text(
            'You have no duties in this roster.',
            style: pw.TextStyle(fontSize: 10),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(),
            children: [
              _row(['Course', 'Room', 'Date', 'Time'], header: true),
              for (final e in exams)
                _row([
                  e.course,
                  e.room,
                  dateFmt.format(e.start),
                  '${timeFmt.format(e.start)} - ${timeFmt.format(e.end)}',
                ]),
            ],
          ),
      ],
    ),
  );

  return doc.save();
}