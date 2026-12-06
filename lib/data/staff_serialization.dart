import '../models/availability_slot.dart';
import '../models/staff.dart';

/// The shape of one staff document in Firestore (collection "staff"):
///   name, email: text
///   maxDuties, maxMinutes: whole numbers (minutes are integers)
///   availability: list of {start, end}, both as milliseconds since 1970 UTC
Map<String, dynamic> staffToMap(Staff staff) {
  return <String, dynamic>{
    'name': staff.name,
    'email': staff.email,
    'maxDuties': staff.maxDuties,
    'maxMinutes': staff.maxMinutes,
    'availability': <Map<String, dynamic>>[
      for (final slot in staff.availability)
        <String, dynamic>{
          'start': slot.start.millisecondsSinceEpoch,
          'end': slot.end.millisecondsSinceEpoch,
        },
    ],
  };
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  return null;
}

/// Builds a [Staff] from a document. Returns null when the document is
/// broken, so one bad document never breaks the whole list.
/// A broken availability slot is skipped, the rest of the staff is kept.
Staff? staffFromMap(String id, Map<String, dynamic> data) {
  final name = data['name'];
  final email = data['email'];
  final maxDuties = _asInt(data['maxDuties']);
  final maxMinutes = _asInt(data['maxMinutes']);

  if (name is! String || name.trim().isEmpty) return null;
  if (email is! String) return null;
  if (maxDuties == null || maxDuties <= 0) return null;
  if (maxMinutes == null || maxMinutes <= 0) return null;

  final rawSlots = data['availability'];
  if (rawSlots != null && rawSlots is! List) return null;

  final slots = <AvailabilitySlot>[];
  for (final item in (rawSlots as List?) ?? const []) {
    if (item is! Map) continue;
    final start = _asInt(item['start']);
    final end = _asInt(item['end']);
    if (start == null || end == null || end <= start) continue;
    slots.add(AvailabilitySlot(
      start: DateTime.fromMillisecondsSinceEpoch(start),
      end: DateTime.fromMillisecondsSinceEpoch(end),
    ));
  }

  return Staff(
    id: id,
    name: name.trim(),
    email: email,
    maxDuties: maxDuties,
    maxMinutes: maxMinutes,
    availability: slots,
  );
}

/// By name (ignoring case), then by id. Same order every time.
List<Staff> sortedStaff(List<Staff> list) {
  return [...list]..sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
}

bool _sameStaff(Staff a, Staff b) {
  if (a.id != b.id ||
      a.name != b.name ||
      a.email != b.email ||
      a.maxDuties != b.maxDuties ||
      a.maxMinutes != b.maxMinutes ||
      a.availability.length != b.availability.length) {
    return false;
  }
  for (var i = 0; i < a.availability.length; i++) {
    final x = a.availability[i];
    final y = b.availability[i];
    if (!x.start.isAtSameMomentAs(y.start) || !x.end.isAtSameMomentAs(y.end)) {
      return false;
    }
  }
  return true;
}

/// True when both lists hold the same staff with the same data,
/// whatever the order. Used so that a database update that changes
/// nothing does not mark the allocation as outdated.
bool sameStaffLists(List<Staff> a, List<Staff> b) {
  if (a.length != b.length) return false;
  final x = [...a]..sort((p, q) => p.id.compareTo(q.id));
  final y = [...b]..sort((p, q) => p.id.compareTo(q.id));
  for (var i = 0; i < x.length; i++) {
    if (!_sameStaff(x[i], y[i])) return false;
  }
  return true;
}