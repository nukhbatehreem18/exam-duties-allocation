import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/core/app_prefs.dart';
import 'package:exam_duties_allocation/data/exam_serialization.dart';
import 'package:exam_duties_allocation/data/roster_repository.dart';
import 'package:exam_duties_allocation/data/roster_serialization.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/notifications/notification_controller.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';

/// A fake database that delivers the roster of one staff member.
class FakeRosterRepository implements RosterRepository {
  final staffUpdates = StreamController<List<RosterVersion>>.broadcast();

  @override
  Stream<List<RosterVersion>> watchVersions() => const Stream.empty();

  @override
  Stream<List<RosterVersion>> watchStaffRosters(String staffId) =>
      staffUpdates.stream;

  @override
  Future<void> publish(RosterVersion version) async {}
}

void main() {
  ExamSession exam(String id) => ExamSession(
        id: id,
        course: 'Course $id',
        room: 'R-$id',
        start: DateTime(2026, 12, 14, 9),
        end: DateTime(2026, 12, 14, 11),
        requiredInvigilators: 1,
      );

  /// Sara's roster in version [number]: she keeps getting one more exam.
  /// [base] is the day the versions were published.
  RosterVersion version(int number, List<String> examIds, {DateTime? base}) {
    final published = (base ?? DateTime.utc(2026, 12, 2, 10))
        .add(Duration(hours: number))
        .millisecondsSinceEpoch;
    return staffRosterFromMap({
      'staffId': 's2',
      'version': number,
      'publishedBy': 'Coordinator',
      'publishedAt': published,
      'exams': [
        for (final id in examIds) {'id': id, ...examToMap(exam(id))},
      ],
    })!;
  }

  /// One "opening of the app": a new container that shares the stored values.
  ProviderContainer open(FakeRosterRepository repo, AppPrefs prefs) {
    final c = ProviderContainer(
      overrides: [
        rosterRepositoryProvider.overrideWithValue(repo),
        appPrefsProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(c.dispose);
    addTearDown(repo.staffUpdates.close);
    c.read(authProvider.notifier).login('sara@bahria.edu.pk', '123456');
    c.read(rosterProvider);
    return c;
  }

  test('a read mark survives closing and opening the app', () async {
    final prefs = MemoryPrefs();

    final repo1 = FakeRosterRepository();
    final first = open(repo1, prefs);
    repo1.staffUpdates.add([version(1, ['a']), version(2, ['a', 'b'])]);
    await pumpEventQueue();
    expect(first.read(unreadCountProvider), 2);

    first.read(seenProvider.notifier).markSeen('s2', 2);
    expect(first.read(unreadCountProvider), 0);

    // The app is closed and opened again.
    final repo2 = FakeRosterRepository();
    final second = open(repo2, prefs);
    repo2.staffUpdates.add([version(1, ['a']), version(2, ['a', 'b'])]);
    await pumpEventQueue();

    expect(second.read(unreadCountProvider), 0);
    expect(second.read(unreadVersionsProvider), isEmpty);
  });

  test('a version published after the restart is unread', () async {
    final prefs = MemoryPrefs();
    final repo1 = FakeRosterRepository();
    final first = open(repo1, prefs);
    repo1.staffUpdates.add([version(1, ['a']), version(2, ['a', 'b'])]);
    await pumpEventQueue();
    first.read(seenProvider.notifier).markSeen('s2', 2);

    final repo2 = FakeRosterRepository();
    final second = open(repo2, prefs);
    repo2.staffUpdates.add([
      version(1, ['a']),
      version(2, ['a', 'b']),
      version(3, ['a', 'b', 'c']),
    ]);
    await pumpEventQueue();

    expect(second.read(unreadVersionsProvider), {3});
  });

  test('after the database was emptied, new versions are unread again',
      () async {
    final prefs = MemoryPrefs();
    final repo1 = FakeRosterRepository();
    final first = open(repo1, prefs);
    repo1.staffUpdates.add([version(1, ['a']), version(2, ['a', 'b'])]);
    await pumpEventQueue();
    first.read(seenProvider.notifier).markSeen('s2', 2);

    // The numbers start from 1 again, but a week later.
    final later = DateTime.utc(2026, 12, 9, 10);
    final repo2 = FakeRosterRepository();
    final second = open(repo2, prefs);
    repo2.staffUpdates.add([
      version(1, ['a'], base: later),
      version(2, ['a', 'b'], base: later),
    ]);
    await pumpEventQueue();

    expect(second.read(unreadVersionsProvider), {1, 2});
  });

  test('the saved mark never moves backwards', () async {
    final prefs = MemoryPrefs();
    final repo1 = FakeRosterRepository();
    final first = open(repo1, prefs);
    repo1.staffUpdates.add([version(1, ['a']), version(2, ['a', 'b'])]);
    await pumpEventQueue();

    first.read(seenProvider.notifier).markSeen('s2', 2);
    first.read(seenProvider.notifier).markSeen('s2', 1);

    final repo2 = FakeRosterRepository();
    final second = open(repo2, prefs);
    repo2.staffUpdates.add([version(1, ['a']), version(2, ['a', 'b'])]);
    await pumpEventQueue();

    expect(second.read(unreadCountProvider), 0);
  });
}