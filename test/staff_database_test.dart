import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/staff_repository.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/staff.dart';

/// A fake database that remembers what the app saved and deleted.
class FakeStaffRepository implements StaffRepository {
  final updates = StreamController<List<Staff>>.broadcast();
  final saved = <Staff>[];
  final deleted = <String>[];
  int watchCount = 0;
  bool failWrites = false;

  @override
  Stream<List<Staff>> watchAll() {
    watchCount++;
    return updates.stream;
  }

  @override
  Future<void> save(Staff staff) async {
    if (failWrites) throw Exception('permission denied');
    saved.add(staff);
  }

  @override
  Future<void> delete(String id) async {
    if (failWrites) throw Exception('permission denied');
    deleted.add(id);
  }
}

void main() {
  Staff person(String id, String name) => Staff(
        id: id,
        name: name,
        email: '$id@bahria.edu.pk',
        maxDuties: 3,
        maxMinutes: 360,
      );

  ProviderContainer make(FakeStaffRepository repo) {
    final c = ProviderContainer(
      overrides: [staffRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    addTearDown(repo.updates.close);
    return c;
  }

  void loginCoordinator(ProviderContainer c) =>
      c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');

  test('without a database the sample staff are used (memory mode)', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    expect(c.read(staffProvider).map((s) => s.id), ['s1', 's2']);
  });

  test('a coordinator receives the staff of the database', () async {
    final repo = FakeStaffRepository();
    final c = make(repo);
    loginCoordinator(c);

    expect(c.read(staffProvider), isEmpty); // nothing has arrived yet
    expect(repo.watchCount, 1);

    repo.updates.add([person('a', 'Ali'), person('b', 'Sara')]);
    await pumpEventQueue();

    expect(c.read(staffProvider).map((s) => s.id), ['a', 'b']);
  });

  test('a staff user does not read the staff list', () async {
    final repo = FakeStaffRepository();
    final c = make(repo);
    c.read(authProvider.notifier).login('staff@bahria.edu.pk', '123456');

    expect(c.read(staffProvider), isEmpty);
    expect(repo.watchCount, 0);

    repo.updates.add([person('a', 'Ali')]);
    await pumpEventQueue();
    expect(c.read(staffProvider), isEmpty);
  });

  test('nobody logged in means no staff list and no database reading',
      () async {
    final repo = FakeStaffRepository();
    final c = make(repo);

    expect(c.read(staffProvider), isEmpty);
    expect(repo.watchCount, 0);
  });

  test('signing out removes the staff list from memory', () async {
    final repo = FakeStaffRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(staffProvider);
    repo.updates.add([person('a', 'Ali')]);
    await pumpEventQueue();
    expect(c.read(staffProvider), isNotEmpty);

    await c.read(authProvider.notifier).logout();

    expect(c.read(staffProvider), isEmpty);
  });

  test('adding a staff member updates the list and saves it', () async {
    final repo = FakeStaffRepository();
    final c = make(repo);
    loginCoordinator(c);
    final controller = c.read(staffProvider.notifier);

    controller.add(person('n', 'New'));
    await pumpEventQueue();

    expect(c.read(staffProvider).map((s) => s.id), ['n']);
    expect(repo.saved.single.id, 'n');
  });

  test('update, slots and removal are saved to the database', () async {
    final repo = FakeStaffRepository();
    final c = make(repo);
    loginCoordinator(c);
    final controller = c.read(staffProvider.notifier);
    repo.updates.add([person('a', 'Ali')]);
    await pumpEventQueue();

    controller.update(person('a', 'Renamed'));
    await pumpEventQueue();
    expect(repo.saved.last.name, 'Renamed');

    controller.addSlot(
      'a',
      AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8),
        end: DateTime(2026, 12, 14, 12),
      ),
    );
    await pumpEventQueue();
    expect(repo.saved.last.availability.length, 1);
    expect(c.read(staffProvider).single.availability.length, 1);

    controller.removeSlot('a', 0);
    await pumpEventQueue();
    expect(repo.saved.last.availability, isEmpty);

    controller.remove('a');
    await pumpEventQueue();
    expect(repo.deleted, ['a']);
    expect(c.read(staffProvider), isEmpty);
  });

  test('a failed save is reported to the user', () async {
    final repo = FakeStaffRepository()..failWrites = true;
    final c = make(repo);
    loginCoordinator(c);
    c.read(staffProvider);

    c.read(staffProvider.notifier).add(person('n', 'New'));
    await pumpEventQueue();

    expect(c.read(syncErrorProvider), contains('database'));

    c.read(syncErrorProvider.notifier).clear();
    expect(c.read(syncErrorProvider), isNull);
  });

  test('a database update that changes nothing keeps the same list', () async {
    final repo = FakeStaffRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(staffProvider);
    repo.updates.add([person('a', 'Ali'), person('b', 'Sara')]);
    await pumpEventQueue();
    final before = c.read(staffProvider);

    repo.updates.add([person('b', 'Sara'), person('a', 'Ali')]);
    await pumpEventQueue();

    expect(identical(c.read(staffProvider), before), true);
  });

  test('a database update that changes something replaces the list',
      () async {
    final repo = FakeStaffRepository();
    final c = make(repo);
    loginCoordinator(c);
    c.read(staffProvider);
    repo.updates.add([person('a', 'Ali')]);
    await pumpEventQueue();

    repo.updates.add([person('a', 'Ali'), person('b', 'Sara')]);
    await pumpEventQueue();

    expect(c.read(staffProvider).map((s) => s.id), ['a', 'b']);
  });
}