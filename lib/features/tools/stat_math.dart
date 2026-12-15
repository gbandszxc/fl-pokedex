/// 第三世代起（含本作）等级制能力值纯计算，与 Showdown 一致：
///
/// - HP = ((2×种族 + 个体 + 努力÷4) × 等级) ÷ 100 + 等级 + 10（每步取整）；
///   种族 HP 为 1（如脱壳忍者 Shedinja）恒为 1。
/// - 其它 = ((((2×种族 + 个体 + 努力÷4) × 等级) ÷ 100) + 5) × 性格 ÷ 100。
///
/// 不适用于传说阿尔宙斯 / GO 等非等级制公式。
library;

/// 能力值种类：HP 走专属公式，其余五项共用公式并乘性格。
enum StatKind { hp, other }

/// 性格修正档：0.9 / 1.0 / 1.1（HP 不适用）。
enum NatureModifier {
  minus(90, '下降'),
  neutral(100, '无修正'),
  plus(110, '上升');

  const NatureModifier(this.percent, this.labelZh);

  final int percent;
  final String labelZh;
}

/// 单项能力值计算。任一输入越界返回 null（禁止静默钳制）。
///
/// [iv] 0–31、[ev] 0–252、[level] 1–100、[base] 1–255。
int? computeStat({
  required StatKind kind,
  required int base,
  required int level,
  required int iv,
  required int ev,
  NatureModifier nature = NatureModifier.neutral,
}) {
  if (level < 1 || level > 100) return null;
  if (iv < 0 || iv > 31) return null;
  if (ev < 0 || ev > 252) return null;
  if (base < 1 || base > 255) return null;

  if (kind == StatKind.hp) {
    if (base == 1) return 1; // 脱壳忍者（Shedinja）：HP 恒为 1。
    return ((2 * base + iv + ev ~/ 4) * level) ~/ 100 + level + 10;
  }
  final preNature = ((((2 * base + iv + ev ~/ 4) * level) ~/ 100) + 5);
  return preNature * nature.percent ~/ 100;
}

/// 个体值反推：给定已知输入与实际能力值，穷举 0–31 返回所有可行 IV
/// （升序）。任一输入越界返回 null；无可行解返回空列表。
List<int>? solveIvs({
  required StatKind kind,
  required int base,
  required int level,
  required int ev,
  required int actualStat,
  NatureModifier nature = NatureModifier.neutral,
}) {
  if (level < 1 || level > 100) return null;
  if (ev < 0 || ev > 252) return null;
  if (base < 1 || base > 255) return null;

  if (actualStat < 1) return null;

  final solutions = <int>[];
  for (var iv = 0; iv <= 31; iv++) {
    final stat = computeStat(
      kind: kind,
      base: base,
      level: level,
      iv: iv,
      ev: ev,
      nature: nature,
    );
    if (stat == actualStat) solutions.add(iv);
  }
  return solutions;
}
