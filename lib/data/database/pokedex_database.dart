import 'dart:io';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../../domain/models/ability_ref.dart';
import '../../domain/models/evolution.dart';
import '../../domain/models/filters.dart';
import '../../domain/models/flavor_entry.dart';
import '../../domain/models/form_summary.dart';
import '../../domain/models/move_detail.dart';
import '../../domain/models/move_entry.dart';
import '../../domain/models/pokemon_summary.dart';
import '../../domain/models/refs.dart';
import '../../domain/models/species_info.dart';
import '../../domain/models/stat_block.dart';
import '../search/pokedex_search_index.dart';
import 'tables.dart';

part 'pokedex_database.g.dart';

/// 只读图鉴库（assets/database/pokedex.db 的副本）。
///
/// 数据库文件由 assets 复制而来（复制与版本比对逻辑见 lib/core/di.dart，
/// 本文件保持纯 Dart 依赖——codegen 需要完整 resolve 本库，引入
/// Flutter SDK 源码会让 drift_dev 崩溃）。打开时以 `PRAGMA query_only`
/// + `enableMigrations: false` 双保险：SQLite 层面禁写，drift 也不尝试
/// 迁移或写 user_version（schema 演进完全由数据构建脚本负责）。
@DriftDatabase(
  tables: [
    Meta,
    Generations,
    Types,
    Abilities,
    Moves,
    Species,
    Forms,
    FormAppearances,
    FormTypes,
    FormStats,
    FormAbilities,
    PokemonFormMoves,
    EvolutionChains,
    EvolutionEdges,
    Versions,
    FlavorTexts,
    FormFlavorTexts,
    Pokedexes,
    SpeciesDexNumbers,
    SpeciesAliases,
    SpeciesTags,
    SpeciesPinyin,
  ],
  daos: [PokedexDao, MoveDao, EvolutionDao, MetaDao],
)
class PokedexDatabase extends _$PokedexDatabase {
  PokedexDatabase(super.executor);

  /// 资产库路径（复制与 manifest 读取见 lib/core/di.dart）。
  static const String assetDbPath = 'assets/database/pokedex.db';

  /// manifest 路径。
  static const String assetManifestPath = 'assets/database/manifest.json';

  /// 只读执行器：禁迁移（库文件 schema 完全由数据构建期负责），
  /// 并用 `PRAGMA query_only` 在 SQLite 层面禁止任何写入。
  ///
  /// 说明：drift 2.28 的 [NativeDatabase] 没有 readOnly 参数，
  /// 这是等价且更严格的做法（正式打开与宿主测试共用）。
  static QueryExecutor readOnlyExecutor(File file) => NativeDatabase(
        file,
        enableMigrations: false,
        setup: (db) => db.execute('PRAGMA query_only = ON'),
      );

  /// 临时只读连接探测本地副本的 meta.schema_version（di 复制策略使用）。
  static Future<int?> storedSchemaVersion(File file) async {
    if (!file.existsSync()) return null;
    final probe = PokedexDatabase(readOnlyExecutor(file));
    try {
      final raw = await probe.metaDao.getMetaValue('schema_version');
      return raw == null ? null : int.tryParse(raw);
    } on Exception {
      return null; // 表缺失/文件损坏 → 视为需要覆盖复制
    } finally {
      try {
        await probe.close();
      } on Exception {
        // 连接未成功打开等场景，忽略关闭异常
      }
    }
  }

  @override
  int get schemaVersion => 1;
}

/// 进化边原始行（DAO 查询结果；由 PokedexRepositoryImpl 组装成树）。
///
/// 同时携带 to 端形态的展示信息（编号/简中名/形态名/属性/缩略图）：
/// 链上每个可进化形态至少作为一条边的 to 端出现，因此信息完整。
class EvolutionEdgeData {
  const EvolutionEdgeData({
    required this.chainId,
    required this.fromSpeciesId,
    required this.toSpeciesId,
    this.fromFormId,
    required this.toFormId,
    required this.trigger,
    required this.toNationalDex,
    required this.toNameZh,
    required this.toFormNameZh,
    this.toIsDefaultForm = true,
    this.toIsRegional = false,
    this.toTypeIds = const <String>[],
    required this.toThumbAsset,
    this.minLevel,
    this.minSteps,
    this.versionGroup,
    this.item,
    this.heldItem,
    this.knownMove,
    this.knownMoveType,
    this.location,
    this.region,
    this.timeOfDay,
    this.gender,
    this.minHappiness,
    this.minAffection,
    this.minBeauty,
    this.relativePhysicalStats,
    this.partySpecies,
    this.partyType,
    this.tradeSpecies,
    required this.needsRain,
    required this.turnUpsideDown,
  });

  final int chainId;
  final int? fromSpeciesId;
  final int toSpeciesId;
  final int? fromFormId;
  final int toFormId;
  final String trigger;
  final int toNationalDex;
  final String toNameZh;
  final String toFormNameZh;
  final bool toIsDefaultForm;
  final bool toIsRegional;
  final List<String> toTypeIds;
  final String? toThumbAsset;
  final int? minLevel;
  final int? minSteps;
  final String? versionGroup;
  final String? item;
  final String? heldItem;
  final String? knownMove;
  final String? knownMoveType;
  final String? location;
  final String? region;
  final String? timeOfDay;
  final String? gender;
  final int? minHappiness;
  final int? minAffection;
  final int? minBeauty;
  final String? relativePhysicalStats;
  final String? partySpecies;
  final String? partyType;
  final String? tradeSpecies;
  final bool needsRain;
  final bool turnUpsideDown;

  bool get isRootRow =>
      trigger == 'root' && fromSpeciesId == null && fromFormId == null;

