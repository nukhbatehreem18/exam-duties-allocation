import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/roster_diff.dart';
import 'package:exam_duties_allocation/models/duty.dart';

void main() {
  const names = {'s1': 'Ali', 's2': 'Sara', 's3': 'Hina'};
  const titles = {'a': 'Course A', 'b': 'Course B'};

  List<String> diff(List<Duty> before, List<Duty> after) => describeChanges(
        before: before,
        after: after,
        staffNames: names,
        examTitles: titles,
      );

  test('a replacement is described as "replaced by"', () {
    expect(
      diff(const [Duty(staffId: 's1', examId: 'a')],
          const [Duty(staffId: 's2', examId: 'a')]),
      ['Course A: Ali replaced by Sara'],
    );
  });

  test('a new duty is described as "added"', () {
    expect(
      diff(const [], const [Duty(staffId: 's1', examId: 'a')]),
      ['Course A: Ali added'],
    );
  });

  test('a missing duty is described as "removed"', () {
    expect(
      diff(const [Duty(staffId: 's1', examId: 'a')], const []),
      ['Course A: Ali removed'],
    );
  });

  test('the same duties in a different order are not a change', () {
    expect(
      diff(
        const [Duty(staffId: 's1', examId: 'a'), Duty(staffId: 's2', examId: 'b')],
        const [Duty(staffId: 's2', examId: 'b'), Duty(staffId: 's1', examId: 'a')],
      ),
      isEmpty,
    );
  });

  test('unknown ids fall back to the id itself', () {
    expect(
      diff(const [Duty(staffId: 'x9', examId: 'zz')],
          const [Duty(staffId: 's1', examId: 'zz')]),
      ['zz: x9 replaced by Ali'],
    );
  });

  test('changes are sorted by exam id', () {
    expect(
      diff(
        const [Duty(staffId: 's1', examId: 'b'), Duty(staffId: 's1', examId: 'a')],
        const [Duty(staffId: 's2', examId: 'b'), Duty(staffId: 's2', examId: 'a')],
      ),
      ['Course A: Ali replaced by Sara', 'Course B: Ali replaced by Sara'],
    );
  });

  test('two people out and one in gives a replacement and a removal', () {
    expect(
      diff(
        const [Duty(staffId: 's1', examId: 'a'), Duty(staffId: 's2', examId: 'a')],
        const [Duty(staffId: 's3', examId: 'a')],
      ),
      ['Course A: Ali replaced by Hina', 'Course A: Sara removed'],
    );
  });
}