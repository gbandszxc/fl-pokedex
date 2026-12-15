import 'package:fl_pokedex/domain/models/type_matchups.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('双属性防守分别计算倍率再相乘', () {
    expect(typeEffectiveness('rock', ['fire', 'flying']), 4);
    expect(typeEffectiveness('rock', ['fire', 'dragon']), 2);
    expect(typeEffectiveness('grass', ['fire', 'flying']), 0.25);
    expect(typeEffectiveness('ice', ['fire', 'flying']), 1);
    expect(typeEffectiveness('ground', ['fire', 'flying']), 0);
  });

  test('防守分组覆盖全部 18 种属性且不重复', () {
    final groups = incomingTypeMatchups(['fire', 'flying']);
    final types = groups.values.expand((types) => types).toList();
    expect(types, hasLength(18));
    expect(types.toSet(), hasLength(18));
    expect(groups[4], ['rock']);
    expect(groups[0], ['ground']);
    expect(groups[1], contains('ice'));
  });

  test('攻击分组面向单属性目标，省略中性倍率', () {
    expect(outgoingTypeMatchups('dragon'), {
      2.0: ['dragon'],
      0.5: ['steel'],
      0.0: ['fairy'],
    });
    expect(outgoingTypeMatchups('fire')[2], ['grass', 'ice', 'bug', 'steel']);
    expect(outgoingTypeMatchups('fire'), isNot(contains(1)));
  });
}
