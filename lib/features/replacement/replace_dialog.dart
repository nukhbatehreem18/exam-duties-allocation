import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/replacement.dart';
import '../allocation/allocation_controller.dart';

/// Lists every other staff member as a replacement. Eligible people can be
/// chosen, blocked people show the reason from the RuleValidator.
class ReplaceDialog extends ConsumerWidget {
  final String examId;
  final String oldStaffId;

  const ReplaceDialog({
    super.key,
    required this.examId,
    required this.oldStaffId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(allocationProvider);

    if (run == null) {
      return AlertDialog(
        title: const Text('Replace invigilator'),
        content: const Text('Run the allocation first.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    }

    final names = {for (final s in run.staff) s.id: s.name};
    final oldName = names[oldStaffId] ?? oldStaffId;

    // Eligible people first, then alphabetical.
    final candidates = [
      ...replacementCandidates(
        duties: run.result.duties,
        examId: examId,
        oldStaffId: oldStaffId,
        staff: run.staff,
        sessions: run.exams,
      ),
    ]..sort((a, b) {
        final byAllowed =
            (b.check.allowed ? 1 : 0).compareTo(a.check.allowed ? 1 : 0);
        if (byAllowed != 0) return byAllowed;
        return a.staff.name.compareTo(b.staff.name);
      });

    return AlertDialog(
      title: Text('Replace $oldName'),
      content: SizedBox(
        width: 420,
        child: candidates.isEmpty
            ? const Text('There are no other staff members.')
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final c in candidates)
                    ListTile(
                      enabled: c.check.allowed,
                      leading: Icon(
                          c.check.allowed ? Icons.person_add : Icons.block),
                      title: Text(c.staff.name),
                      subtitle: Text(
                          c.check.allowed ? 'Eligible' : c.check.message!),
                      onTap: c.check.allowed
                          ? () {
                              final messenger = ScaffoldMessenger.of(context);
                              final error = ref
                                  .read(allocationProvider.notifier)
                                  .replace(
                                    examId: examId,
                                    oldStaffId: oldStaffId,
                                    newStaffId: c.staff.id,
                                  );
                              Navigator.of(context).pop();
                              messenger.showSnackBar(SnackBar(
                                content: Text(error ??
                                    'Replaced $oldName with ${c.staff.name}'),
                              ));
                            }
                          : null,
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}