/// 第六世代起的 18 属性攻防表；仅记录非 1× 项，键顺序用于分组展示。
///
/// 数据来自 PokeAPI 的 type_efficacy.csv，并排除特殊属性（如太晶星晶）。
/// 只计算属性倍率，不包含招式例外、特性、道具或本系伤害加成。
const _typeChart = <String, Map<String, double>>{
  'normal': {'rock': 0.5, 'ghost': 0, 'steel': 0.5},
  'fire': {
    'fire': 0.5,
    'water': 0.5,
    'grass': 2,
    'ice': 2,
    'bug': 2,
    'rock': 0.5,
    'dragon': 0.5,
    'steel': 2,
  },
  'water': {
    'fire': 2,
    'water': 0.5,
    'grass': 0.5,
    'ground': 2,
    'rock': 2,
    'dragon': 0.5,
  },
  'electric': {
    'water': 2,
    'electric': 0.5,
    'grass': 0.5,
    'ground': 0,
    'flying': 2,
    'dragon': 0.5,
  },
  'grass': {
    'fire': 0.5,
    'water': 2,
    'grass': 0.5,
    'poison': 0.5,
    'ground': 2,
    'flying': 0.5,
    'bug': 0.5,
    'rock': 2,
    'dragon': 0.5,
    'steel': 0.5,
  },
  'ice': {
    'fire': 0.5,
    'water': 0.5,
    'grass': 2,
    'ice': 0.5,
    'ground': 2,
    'flying': 2,
    'dragon': 2,
    'steel': 0.5,
  },
  'fighting': {
    'normal': 2,
    'ice': 2,
    'poison': 0.5,
    'flying': 0.5,
    'psychic': 0.5,
    'bug': 0.5,
    'rock': 2,
    'ghost': 0,
    'dark': 2,
    'steel': 2,
    'fairy': 0.5,
  },
  'poison': {
    'grass': 2,
    'poison': 0.5,
    'ground': 0.5,
    'rock': 0.5,
    'ghost': 0.5,
    'steel': 0,
    'fairy': 2,
  },
  'ground': {
    'fire': 2,
    'electric': 2,
    'grass': 0.5,
    'poison': 2,
    'flying': 0,
    'bug': 0.5,
    'rock': 2,
    'steel': 2,
  },
  'flying': {
    'electric': 0.5,
    'grass': 2,
    'fighting': 2,
    'bug': 2,
    'rock': 0.5,
    'steel': 0.5,
  },
  'psychic': {
    'fighting': 2,
    'poison': 2,
    'psychic': 0.5,
    'dark': 0,
    'steel': 0.5,
  },
  'bug': {
    'fire': 0.5,
    'grass': 2,
    'fighting': 0.5,
    'poison': 0.5,
    'flying': 0.5,
    'psychic': 2,
    'ghost': 0.5,
    'dark': 2,
    'steel': 0.5,
    'fairy': 0.5,
  },
  'rock': {
    'fire': 2,
    'ice': 2,
    'fighting': 0.5,
    'ground': 0.5,
    'flying': 2,
    'bug': 2,
    'steel': 0.5,
  },
  'ghost': {'normal': 0, 'psychic': 2, 'ghost': 2, 'dark': 0.5},
  'dragon': {'dragon': 2, 'steel': 0.5, 'fairy': 0},
  'dark': {
    'fighting': 0.5,
    'psychic': 2,
    'ghost': 2,
    'dark': 0.5,
    'fairy': 0.5,
  },
  'steel': {
    'fire': 0.5,
    'water': 0.5,
    'electric': 0.5,
    'ice': 2,
    'rock': 2,
    'steel': 0.5,
    'fairy': 2,
  },
  'fairy': {
    'fire': 0.5,
    'fighting': 2,
    'poison': 0.5,
    'dragon': 2,
    'dark': 2,
    'steel': 0.5,
  },
};

/// 以 [attackType] 攻击 [defenderTypes] 的倍率，双属性分别计算后相乘。
double typeEffectiveness(String attackType, Iterable<String> defenderTypes) {
  final row = _typeChart[attackType];
  return defenderTypes.fold<double>(
    1,
    (multiplier, type) => multiplier * (row?[type] ?? 1),
  );
}

/// 攻防表覆盖的现代 18 基础属性 identifier，顺序即图表展示顺序
///（单一来源：直接取自 _typeChart 键序，禁止在别处重复矩阵或顺序）。
List<String> baseTypeChartIds() => _typeChart.keys.toList(growable: false);

/// 承受各属性攻击时，按伤害倍率分组，含 1×。
Map<double, List<String>> incomingTypeMatchups(Iterable<String> defenderTypes) {
  final groups = <double, List<String>>{};
  for (final attacker in _typeChart.keys) {
    final multiplier = typeEffectiveness(attacker, defenderTypes);
    groups.putIfAbsent(multiplier, () => []).add(attacker);
  }
  return groups;
}

/// 以单一属性攻击各单属性目标时，按伤害倍率分组，省略 1×。
Map<double, List<String>> outgoingTypeMatchups(String attackType) {
  final groups = <double, List<String>>{};
  for (final defender in _typeChart.keys) {
    final multiplier = typeEffectiveness(attackType, [defender]);
    if (multiplier != 1) {
      groups.putIfAbsent(multiplier, () => []).add(defender);
    }
  }
  return groups;
}

/// 非标准属性不能用这张表给出完整的对局结果。
bool hasStandardTypeMatchups(String type) => _typeChart.containsKey(type);
