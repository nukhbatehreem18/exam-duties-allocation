import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/exam_serialization.dart';
import 'package:exam_duties_allocation/data/roster_repository.dart';
import 'package:exam_duties_allocation/data/roster_serialization.dart';
import 'package:exam_duties_allocation/data/staff_repository.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/notifications/notification_controller.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';

/// A fake database that remembers what the app published.
class FakeRosterRepository implements RosterRepository {
  final versionUpdates = StreamController<List<RosterVersion>>.broadcast();
  final staffUpdates = StreamController<List<RosterVersion>>.broadcast();
  final published = <RosterVersion>[];
  final staffWatched = <String>[];
  int versionWatchCount = 0;
  bool failWrites = false;

  @override
  Stream<List<RosterVersion>> watchVersions() {
    versionWatchCount++;
    return versionUpdates.stream;
  }

  @override
  Stream<List<RosterVersion>> watchStaffRosters(String staffId) {
    staffWatched.add(staffId);
    return staffUpdates.stream;
  }

  @override
  Future<void> publish(RosterVersion version) async {
    if (failWrites) throw Exception('permission denied');
    published.add(version);
  }
}

void main() {
  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  ExamSession exam(String id) => ExamSession(
        id: id,
        course: 'Course $id',
        room: 'R-$id',
        start: DateTime(2026, 12, 14, 9),
        end: DateTime(2026, 12, 14, 11),
        requiredInvigilators: 1,
      );

  DateTime timeOf(int number) =>
      DateTime.utc(2026, 12, 2, 10).add(Duration(hours: number));

  /// A full version without any duties (as the coordinator reads it).
  RosterVersion fullVersion(int number) => RosterVersion(
        number: number,
        duties: const [],
        staff: const [],
        exams: const [],
        vacancyCount: 0,
        publishedBy: 'Coordinator',
        publishedAt: timeOf(number),
        changes: const ['Initial publication: 0 duties, 0 vacancies'],
      );

  /// A version as Sara (s2) reads it: only her own exams.
  RosterVersion personVersion(int number, List<String> examIds) =>
      staffRosterFromMap({
        'staffId': 's2',
        'version': number,
        'publishedBy': 'Coordinator',
        'publishedAt': timeOf(number).millisecondsSinceEpoch,
        'exams': [
          for (final id in examIds) {'id': id, ...examToMap(exam(id))},
        ],
      })!;

  ProviderContainer make(FakeRosterRepository repo) {
    final c = ProviderContainer(
      overrides: [rosterRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    addTearDown(repo.versionUpdates.close);
    addTearDown(repo.staffUpdates.close);
    return c;
  }

  void loginCoordinator(ProviderContainer c) =>
      c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');

  void loginSara(ProviderContainer c) =>
      c.read(authProvider.notifier).login('sara@bahria.edu.pk', '123456');

  /// Ali and Sara are available, and the allocation has been run.
  void prepareAllocation(ProviderContainer c) {
    final staff = c.read(staffProvider.notifier);
    staff.addSlot('s1', wholeDay());
    staff.addSlot('s2', wholeDay());
    c.read(allocationProvider.notifier).run();
  }

  test('without a database nothing is read and the list starts empty', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    loginCoordinator(c);

    expect(c.read(rosterProvider), isEmpty);
  });

  test('a coordinator receives all the versions of the database', () async {
    final repo = FakeRosterRepository();
    final c = make(repo);
    loginCoordinator(c);

    expect(c.read(rosterProvider), isEmpty); // nothing has arrived yet
    expect(repo.versionWatchCount, 1);
    expect(repo.staffWatched, isEmpty);

    repo.versionUpdates.add([fullVersion(1), fullVersion(2)]);
    await pumpEventQueue();

    expect(c.read(rosterProvider).map((v) => v.number), [1, 2]);
  });

  test('a staff user reads only their own documents', () async {
    final repo = FakeRosterRepository();
    final c = make(repo);
    loginSara(c);

    c.read(rosterProvider);
    expect(repo.staffWatched, ['s2']);
    expect(repo.versionWatchCount, 0);

    repo.staffUpdates.add([personVersion(1, ['e1'])]);
    await pumpEventQueue();

    expect(c.read(rosterProvider).length, 1);
  });

  test('nobody logged in means nothing is read', () {
    final repo = FakeRosterRepository();
    final c = make(repo);

    expect(c.read(rosterProvider), isEmpty);
    expect(repo.versionWatchCount, 0);
    expect(repo.staffWatched, isEmpty);
  });

  test('signing out removes the versions from memory', () async {
    final repo = FakeRosterRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(rosterProvider);
    repo.versionUpdates.add([fullVersion(1)]);
    await pumpEventQueue();
    expect(c.read(rosterProvider), isNotEmpty);

    await c.read(authProvider.notifier).logout();

    expect(c.read(rosterProvider), isEmpty);
  });

  test('publishing is refused until the roster has been loaded', () async {
    final repo = FakeRosterRepository();
    final c = make(repo);
    loginCoordinator(c);
    prepareAllocation(c);
    c.read(rosterProvider); // starts reading

    expect(
      c.read(rosterProvider.notifier).publish(),
      'The roster is still loading. Please try again in a moment.',
    );

    repo.versionUpdates.add(const []); // the database says: no versions yet
    await pumpEventQueue();

    expect(c.read(rosterProvider.notifier).publish(), isNull);
    await pumpEventQueue();

    expect(repo.published.single.number, 1);
    expect(c.read(rosterProvider).length, 1);
  });

  test('a new version continues the numbers of the database', () async {
    final repo = FakeRosterRepository();
    final c = make(repo);
    loginCoordinator(c);
    prepareAllocation(c);
    c.read(rosterProvider);
    repo.versionUpdates.add([fullVersion(1)]);
    await pumpEventQueue();

    final error = c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    expect(error, isNull);
    expect(repo.published.single.number, 2);
    expect(c.read(rosterProvider).map((v) => v.number), [1, 2]);
  });

  test('a failed save is reported to the user', () async {
    final repo = FakeRosterRepository()..failWrites = true;
    final c = make(repo);
    loginCoordinator(c);
    prepareAllocation(c);
    c.read(rosterProvider);
    repo.versionUpdates.add(const []);
    await pumpEventQueue();

    c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    expect(c.read(syncErrorProvider), contains('roster'));

    c.read(syncErrorProvider.notifier).clear();
    expect(c.read(syncErrorProvider), isNull);
  });

  test('a database update that brings nothing new keeps the same list',
      () async {
    final repo = FakeRosterRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(rosterProvider);
    repo.versionUpdates.add([fullVersion(1)]);
    await pumpEventQueue();
    final before = c.read(rosterProvider);

    repo.versionUpdates.add([fullVersion(1)]);
    await pumpEventQueue();

    expect(identical(c.read(rosterProvider), before), true);
  });

  test('a new publication reaches the staff member live as a notification',
      () async {
    final repo = FakeRosterRepository();
    final c = make(repo);
    loginSara(c);
    c.read(rosterProvider);

    repo.staffUpdates.add([personVersion(1, ['e1'])]);
    await pumpEventQueue();
    expect(c.read(unreadCountProvider), 1);

    // The coordinator publishes version 2 while Sara has the app open.
    repo.staffUpdates.add([
      personVersion(1, ['e1']),
      personVersion(2, ['e1', 'e2']),
    ]);
    await pumpEventQueue();
    expect(c.read(unreadCountProvider), 2);

    c.read(seenProvider.notifier).markSeen('s2', 1);
    expect(c.read(unreadCountProvider), 1);
  });
}