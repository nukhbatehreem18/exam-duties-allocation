import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/staff_login_repository.dart';
import '../../data/staff_repository.dart';
import '../../data/staff_serialization.dart';
import '../../models/availability_slot.dart';
import '../../models/staff.dart';
import '../../models/user_role.dart';
import '../auth/auth_controller.dart';

/// Sample staff for the memory-only mode (used by the tests).
List<Staff> _sampleStaff() => [
      const Staff(
        id: 's1',
        name: 'Ali Khan',
        email: 'ali@bahria.edu.pk',
        maxDuties: 3,
        maxMinutes: 360,
      ),
      const Staff(
        id: 's2',
        name: 'Sara Ahmed',
        email: 'sara@bahria.edu.pk',
        maxDuties: 4,
        maxMinutes: 480,
      ),
    ];

class StaffController extends Notifier<List<Staff>> {
  @override
  List<Staff> build() {
    final repo = ref.watch(staffRepositoryProvider);

    // Memory only (the tests): sample data and no database.
    if (repo == null) return _sampleStaff();

    // Only the coordinator reads the staff list from the database.
    // Signing in or out starts this again, so no old data is kept.
    final isCoordinator = ref.watch(
      authProvider.select((user) => user?.role == UserRole.coordinator),
    );
    if (!isCoordinator) return const [];

    final reporter = ref.read(syncErrorProvider.notifier);
    final subscription = repo.watchAll().listen(
      (incoming) {
        // A database update that changes nothing must not replace the list.
        if (!sameStaffLists(state, incoming)) state = incoming;
      },
      onError: (Object _) {
        reporter.report('Could not load the staff from the database.');
      },
    );
    ref.onDispose(subscription.cancel);

    return const []; // the first database update fills the list
  }

  /// Saves to the database in the background. If it fails, the user is told.
  void _persist(Future<void> Function(StaffRepository repo) write) {
    final repo = ref.read(staffRepositoryProvider);
    if (repo == null) return; // memory only (the tests)

    final reporter = ref.read(syncErrorProvider.notifier);
    unawaited(write(repo).catchError((Object _) {
      try {
        reporter.report('Could not save to the database. '
            'Check your connection and your permissions.');
      } catch (_) {
        // The app is already closed or signed out, nobody to tell.
      }
    }));
  }

  /// Switches off the login of a removed staff member (their profile is
  /// deleted, so the app refuses their sign-in). If it fails, the user is told.
  void _removeLogin(String staffId) {
    final repo = ref.read(staffLoginRepositoryProvider);
    if (repo == null) return; // memory only (the tests)

    final reporter = ref.read(syncErrorProvider.notifier);
    unawaited(repo.removeLogin(staffId).catchError((Object _) {
      try {
        reporter.report('The staff member was removed, but their login could '
            'not be switched off. Remove it in the Firebase console.');
      } catch (_) {
        // The app is already closed or signed out, nobody to tell.
      }
    }));
  }

  void add(Staff staff) {
    state = [...state, staff];
    _persist((repo) => repo.save(staff));
  }

  void update(Staff staff) {
    state = [
      for (final s in state)
        if (s.id == staff.id) staff else s,
    ];
    _persist((repo) => repo.save(staff));
  }

  void remove(String id) {
    state = state.where((s) => s.id != id).toList();
    _persist((repo) => repo.delete(id));
    _removeLogin(id);
  }

  void addSlot(String staffId, AvailabilitySlot slot) {
    _change(staffId, (s) => _withSlots(s, [...s.availability, slot]));
  }

  void removeSlot(String staffId, int index) {
    _change(
      staffId,
      (s) => _withSlots(s, [
        for (var i = 0; i < s.availability.length; i++)
          if (i != index) s.availability[i],
      ]),
    );
  }

  Staff _withSlots(Staff s, List<AvailabilitySlot> slots) {
    return Staff(
      id: s.id,
      name: s.name,
      email: s.email,
      maxDuties: s.maxDuties,
      maxMinutes: s.maxMinutes,
      availability: slots,
    );
  }

  void _change(String staffId, Staff Function(Staff) edit) {
    final matches = state.where((s) => s.id == staffId);
    if (matches.isEmpty) return;

    final changed = edit(matches.first);
    state = [
      for (final s in state)
        if (s.id == staffId) changed else s,
    ];
    _persist((repo) => repo.save(changed));
  }
}

final staffProvider =
    NotifierProvider<StaffController, List<Staff>>(StaffController.new);