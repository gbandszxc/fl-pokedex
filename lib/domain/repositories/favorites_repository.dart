/// 用户个人数据仓储（architecture.md §4，签名逐字锁死）。
abstract class FavoritesRepository {
  Stream<List<int>> watchFavoriteSpeciesIds();

  Future<void> toggleFavorite(int speciesId);

  /// 按最后一次浏览时间从新到旧返回去重后的 speciesId。
  Stream<List<int>> watchRecentSpeciesIds();

  /// 上限 30，去重取最新。
  Future<void> addRecent(int speciesId);
}
