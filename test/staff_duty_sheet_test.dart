import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/domain/duty_sheet.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/auth/staff_home.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/duty.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';

void main() {
  ExamSession exam(String id, int sh, int eh) => ExamSession(
        id: id,
        course: 'Course $id',
        room: 'R-$id',
        start: DateTime(2026, 12, 14, sh),
        end: DateTime(2026, 12, 14, eh),
        requiredInvigilators: 1,
      );

  RosterVersion version(List<Duty> duties) => RosterVersion(
        number: 3,
        duties: duties,
        staff: const [],
        exams: [exam('a', 9, 11), exam('b', 11, 13)],
        vacancyCount: 0,
        publishedBy: 'Coordinator',
        publishedAt: DateTime.utc(2026, 12, 2, 10),
        changes: const [],
      );

  test('the file name has the person and the version', () {
    final v = version(const []);

    expect(staffDutySheetFileName(v, 'Sara Ahmed'),
        'my_duty_sheet_sara_ahmed_v3.pdf');
    expect(staffDutySheetFileName(v, 'Ali (Staff)'),
        'my_duty_sheet_ali_staff_v3.pdf');
    expect(staffDutySheetFileName(v, '  !!  '), 'my_duty_sheet_staff_v3.pdf');
  });

  test('a real PDF is created for a person with duties', () async {
    final v = version(const [
      Duty(staffId: 's2', examId: 'a'),
      Duty(staffId: 's2', examId: 'b'),
      Duty(staffId: 's1', examId: 'a'),
    ]);

    final bytes = await buildStaffDutySheetPdf(
      version: v,
      staffId: 's2',
      staffName: 'Sara Ahmed',
    );

    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('a person without duties still gets a valid PDF', () async {
    final bytes = await buildStaffDutySheetPdf(
      version: version(const [Duty(staffId: 's1', examId: 'a')]),
      staffId: 's9',
      staffName: 'Nobody',
    );

    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  Future<void> show(WidgetTester tester, ProviderContainer c) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: StaffHome()),
    ));
    await tester.pumpAndSettle();
  }

  VoidCallback? pressed(WidgetTester tester) => tester
      .widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.picture_as_pdf))
      .onPressed;

  testWidgets('the PDF button is disabled before any publication',
      (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(authProvider.notifier).login('sara@bahria.edu.pk', '123456');

    await show(tester, c);

    expect(pressed(tester), isNull);
  });

  testWidgets('the PDF button works once a roster is published',
      (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    final staff = c.read(staffProvider.notifier);
    staff.addSlot('s1', wholeDay());
    staff.addSlot('s2', wholeDay());
    final auth = c.read(authProvider.notifier);
    auth.login('coordinator@bahria.edu.pk', '123456');
    c.read(allocationProvider.notifier).run();
    expect(c.read(rosterProvider.notifier).publish(), isNull);
    auth.login('sara@bahria.edu.pk', '123456');

    await show(tester, c);

    expect(pressed(tester), isNotNull);
  });
}