import 'package:flutter_test/flutter_test.dart';

import 'package:fl_pokedex/domain/models/type_matchups.dart';
import 'package:fl_pokedex/features/tools/stat_math.dart';

void main() {
  group('type_matchups 表', () {
    test('暴露 18 个有序现代基础属性', () {
      final ids = baseTypeChartIds();
      expect(ids.length, 18);
      expect(ids.first, 'normal');
      expect(ids.last, 'fairy');
    });

    test('单属性倍率与双属性相乘（含免疫归零）', () {
      expect(typeEffectiveness('fire', ['grass']), 2);
      // 地面 × 电/飞行 = 2 × 0（免疫）。
      expect(typeEffectiveness('ground', ['electric', 'flying']), 0);
      // 火 × 火/水 = 0.25。
      expect(typeEffectiveness('fire', ['fire', 'water']), 0.25);
      expect(typeEffectiveness('normal', ['ghost']), 0);
    });

    test('incomingTypeMatchups 双属性分组含 1×', () {
      final groups = incomingTypeMatchups(['ghost', 'poison']);
      expect(groups[0], containsAll(['normal']));
      expect(groups.containsKey(1), isTrue);
    });
  });

  group('computeStat', () {
    test('已知向量：base100 Lv50 IV31 EV252', () {
      expect(
        computeStat(
          kind: StatKind.other,
          base: 100,
          level: 50,
          iv: 31,
          ev: 252,
        ),
        152,
      );
      expect(
        computeStat(
          kind: StatKind.other,
          base: 100,
          level: 50,
          iv: 31,
          ev: 252,
          nature: NatureModifier.plus,
        ),
        167,
      );
      expect(
        computeStat(
          kind: StatKind.hp,
          base: 100,
          level: 50,
          iv: 31,
          ev: 252,
        ),
        207,
      );
    });

    test('种族 HP 1 恒为 1（脱壳忍者）', () {
      expect(
        computeStat(
          kind: StatKind.hp,
          base: 1,
          level: 100,
          iv: 31,
          ev: 252,
        ),
        1,
      );
    });

    test('逐级取整：性格向下取整', () {
      // base100 Lv100 IV0 EV0：(200×100)÷100+5 = 205；
      // ×1.1 = 225.5 → 225，×0.9 = 184.5 → 184。
      expect(
        computeStat(
          kind: StatKind.other,
          base: 100,
          level: 100,
          iv: 0,
          ev: 0,
          nature: NatureModifier.plus,
        ),
        225,
      );
      expect(
        computeStat(
          kind: StatKind.other,
          base: 100,
          level: 100,
          iv: 0,
          ev: 0,
          nature: NatureModifier.minus,
        ),
        184,
      );
    });

    test('非法输入返回 null，不静默钳制', () {
      expect(
        computeStat(
          kind: StatKind.hp,
          base: 100,
          level: 0,
          iv: 31,
          ev: 0,
        ),
        isNull,
      );
      expect(
        computeStat(
          kind: StatKind.hp,
          base: 100,
          level: 101,
          iv: 31,
          ev: 0,
        ),
        isNull,
      );
      expect(
        computeStat(
          kind: StatKind.hp,
          base: 100,
          level: 50,
          iv: 32,
          ev: 0,
        ),
        isNull,
      );
      expect(
        computeStat(
          kind: StatKind.hp,
          base: 100,
          level: 50,
          iv: 0,
          ev: 253,
        ),
        isNull,
      );
      expect(
        computeStat(
          kind: StatKind.hp,
          base: 0,
          level: 50,
          iv: 0,
          ev: 0,
        ),
        isNull,
      );
    });
  });

  group('solveIvs', () {
    test('唯一解：base100 Lv50 EV252 实际 152（中性）→ IV 31', () {
      expect(
        solveIvs(
          kind: StatKind.other,
          base: 100,
          level: 50,
          ev: 252,
          actualStat: 152,
        ),
        [31],
      );
    });

    test('区间多解按升序列出', () {
      // Lv50、EV0、中性：IV 0 与 1 同值（(200+iv)×50÷100 取整相同）。
      expect(
        solveIvs(
          kind: StatKind.other,
          base: 100,
          level: 50,
          ev: 0,
          actualStat: 105,
        ),
        [0, 1],
      );
    });

    test('无解返回空列表', () {
      expect(
        solveIvs(
          kind: StatKind.other,
          base: 100,
          level: 50,
          ev: 0,
          actualStat: 9999,
        ),
        isEmpty,
      );
    });

    test('非法输入返回 null', () {
      expect(
        solveIvs(
          kind: StatKind.other,
          base: 100,
          level: 0,
          ev: 0,
          actualStat: 100,
        ),
        isNull,
      );
    });
  });
}
