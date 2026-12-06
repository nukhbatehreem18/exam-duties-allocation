import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/exam_repository.dart';
import 'package:exam_duties_allocation/data/staff_repository.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/exams/exam_controller.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';

/// A fake database that remembers what the app saved and deleted.
class FakeExamRepository implements ExamRepository {
  final updates = StreamController<List<ExamSession>>.broadcast();
  final saved = <ExamSession>[];
  final deleted = <String>[];
  int watchCount = 0;
  bool failWrites = false;

  @override
  Stream<List<ExamSession>> watchAll() {
    watchCount++;
    return updates.stream;
  }

  @override
  Future<void> save(ExamSession exam) async {
    if (failWrites) throw Exception('permission denied');
    saved.add(exam);
  }

  @override
  Future<void> delete(String id) async {
    if (failWrites) throw Exception('permission denied');
    deleted.add(id);
  }
}

void main() {
  ExamSession exam(String id, String course) => ExamSession(
        id: id,
        course: course,
        room: 'R-$id',
        start: DateTime(2026, 12, 14, 9),
        end: DateTime(2026, 12, 14, 11),
        requiredInvigilators: 2,
      );

  ProviderContainer make(FakeExamRepository repo) {
    final c = ProviderContainer(
      overrides: [examRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    addTearDown(repo.updates.close);
    return c;
  }

  void loginCoordinator(ProviderContainer c) =>
      c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');

  test('without a database the sample exams are used (memory mode)', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    expect(c.read(examProvider).map((e) => e.id), ['e1', 'e2']);
  });

  test('a coordinator receives the exams of the database', () async {
    final repo = FakeExamRepository();
    final c = make(repo);
    loginCoordinator(c);

    expect(c.read(examProvider), isEmpty); // nothing has arrived yet
    expect(repo.watchCount, 1);

    repo.updates.add([exam('a', 'Course A'), exam('b', 'Course B')]);
    await pumpEventQueue();

    expect(c.read(examProvider).map((e) => e.id), ['a', 'b']);
  });

  test('a staff user does not read the exams', () async {
    final repo = FakeExamRepository();
    final c = make(repo);
    c.read(authProvider.notifier).login('staff@bahria.edu.pk', '123456');

    expect(c.read(examProvider), isEmpty);
    expect(repo.watchCount, 0);

    repo.updates.add([exam('a', 'Course A')]);
    await pumpEventQueue();
    expect(c.read(examProvider), isEmpty);
  });

  test('nobody logged in means no exams and no database reading', () {
    final repo = FakeExamRepository();
    final c = make(repo);

    expect(c.read(examProvider), isEmpty);
    expect(repo.watchCount, 0);
  });

  test('signing out removes the exams from memory', () async {
    final repo = FakeExamRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(examProvider);
    repo.updates.add([exam('a', 'Course A')]);
    await pumpEventQueue();
    expect(c.read(examProvider), isNotEmpty);

    await c.read(authProvider.notifier).logout();

    expect(c.read(examProvider), isEmpty);
  });

  test('adding an exam updates the list and saves it', () async {
    final repo = FakeExamRepository();
    final c = make(repo);
    loginCoordinator(c);

    c.read(examProvider.notifier).add(exam('n', 'New'));
    await pumpEventQueue();

    expect(c.read(examProvider).map((e) => e.id), ['n']);
    expect(repo.saved.single.id, 'n');
  });

  test('update and removal are saved to the database', () async {
    final repo = FakeExamRepository();
    final c = make(repo);
    loginCoordinator(c);
    final controller = c.read(examProvider.notifier);
    repo.updates.add([exam('a', 'Course A')]);
    await pumpEventQueue();

    controller.update(exam('a', 'Renamed'));
    await pumpEventQueue();
    expect(repo.saved.last.course, 'Renamed');
    expect(c.read(examProvider).single.course, 'Renamed');

    controller.remove('a');
    await pumpEventQueue();
    expect(repo.deleted, ['a']);
    expect(c.read(examProvider), isEmpty);
  });

  test('a failed save is reported to the user', () async {
    final repo = FakeExamRepository()..failWrites = true;
    final c = make(repo);
    loginCoordinator(c);
    c.read(examProvider);

    c.read(examProvider.notifier).add(exam('n', 'New'));
    await pumpEventQueue();

    expect(c.read(syncErrorProvider), contains('exam'));

    c.read(syncErrorProvider.notifier).clear();
    expect(c.read(syncErrorProvider), isNull);
  });

  test('a database update that changes nothing keeps the same list',
      () async {
    final repo = FakeExamRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(examProvider);
    repo.updates.add([exam('a', 'Course A'), exam('b', 'Course B')]);
    await pumpEventQueue();
    final before = c.read(examProvider);

    repo.updates.add([exam('b', 'Course B'), exam('a', 'Course A')]);
    await pumpEventQueue();

    expect(identical(c.read(examProvider), before), true);
  });

  test('a database update that changes something replaces the list',
      () async {
    final repo = FakeExamRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(examProvider);
    repo.updates.add([exam('a', 'Course A')]);
    await pumpEventQueue();

    repo.updates.add([exam('a', 'Course A'), exam('b', 'Course B')]);
    await pumpEventQueue();

    expect(c.read(examProvider).map((e) => e.id), ['a', 'b']);
  });
}