  EvolutionEdge toDomain() => EvolutionEdge(
        chainId: chainId,
        fromSpeciesId: fromSpeciesId,
        toSpeciesId: toSpeciesId,
        fromFormId: fromFormId,
        toFormId: toFormId,
        trigger: trigger,
        minLevel: minLevel,
        minSteps: minSteps,
        versionGroup: versionGroup,
        item: item,
        heldItem: heldItem,
        knownMove: knownMove,
        knownMoveType: knownMoveType,
        location: location,
        region: region,
        timeOfDay: timeOfDay,
        gender: gender,
        minHappiness: minHappiness,
        minAffection: minAffection,
        minBeauty: minBeauty,
        relativePhysicalStats: relativePhysicalStats,
        partySpecies: partySpecies,
        partyType: partyType,
        tradeSpecies: tradeSpecies,
        needsRain: needsRain,
        turnUpsideDown: turnUpsideDown,
      );
}

/// 列表/详情类查询：物种、形态、图鉴文本与基础引用表。
@DriftAccessor()
class PokedexDao extends DatabaseAccessor<PokedexDatabase>
    with _$PokedexDaoMixin {
  PokedexDao(super.attachedDatabase);

  Future<PokedexSearchIndex>? _searchIndexFuture;

  Future<PokedexSearchIndex> _getSearchIndex() =>
      _searchIndexFuture ??= _buildSearchIndex();

  Future<PokedexSearchIndex> _buildSearchIndex() async {
    final speciesRows = await customSelect(
      'SELECT id, national_dex, name_zh_hans, name_zh_hant, name_en, name_ja, '
      '       name_ja_hrkt, name_roomaji, genus_zh_hans, genus_en '
      'FROM species ORDER BY id ASC',
      readsFrom: {attachedDatabase.species},
    ).get();

    final aliasRows = await customSelect(
      'SELECT species_id, alias, alias_norm, priority '
      'FROM species_aliases ORDER BY species_id ASC, priority DESC, id ASC',
      readsFrom: {attachedDatabase.speciesAliases},
    ).get();
    final aliasesBySpecies = <int, List<SearchAliasEntry>>{};
    for (final row in aliasRows) {
      final sid = row.data['species_id'] as int;
      aliasesBySpecies.putIfAbsent(sid, () => <SearchAliasEntry>[]).add(
            SearchAliasEntry(
              alias: row.data['alias'] as String,
              aliasNorm: row.data['alias_norm'] as String,
              priority: row.data['priority'] as int,
            ),
          );
    }

    final pinyinRows = await customSelect(
      'SELECT species_id, name_pinyin, name_initials, aliases_pinyin, '
      '       aliases_initials '
      'FROM species_pinyin',
      readsFrom: {attachedDatabase.speciesPinyin},
    ).get();
    final pinyinBySpecies = <int, QueryRow>{
      for (final row in pinyinRows) row.data['species_id'] as int: row,
    };

    final formRows = await customSelect(
      'SELECT species_id, form_name_zh, form_name_en, form_order '
      'FROM forms WHERE is_default = 0 '
      'UNION ALL '
      'SELECT f.species_id, a.name_zh, a.name_en, a.sort_order FROM form_appearances a '
      'JOIN forms f ON f.id = a.form_id '
      "WHERE a.identifier <> 'artwork' ORDER BY species_id, form_order",
      readsFrom: {attachedDatabase.forms, attachedDatabase.formAppearances},
    ).get();
    final altFormsBySpecies = <int, List<SearchFormEntry>>{};
    for (final row in formRows) {
      final sid = row.data['species_id'] as int;
      altFormsBySpecies.putIfAbsent(sid, () => <SearchFormEntry>[]).add(
            SearchFormEntry(
              formNameZh: row.data['form_name_zh'] as String,
              formNameEn: row.data['form_name_en'] as String,
            ),
          );
    }

    final tagRows = await customSelect(
      'SELECT species_id, tag_id FROM species_tags',
      readsFrom: {attachedDatabase.speciesTags},
    ).get();
    final tagsBySpecies = <int, List<SpecialTag>>{};
    for (final row in tagRows) {
      final tag = SpecialTagMeta.fromDbId(row.data['tag_id'] as String);
      if (tag == null) continue;
      final sid = row.data['species_id'] as int;
      tagsBySpecies.putIfAbsent(sid, () => <SpecialTag>[]).add(tag);
    }

    List<String> splitSpace(String? raw) => (raw == null || raw.isEmpty)
        ? const <String>[]
        : raw.split(' ').where((e) => e.isNotEmpty).toList(growable: false);

    final entries = <SearchSpeciesEntry>[];
    for (final row in speciesRows) {
      final sid = row.data['id'] as int;
      final pyRow = pinyinBySpecies[sid];
      entries.add(
        SearchSpeciesEntry(
          speciesId: sid,
          nationalDex: row.data['national_dex'] as int,
          nameZhHans: row.data['name_zh_hans'] as String,
          nameZhHant: row.data['name_zh_hant'] as String,
          nameEn: row.data['name_en'] as String,
          nameJa: row.data['name_ja'] as String,
          nameJaHrkt: row.data['name_ja_hrkt'] as String,
          nameRoomaji: row.data['name_roomaji'] as String?,
          genusZh: row.data['genus_zh_hans'] as String?,
          genusEn: row.data['genus_en'] as String?,
          namePinyin: splitSpace(pyRow?.data['name_pinyin'] as String?),
          nameInitials: splitSpace(pyRow?.data['name_initials'] as String?),
          aliasesPinyin: splitSpace(pyRow?.data['aliases_pinyin'] as String?),
          aliasesInitials:
              splitSpace(pyRow?.data['aliases_initials'] as String?),
          aliases: aliasesBySpecies[sid] ?? const <SearchAliasEntry>[],
          altForms: altFormsBySpecies[sid] ?? const <SearchFormEntry>[],
          tags: tagsBySpecies[sid] ?? const <SpecialTag>[],
        ),
      );
    }
    return PokedexSearchIndex.build(entries);
  }

  /// 列表页查询：
  /// - 无搜索词：SQL 单查询聚合，按 national_dex ASC 排序并分页；
  /// - 有搜索词：纯 Dart 倒排索引相关性检索，再与结构化筛选交集、分页并附加命中提示。
  Future<List<PokemonSummary>> queryPokemon(
    FilterState f, {
    required int limit,
    required int offset,
  }) async {
    final q = f.query.trim();
    if (q.isEmpty) {
      final (whereSql, whereVariables) = _buildStructuredWhere(f);
      final variables = [
        ...whereVariables,
        Variable.withInt(limit),
        Variable.withInt(offset),
      ];
      final rows = await customSelect(
        '$_summarySelectShape '
        'FROM species s '
        'JOIN forms df ON df.species_id = s.id AND df.is_default = 1 '
        '$whereSql '
        'ORDER BY s.national_dex ASC LIMIT ? OFFSET ?',
        variables: variables,
        readsFrom: {
          attachedDatabase.species,
          attachedDatabase.forms,
          attachedDatabase.formAppearances,
          attachedDatabase.formTypes,
          attachedDatabase.types,
          attachedDatabase.speciesDexNumbers,
          attachedDatabase.speciesTags,
        },
      ).get();
      final items = rows.map(_mapPokemonSummary).toList(growable: false);
      return _attachAltFormTypeHints(items, f);
    }

    final hits = (await _getSearchIndex()).search(q);
    if (hits.isEmpty) return const <PokemonSummary>[];

    final List<SearchHit> filteredHits;
    if (!_hasStructuredFilter(f)) {
      filteredHits = hits;
    } else {
      final (whereSql, whereVariables) = _buildStructuredWhere(
        f,
        restrictSpeciesIds: [for (final h in hits) h.speciesId],
      );
      final idRows = await customSelect(
        'SELECT s.id AS species_id FROM species s $whereSql',
        variables: whereVariables,
        readsFrom: {
          attachedDatabase.species,
          attachedDatabase.forms,
          attachedDatabase.formAppearances,
          attachedDatabase.formTypes,
          attachedDatabase.types,
          attachedDatabase.speciesDexNumbers,
          attachedDatabase.speciesTags,
        },
      ).get();
      final matchedIds = {
        for (final row in idRows) row.data['species_id'] as int,
      };
      filteredHits = [
        for (final h in hits)
          if (matchedIds.contains(h.speciesId)) h,
      ];
    }

    if (offset >= filteredHits.length || limit <= 0) {
      return const <PokemonSummary>[];
    }
    final end = (offset + limit).clamp(offset, filteredHits.length);
    final pageHits = filteredHits.sublist(offset, end);
    final pageIds = [for (final h in pageHits) h.speciesId];
    final hintById = {for (final h in pageHits) h.speciesId: h.matchHint};

    final summaries = await getPokemonSummaries(pageIds);
    final withHints = [
      for (final s in summaries) s.copyWith(matchHint: hintById[s.speciesId]),
    ];
    return _attachAltFormTypeHints(withHints, f);
  }

  /// 按一批 speciesId 取列表摘要（收藏/最近浏览）：单条 SQL IN 查询，
  /// 结果按入参顺序返回，缺失 id 跳过。
  Future<List<PokemonSummary>> getPokemonSummaries(
    List<int> speciesIds,
  ) async {
    if (speciesIds.isEmpty) return const <PokemonSummary>[];
    final rows = await customSelect(
      '$_summarySelectShape '
      'FROM species s '
      'JOIN forms df ON df.species_id = s.id AND df.is_default = 1 '
      'WHERE s.id IN (${_placeholders(speciesIds.length)}) '
      'ORDER BY s.id ASC',
      variables: speciesIds.map(Variable.withInt).toList(),
      readsFrom: {
        attachedDatabase.species,
        attachedDatabase.forms,
        attachedDatabase.formTypes,
        attachedDatabase.types,
      },
    ).get();
    // 按入参顺序排列；缺失 id（无行）自然跳过。
    final byId = {for (final row in rows) row.data['species_id'] as int: row};
    return [
      for (final id in speciesIds)
        if (byId[id] != null) _mapPokemonSummary(byId[id]!),
    ];
  }

  /// species 基础信息（编号/世代/分类/检索标签）。
  Future<SpeciesInfo> getSpeciesInfo(int speciesId) async {
    final row = await (select(attachedDatabase.species)
          ..where((tbl) => tbl.id.equals(speciesId)))
        .getSingleOrNull();
    if (row == null) {
      throw StateError('species 表不存在 id=$speciesId');
    }
    final tagRows = await customSelect(
      'SELECT tag_id FROM species_tags WHERE species_id = ?',
      variables: [Variable.withInt(speciesId)],
      readsFrom: {attachedDatabase.speciesTags},
    ).get();
    final tags = <SpecialTag>[
      for (final tagRow in tagRows)
        if (SpecialTagMeta.fromDbId(tagRow.data['tag_id'] as String)
            case final tag?)
          tag,
    ]..sort((a, b) => a.index.compareTo(b.index));

    return SpeciesInfo(
      speciesId: row.id,
      nationalDex: row.nationalDex,
      generationId: row.generationId,
      genusZh: row.genusZhHans,
      genusEn: row.genusEn,
      tags: tags,
    );
  }

  /// 全部 species 的 id，按 national_dex 升序（详情页上一只/下一只切换用）。
  Future<List<int>> getAllSpeciesIds() async {
    final rows = await customSelect(
      'SELECT id FROM species ORDER BY national_dex ASC',
      readsFrom: {attachedDatabase.species},
    ).get();
    return [for (final row in rows) row.data['id'] as int];
  }

  /// 与 [queryPokemon] 相同条件的总数（分页用）。
  Future<int> countPokemon(FilterState f) async {
    final q = f.query.trim();
    if (q.isEmpty) {
      final (whereSql, variables) = _buildStructuredWhere(f);
      final row = await customSelect(
        'SELECT COUNT(*) AS c FROM species s $whereSql',
        variables: variables,
        readsFrom: {
          attachedDatabase.species,
          attachedDatabase.forms,
          attachedDatabase.formAppearances,
          attachedDatabase.formTypes,
          attachedDatabase.types,
          attachedDatabase.speciesDexNumbers,
          attachedDatabase.speciesTags,
        },
      ).getSingle();
      return row.data['c'] as int;
    }

    final hits = (await _getSearchIndex()).search(q);
    if (hits.isEmpty) return 0;
    if (!_hasStructuredFilter(f)) return hits.length;

    final (whereSql, variables) = _buildStructuredWhere(
      f,
      restrictSpeciesIds: [for (final h in hits) h.speciesId],
    );
    final row = await customSelect(
      'SELECT COUNT(*) AS c FROM species s $whereSql',
      variables: variables,
      readsFrom: {
        attachedDatabase.species,
        attachedDatabase.forms,
        attachedDatabase.formAppearances,
        attachedDatabase.formTypes,
        attachedDatabase.types,
        attachedDatabase.speciesDexNumbers,
        attachedDatabase.speciesTags,
      },
    ).getSingle();
    return row.data['c'] as int;
  }

  /// species 全部形态 + 各自属性（有序 CSV）+ 身高体重，按 form_order 排序。
  Future<List<FormSummary>> getForms(int speciesId) async {
    final rows = await customSelect(
      'SELECT f.id AS form_id, f.species_id, f.form_identifier, '
      '       f.form_name_zh, f.form_name_en, f.is_default, f.is_mega, '
      '       f.is_gmax, f.is_regional, f.artwork_asset, f.height, f.weight, '
      '       a.identifier AS appearance, a.name_zh, a.note_zh, '
      '       a.is_default AS default_appearance, a.artwork_asset AS picture, '
      '       atype.identifier AS type_override, '
      '       (SELECT GROUP_CONCAT(x.identifier, \',\') FROM ('
      '          SELECT t.identifier FROM form_types ft '
      '          JOIN types t ON t.id = ft.type_id '
      '          WHERE ft.form_id = f.id ORDER BY ft.slot ASC) AS x'
      '       ) AS type_ids_csv '
      'FROM forms f LEFT JOIN form_appearances a ON a.form_id = f.id '
      'LEFT JOIN types atype ON atype.id = a.type_id '
      'WHERE f.species_id = ? ORDER BY f.form_order, f.id, a.sort_order',
      variables: [Variable.withInt(speciesId)],
      readsFrom: {
        attachedDatabase.forms,
        attachedDatabase.formAppearances,
        attachedDatabase.formTypes,
        attachedDatabase.types,
      },
    ).get();
    return rows.groupListsBy((r) => r.read<int>('form_id')).values.map(
      (group) {
        final row = group.first;
        final height = row.data['height'] as int?;
        final weight = row.data['weight'] as int?;
        return FormSummary(
          formId: row.data['form_id'] as int,
          speciesId: row.data['species_id'] as int,
          formIdentifier: row.data['form_identifier'] as String?,
          formNameZh: row.data['form_name_zh'] as String,
          formNameEn: row.data['form_name_en'] as String,
          isDefault: (row.data['is_default'] as int) != 0,
          isMega: (row.data['is_mega'] as int) != 0,
          isGmax: (row.data['is_gmax'] as int) != 0,
          isRegional: (row.data['is_regional'] as int) != 0,
          artworkAsset: row.data['artwork_asset'] as String?,
          appearances: [
            for (final r in group)
              if (r.data['appearance'] != null)
                (
                  identifier: r.read<String>('appearance'),
                  nameZh: r.read<String>('name_zh'),
                  artworkAsset: r.read<String>('picture'),
                  isDefault: r.read<int>('default_appearance') != 0,
                  typeId: r.data['type_override'] as String?,
                  noteZh: r.data['note_zh'] as String?,
                ),
          ],
          typeIds: _typeIdsFromCsv(row.data['type_ids_csv'] as String?),
          heightM: height == null ? null : height / 10,
          weightKg: weight == null ? null : weight / 10,
        );
      },
    ).toList(growable: false);
  }

  /// 六项种族值（数据契约保证每形态 6 行齐全）。
  Future<StatBlock> getFormStats(int formId) async {
    final rows = await (select(attachedDatabase.formStats)
          ..where((tbl) => tbl.formId.equals(formId)))
        .get();
    int stat(String name) => rows
        .firstWhere(
          (r) => r.stat == name,
          orElse: () => throw StateError(
            'form_stats 缺少 form_id=$formId 的 $name 行',
          ),
        )
        .baseValue;
    return StatBlock(
      hp: stat('hp'),
      attack: stat('attack'),
      defense: stat('defense'),
      specialAttack: stat('special_attack'),
      specialDefense: stat('special_defense'),
      speed: stat('speed'),
    );
  }

  /// 形态特性（非隐藏在前，同槽位按 slot 排序），含双语说明。
  Future<List<AbilityRef>> getFormAbilities(int formId) async {
    final rows = await customSelect(
      'SELECT a.id, a.name_zh_hans, a.name_en, a.text_zh_hans, a.text_en, '
      '       fa.is_hidden '
      'FROM form_abilities fa JOIN abilities a ON a.id = fa.ability_id '
      'WHERE fa.form_id = ? '
      'ORDER BY fa.is_hidden ASC, fa.slot ASC',
      variables: [Variable.withInt(formId)],
      readsFrom: {
        attachedDatabase.formAbilities,
        attachedDatabase.abilities,
      },
    ).get();
    return rows
        .map(
          (row) => AbilityRef(
            id: row.data['id'] as int,
            nameZh: row.data['name_zh_hans'] as String,
            nameEn: row.data['name_en'] as String,
            isHidden: (row.data['is_hidden'] as int) != 0,
            descriptionZh: row.data['text_zh_hans'] as String?,
            descriptionEn: row.data['text_en'] as String?,
          ),
        )
        .toList(growable: false);
  }

  /// 全部语言图鉴文本，按 generation_id + version_id 排序（zh 优先交给 UI）。
  Future<List<FlavorEntry>> getFlavorTexts(int speciesId) async {
    final rows = await customSelect(
      'SELECT ft.version_id, v.identifier AS version_identifier, '
      '       v.name_zh_hans AS version_name_zh, v.name_en AS version_name_en, '
      '       v.generation_id, ft.language, ft.flavor_text '
      'FROM flavor_texts ft JOIN versions v ON v.id = ft.version_id '
      'WHERE ft.species_id = ? '
      'ORDER BY v.generation_id ASC, ft.version_id ASC',
      variables: [Variable.withInt(speciesId)],
      readsFrom: {attachedDatabase.flavorTexts, attachedDatabase.versions},
    ).get();
    return rows
        .map(
          (row) => FlavorEntry(
            versionId: row.data['version_id'] as int,
            versionIdentifier: row.data['version_identifier'] as String,
            versionNameZh: row.data['version_name_zh'] as String? ?? '',
            versionNameEn: row.data['version_name_en'] as String,
            generationId: row.data['generation_id'] as int,
            language: row.data['language'] as String,
            text: row.data['flavor_text'] as String,
          ),
        )
        .toList(growable: false);
  }

  /// 地区形态专属图鉴文本（data-contract §6：仅版本地区 == 地区形态的行），
  /// 排序与语言回退语义与 [getFlavorTexts] 一致；无文本返回空列表。
  Future<List<FlavorEntry>> getFormFlavorTexts(int formId) async {
    final rows = await customSelect(
      'SELECT ff.version_id, v.identifier AS version_identifier, '
      '       v.name_zh_hans AS version_name_zh, v.name_en AS version_name_en, '
      '       v.generation_id, ff.language, ff.flavor_text '
      'FROM form_flavor_texts ff JOIN versions v ON v.id = ff.version_id '
      'WHERE ff.form_id = ? '
      'ORDER BY v.generation_id ASC, ff.version_id ASC',
      variables: [Variable.withInt(formId)],
      readsFrom: {
        attachedDatabase.formFlavorTexts,
        attachedDatabase.versions,
      },
    ).get();
    return rows
        .map(
          (row) => FlavorEntry(
            versionId: row.data['version_id'] as int,
            versionIdentifier: row.data['version_identifier'] as String,
            versionNameZh: row.data['version_name_zh'] as String? ?? '',
            versionNameEn: row.data['version_name_en'] as String,
            generationId: row.data['generation_id'] as int,
            language: row.data['language'] as String,
            text: row.data['flavor_text'] as String,
          ),
        )
        .toList(growable: false);
  }

  /// 该形态在 pokemon_form_moves 中出现过的版本组（去重，世代新→旧）。
  ///
  /// 同组多版本时 zh 标签取去重并集（如"朱/紫"），无官方简中回退英文。
  Future<List<VersionGroupRef>> getFormVersionGroups(int formId) async {
    final rows = await customSelect(
      'SELECT pfm.version_group AS id, MAX(v.generation_id) AS generation_id, '
      '       GROUP_CONCAT(DISTINCT v.name_zh_hans) AS zh_csv, '
      '       GROUP_CONCAT(DISTINCT v.name_en) AS en_csv '
      'FROM pokemon_form_moves pfm '
      'JOIN versions v ON v.version_group = pfm.version_group '
      'WHERE pfm.form_id = ? '
      'GROUP BY pfm.version_group '
      'ORDER BY generation_id DESC',
      variables: [Variable.withInt(formId)],
      readsFrom: {
        attachedDatabase.pokemonFormMoves,
        attachedDatabase.versions,
      },
    ).get();
    return rows
        .map(
          (row) => VersionGroupRef(
            id: row.data['id'] as String,
            labelZh: _versionGroupLabel(
              row.data['zh_csv'] as String?,
              row.data['en_csv'] as String?,
            ),
            generationId: row.data['generation_id'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<List<TypeRef>> getTypes() async {
    final rows = await select(attachedDatabase.types).get();
    return rows
        .map((r) => TypeRef(id: r.identifier, nameZh: r.nameZhHans))
        .toList(growable: false);
  }

  Future<List<GenerationRef>> getGenerations() async {
    final rows = await (select(attachedDatabase.generations)
          ..orderBy([(g) => OrderingTerm.asc(g.id)]))
        .get();
    return rows
        .map(
          (r) => GenerationRef(id: r.id, identifier: r.identifier, region: r.region),
        )
        .toList(growable: false);
  }

  Future<List<PokedexRef>> getPokedexes() async {
    final rows = await (select(attachedDatabase.pokedexes)
          ..orderBy([(d) => OrderingTerm.asc(d.id)]))
        .get();
    return rows
        .map(
          (r) => PokedexRef(
            id: r.id,
            identifier: r.identifier,
            nameZh: r.nameZhHans,
            generationId: r.generationId,
          ),
        )
        .toList(growable: false);
  }

  // ---- 内部 ----

  bool _hasStructuredFilter(FilterState f) =>
      f.generations.isNotEmpty ||
      f.typeIds.isNotEmpty ||
      f.pokedexIds.isNotEmpty ||
      f.dexMin != null ||
      f.dexMax != null ||
      f.tags.isNotEmpty ||
      (f.genus != null && f.genus!.trim().isNotEmpty);

  /// 结构化筛选 WHERE 组合（世代 IN、属性匹配任意形态 any/all、
  /// 地区 EXISTS、编号范围、species_tags、图鉴分类 genus）。
  (String, List<Variable>) _buildStructuredWhere(
    FilterState f, {
    List<int>? restrictSpeciesIds,
  }) {
    final conditions = <String>[];
    final variables = <Variable>[];

    if (restrictSpeciesIds != null) {
      // speciesId 均为整数，直接拼接字面量 IN 避免命中 SQLite 参数个数上限。
      conditions.add('s.id IN (${restrictSpeciesIds.join(', ')})');
    }

    if (f.generations.isNotEmpty) {
      conditions.add(
        's.generation_id IN (${_placeholders(f.generations.length)})',
      );
      variables.addAll(f.generations.map(Variable.withInt));
    }

    if (f.typeIds.isNotEmpty) {
      final (matches, args) = _matchingTypeForms(f);
      conditions.add('s.id IN (SELECT species_id FROM ($matches))');
      variables.addAll(args);
    }

    if (f.pokedexIds.isNotEmpty) {
      conditions.add(
        'EXISTS (SELECT 1 FROM species_dex_numbers d '
        'WHERE d.species_id = s.id AND '
        'd.pokedex_id IN (${_placeholders(f.pokedexIds.length)}))',
      );
      variables.addAll(f.pokedexIds.map(Variable.withInt));
    }

    if (f.dexMin != null) {
      conditions.add('s.national_dex >= ?');
      variables.add(Variable.withInt(f.dexMin!));
    }
    if (f.dexMax != null) {
      conditions.add('s.national_dex <= ?');
      variables.add(Variable.withInt(f.dexMax!));
    }

    for (final tag in f.tags) {
      conditions.add(
        'EXISTS (SELECT 1 FROM species_tags st '
        'WHERE st.species_id = s.id AND st.tag_id = ?)',
      );
      variables.add(Variable.withString(tag.dbId));
    }

    final genus = f.genus?.trim();
    if (genus != null && genus.isNotEmpty) {
      conditions.add('(s.genus_zh_hans = ? OR s.genus_en = ?)');
      variables
        ..add(Variable.withString(genus))
        ..add(Variable.withString(genus));
    }

    return (
      conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}',
      variables,
    );
  }

  /// 计数、筛选和命中提示共用同一组候选。外观覆盖的是整个单属性，
  /// 因此不能在 all 模式下与基础属性或另一外观拼成双属性。
  (String, List<Variable>) _matchingTypeForms(FilterState f) {
    final slots = _placeholders(f.typeIds.length);
    final args = f.typeIds.map(Variable.withString).toList();
    const base = 'SELECT fm.species_id, fm.form_name_zh, fm.form_order '
        'FROM forms fm JOIN form_types ft ON ft.form_id = fm.id '
        'JOIN types t ON t.id = ft.type_id ';
    final forms = '${base}WHERE t.identifier IN ($slots) GROUP BY fm.id';
    if (f.typeMatchMode == TypeMatchMode.all && f.typeIds.length > 1) {
      return (
        '$forms HAVING COUNT(DISTINCT ft.type_id) = ?',
        [...args, Variable.withInt(f.typeIds.length)],
      );
    }
    return (
      '$forms UNION ALL '
          'SELECT fm.species_id, a.name_zh, a.sort_order '
          'FROM form_appearances a JOIN forms fm ON fm.id = a.form_id '
          'JOIN types t ON t.id = a.type_id WHERE t.identifier IN ($slots)',
      [...args, ...args],
    );
  }

  /// 当属性筛选命中了「默认形态不含所选属性、但特殊形态命中」的宝可梦时，
  /// 在尚无 matchHint 时补上「形态：…」轻提示。
  Future<List<PokemonSummary>> _attachAltFormTypeHints(
    List<PokemonSummary> items,
    FilterState f,
  ) async {
    if (f.typeIds.isEmpty || items.isEmpty) return items;

    bool defaultMatches(PokemonSummary s) => switch (f.typeMatchMode) {
          TypeMatchMode.any => f.typeIds.any(s.typeIds.contains),
          TypeMatchMode.all => f.typeIds.every(s.typeIds.contains),
        };

    final needIds = <int>[
      for (final item in items)
        if (item.matchHint == null && !defaultMatches(item)) item.speciesId,
    ];
    if (needIds.isEmpty) return items;

    final (matches, variables) = _matchingTypeForms(f);
    final rows = await customSelect(
      'SELECT species_id, form_name_zh FROM ($matches) '
      'WHERE species_id IN (${needIds.join(', ')}) '
      'ORDER BY species_id, form_order',
      variables: variables,
      readsFrom: {
        attachedDatabase.forms,
        attachedDatabase.formAppearances,
        attachedDatabase.formTypes,
        attachedDatabase.types,
      },
    ).get();
    final formNameBySpecies = <int, String>{};
    for (final row in rows) {
      final sid = row.data['species_id'] as int;
      formNameBySpecies.putIfAbsent(
        sid,
        () => row.data['form_name_zh'] as String,
      );
    }
    if (formNameBySpecies.isEmpty) return items;

    return [
      for (final item in items)
        if (item.matchHint == null && formNameBySpecies[item.speciesId] != null)
          item.copyWith(matchHint: '形态：${formNameBySpecies[item.speciesId]}')
        else
          item,
    ];
  }

  PokemonSummary _mapPokemonSummary(QueryRow row) => PokemonSummary(
        speciesId: row.data['species_id'] as int,
        nationalDex: row.data['national_dex'] as int,
        nameZh: row.data['name_zh_hans'] as String,
        nameEn: row.data['name_en'] as String,
        nameJa: row.data['name_ja'] as String,
        typeIds: _typeIdsFromCsv(row.data['type_ids_csv'] as String?),
        thumbAsset: row.data['thumb_asset'] as String?,
        generationId: row.data['generation_id'] as int,
        isLegendary: (row.data['is_legendary'] as int) != 0,
        isMythical: (row.data['is_mythical'] as int) != 0,
        isUltraBeast: (row.data['is_ultra_beast'] as int) != 0,
      );
}

/// 学习集与招式详情。
@DriftAccessor()
class MoveDao extends DatabaseAccessor<PokedexDatabase> with _$MoveDaoMixin {
  MoveDao(super.attachedDatabase);

  /// 指定版本组的学习集：JOIN moves + types 一次取回全部条目，
  /// 按 (method 组序 level_up→machine→tutor→egg→other, level, move_id) 排序。
  ///
  /// [methods] 为 null 或空集合时表示不过滤学习方式。
  Future<List<MoveEntry>> getLearnset(
    int formId,
    String versionGroup, {
    Set<String>? methods,
  }) async {
    final filter = (methods == null || methods.isEmpty)
        ? ''
        : ' AND pfm.method IN (${_placeholders(methods.length)})';
    final variables = <Variable>[
      Variable.withInt(formId),
      Variable.withString(versionGroup),
      if (methods != null && methods.isNotEmpty)
        ...methods.map(Variable.withString),
    ];
    final rows = await customSelect(
      'SELECT pfm.method, pfm.level, m.id AS move_id, m.name_zh_hans, '
      '       m.name_en, t.identifier AS type_id, m.damage_class, m.power, '
      '       m.pp, m.accuracy '
      'FROM pokemon_form_moves pfm '
      'JOIN moves m ON m.id = pfm.move_id '
      'JOIN types t ON t.id = m.type_id '
      'WHERE pfm.form_id = ? AND pfm.version_group = ?$filter',
      variables: variables,
      readsFrom: {
        attachedDatabase.pokemonFormMoves,
        attachedDatabase.moves,
        attachedDatabase.types,
      },
    ).get();
    final entries = rows
        .map(
          (row) => MoveEntry(
            moveId: row.data['move_id'] as int,
            nameZh: row.data['name_zh_hans'] as String,
            nameEn: row.data['name_en'] as String,
            typeId: row.data['type_id'] as String,
            damageClass: row.data['damage_class'] as String,
            power: row.data['power'] as int?,
            pp: row.data['pp'] as int?,
            accuracy: row.data['accuracy'] as int?,
            level: row.data['level'] as int?,
            method: row.data['method'] as String,
            versionGroup: versionGroup,
          ),
        )
        .toList();
    entries.sort(_learnsetComparator);
    return entries;
  }

  Future<MoveDetail?> getMoveDetail(int moveId) async {
    final row = await customSelect(
      'SELECT m.id, m.name_zh_hans, m.name_en, m.name_ja, '
      '       t.identifier AS type_id, m.damage_class, m.power, m.pp, '
      '       m.accuracy, m.priority, m.effect_chance, m.effect_en, '
      '       m.flavor_zh_hans, m.generation_id '
      'FROM moves m JOIN types t ON t.id = m.type_id WHERE m.id = ?',
      variables: [Variable.withInt(moveId)],
      readsFrom: {attachedDatabase.moves, attachedDatabase.types},
    ).getSingleOrNull();
    if (row == null) return null;
    return MoveDetail(
      id: row.data['id'] as int,
      nameZh: row.data['name_zh_hans'] as String,
      nameEn: row.data['name_en'] as String,
      nameJa: row.data['name_ja'] as String,
      typeId: row.data['type_id'] as String,
      damageClass: row.data['damage_class'] as String,
      power: row.data['power'] as int?,
      pp: row.data['pp'] as int?,
      accuracy: row.data['accuracy'] as int?,
      priority: row.data['priority'] as int,
      effectChance: row.data['effect_chance'] as int?,
      effectEn: row.data['effect_en'] as String?,
      flavorZh: row.data['flavor_zh_hans'] as String?,
      generationId: row.data['generation_id'] as int,
    );
  }

  static int _methodRank(String method) => switch (method) {
        'level_up' => 0,
        'machine' => 1,
        'tutor' => 2,
        'egg' => 3,
        _ => 4,
      };

  static int _learnsetComparator(MoveEntry a, MoveEntry b) {
    final byMethod =
        _methodRank(a.method).compareTo(_methodRank(b.method));
    if (byMethod != 0) return byMethod;
    final byLevel =
        (a.level ?? 1 << 30).compareTo(b.level ?? 1 << 30);
    if (byLevel != 0) return byLevel;
    return a.moveId.compareTo(b.moveId);
  }
}

/// 进化链查询（树形组装在 repository 侧完成）。
@DriftAccessor()
class EvolutionDao extends DatabaseAccessor<PokedexDatabase>
    with _$EvolutionDaoMixin {
  EvolutionDao(super.attachedDatabase);

  /// species 所属进化链 id；无链返回 null。
  Future<int?> getEvolutionChainId(int speciesId) async {
    final row = await customSelect(
      'SELECT evolution_chain_id AS cid FROM species WHERE id = ?',
      variables: [Variable.withInt(speciesId)],
      readsFrom: {attachedDatabase.species},
    ).getSingleOrNull();
    return row?.data['cid'] as int?;
  }

  /// 一条链的全部进化边，附带 to 端形态展示信息（形态名、属性、缩略图/立绘）。
  Future<List<EvolutionEdgeData>> getChainEdges(int chainId) async {
    final rows = await customSelect(
      'SELECT e.chain_id, e.from_species_id, e.to_species_id, '
      '       e.from_form_id, e.to_form_id, e.trigger, '
      '       e.min_level, e.min_steps, e.version_group, '
      '       e.item, e.held_item, e.known_move, '
      '       e.known_move_type, e.location, e.region, e.time_of_day, '
      '       e.gender, e.min_happiness, e.min_affection, e.min_beauty, '
      '       e.relative_physical_stats, e.party_species, e.party_type, '
      '       e.trade_species, e.needs_overworld_rain, e.turn_upside_down, '
      '       ts.national_dex AS to_national_dex, '
      '       ts.name_zh_hans AS to_name_zh, '
      '       tf.form_name_zh AS to_form_name_zh, '
      '       tf.is_default AS to_is_default, '
      '       tf.is_regional AS to_is_regional, '
      '       COALESCE(tf.thumb_asset, tf.artwork_asset) AS to_thumb_asset, '
      "       (SELECT GROUP_CONCAT(x.identifier, ',') FROM ("
      '          SELECT t.identifier FROM form_types ft '
      '          JOIN types t ON t.id = ft.type_id '
      '          WHERE ft.form_id = e.to_form_id ORDER BY ft.slot ASC) AS x'
      '       ) AS to_type_ids_csv '
      'FROM evolution_edges e '
      'JOIN species ts ON ts.id = e.to_species_id '
      'JOIN forms tf ON tf.id = e.to_form_id '
      'WHERE e.chain_id = ? '
      'ORDER BY tf.is_default DESC, e.to_species_id ASC, tf.form_order ASC, '
      '         e.to_form_id ASC',
      variables: [Variable.withInt(chainId)],
      readsFrom: {
        attachedDatabase.evolutionEdges,
        attachedDatabase.species,
        attachedDatabase.forms,
        attachedDatabase.formTypes,
        attachedDatabase.types,
      },
    ).get();
    return rows
        .map(
          (row) => EvolutionEdgeData(
            chainId: row.data['chain_id'] as int,
            fromSpeciesId: row.data['from_species_id'] as int?,
            toSpeciesId: row.data['to_species_id'] as int,
            fromFormId: row.data['from_form_id'] as int?,
            toFormId: row.data['to_form_id'] as int,
            trigger: row.data['trigger'] as String,
            toNationalDex: row.data['to_national_dex'] as int,
            toNameZh: row.data['to_name_zh'] as String,
            toFormNameZh: row.data['to_form_name_zh'] as String,
            toIsDefaultForm: (row.data['to_is_default'] as int) != 0,
            toIsRegional: (row.data['to_is_regional'] as int) != 0,
            toTypeIds: _typeIdsFromCsv(row.data['to_type_ids_csv'] as String?),
            toThumbAsset: row.data['to_thumb_asset'] as String?,
            minLevel: row.data['min_level'] as int?,
            minSteps: row.data['min_steps'] as int?,
            versionGroup: row.data['version_group'] as String?,
            item: row.data['item'] as String?,
            heldItem: row.data['held_item'] as String?,
            knownMove: row.data['known_move'] as String?,
            knownMoveType: row.data['known_move_type'] as String?,
            location: row.data['location'] as String?,
            region: row.data['region'] as String?,
            timeOfDay: row.data['time_of_day'] as String?,
            gender: row.data['gender'] as String?,
            minHappiness: row.data['min_happiness'] as int?,
            minAffection: row.data['min_affection'] as int?,
            minBeauty: row.data['min_beauty'] as int?,
            relativePhysicalStats:
                row.data['relative_physical_stats'] as String?,
            partySpecies: row.data['party_species'] as String?,
            partyType: row.data['party_type'] as String?,
            tradeSpecies: row.data['trade_species'] as String?,
            needsRain: (row.data['needs_overworld_rain'] as int) != 0,
            turnUpsideDown: (row.data['turn_upside_down'] as int) != 0,
          ),
        )
        .toList(growable: false);
  }
}

/// meta 键值表读取（schema 版本比对等）。
@DriftAccessor()
class MetaDao extends DatabaseAccessor<PokedexDatabase> with _$MetaDaoMixin {
  MetaDao(super.attachedDatabase);

  Future<String?> getMetaValue(String key) async {
    final row = await (select(attachedDatabase.meta)
          ..where((tbl) => tbl.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }
}

// ---- 文件内共享的小工具 ----

String _placeholders(int count) => List.filled(count, '?').join(', ');

/// queryPokemon / getPokemonSummaries 共用的列表 SELECT 形状
/// （species 基本列 + 默认形态 thumb + 默认形态属性有序 CSV）。
const String _summarySelectShape = 'SELECT s.id AS species_id, s.national_dex, '
    's.name_zh_hans, s.name_en, s.name_ja, s.generation_id, s.is_legendary, '
    's.is_mythical, s.is_ultra_beast, df.thumb_asset, '
    "(SELECT GROUP_CONCAT(x.identifier, ',') FROM ("
    'SELECT t.identifier FROM form_types ft '
    'JOIN types t ON t.id = ft.type_id '
    'WHERE ft.form_id = df.id ORDER BY ft.slot ASC) AS x) AS type_ids_csv';

List<String> _typeIdsFromCsv(String? csv) =>
    csv == null || csv.isEmpty ? const <String>[] : csv.split(',');

String _versionGroupLabel(String? zhCsv, String? enCsv) {
  var names = (zhCsv ?? '')
      .split(',')
      .where((name) => name.isNotEmpty)
      .toSet()
      .toList();
  if (names.isEmpty) {
    names = (enCsv ?? '').split(',').where((name) => name.isNotEmpty).toSet().toList();
  }
  return names.join('/');
}
