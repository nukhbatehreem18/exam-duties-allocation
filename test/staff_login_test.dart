import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/staff_login_repository.dart';
import 'package:exam_duties_allocation/data/staff_repository.dart';
import 'package:exam_duties_allocation/domain/input_rules.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/staff.dart';
import 'fake_login_repository.dart';

void main() {
  ProviderContainer make(FakeLoginRepository repo) {
    final c = ProviderContainer(
      overrides: [staffLoginRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('a password needs at least 6 characters', () {
    expect(validateInitialPassword(null), isNotNull);
    expect(validateInitialPassword(''), isNotNull);
    expect(validateInitialPassword('12345'), isNotNull);
    expect(validateInitialPassword('123456'), isNull);
  });

  test('a password cannot start or end with a space', () {
    expect(validateInitialPassword(' 123456'), isNotNull);
    expect(validateInitialPassword('123456 '), isNotNull);
    expect(validateInitialPassword('12 3456'), isNull);
  });

  test('removing a staff member also removes their login', () async {
    final repo = FakeLoginRepository();
    final c = make(repo);

    c.read(staffProvider.notifier).remove('s1');
    await pumpEventQueue();

    expect(repo.removed, ['s1']);
    expect(c.read(staffProvider).map((s) => s.id), ['s2']);
  });

  test('a failed login removal is reported to the user', () async {
    final repo = FakeLoginRepository()..failRemove = true;
    final c = make(repo);
    c.read(syncErrorProvider);

    c.read(staffProvider.notifier).remove('s1');
    await pumpEventQueue();

    expect(c.read(syncErrorProvider), contains('login'));
    // The staff member is gone from the list anyway.
    expect(c.read(staffProvider).map((s) => s.id), ['s2']);
  });

  test('without a login repository removing a staff member still works', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    c.read(staffProvider.notifier).remove('s1');

    expect(c.read(staffProvider).map((s) => s.id), ['s2']);
  });

  test('the controller itself never creates a login (the form does)', () async {
    final repo = FakeLoginRepository();
    final c = make(repo);

    c.read(staffProvider.notifier).add(const Staff(
          id: 'n',
          name: 'New',
          email: 'new@bahria.edu.pk',
          maxDuties: 2,
          maxMinutes: 240,
        ));
    await pumpEventQueue();

    expect(repo.created, isEmpty);
  });
}