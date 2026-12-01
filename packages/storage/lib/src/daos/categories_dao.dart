import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/library.dart';

part 'categories_dao.g.dart';

/// Library categories and novel membership. Removals are tombstones so they sync.
@DriftAccessor(tables: [Category, NovelCategory])
class CategoriesDao extends DatabaseAccessor<AppDatabase> with _$CategoriesDaoMixin {
  CategoriesDao(super.db);

  Stream<List<CategoryRow>> watchCategories() => (select(category)
        ..where((c) => c.deletedAt.isNull())
        ..orderBy([(c) => OrderingTerm.asc(c.sort)]))
      .watch();

  Future<String> createCategory(String name, {bool excludeFromUpdates = false}) => transaction(() async {
        final now = db.now();
        final maxSort = await (selectOnly(category)
              ..addColumns([category.sort.max()])
              ..where(category.deletedAt.isNull()))
            .map((r) => r.read(category.sort.max()))
            .getSingle();
        final id = db.newId();
        await into(category).insert(CategoryCompanion.insert(
          id: id,
          name: name.trim(),
          sort: (maxSort ?? -1) + 1,
          excludeFromUpdates: Value(excludeFromUpdates),
          createdAt: now,
          updatedAt: now,
        ));
        return id;
      });

  /// The id of the category named [name] (ignoring case and surrounding spaces), creating it if there is none.
  Future<String> ensureCategory(String name) => transaction(() async {
        final wanted = name.trim().toLowerCase();
        final all = await (select(category)..where((c) => c.deletedAt.isNull())).get();
        for (final c in all) {
          if (c.name.trim().toLowerCase() == wanted) return c.id;
        }
        return createCategory(name);
      });

  Future<void> setExcludeFromUpdates(String id, bool exclude) =>
      (update(category)..where((c) => c.id.equals(id)))
          .write(CategoryCompanion(excludeFromUpdates: Value(exclude), updatedAt: Value(db.now())));

  /// The names of the novel's categories, in category order.
  Stream<List<String>> watchCategoryNamesOf(String novelId) => customSelect(
        'SELECT c.name AS name FROM novel_category nc JOIN category c ON c.id = nc.category_id '
        'WHERE nc.novel_id = ? AND nc.deleted_at IS NULL AND c.deleted_at IS NULL ORDER BY c.sort',
        variables: [Variable.withString(novelId)],
        readsFrom: {novelCategory, category},
      ).watch().map((rows) => [for (final r in rows) r.read<String>('name')]);

  /// How many novels are in the category.
  Future<int> countNovels(String id) async {
    final n = novelCategory.novelId.count();
    final row = await (selectOnly(novelCategory)
          ..addColumns([n])
          ..where(novelCategory.categoryId.equals(id) & novelCategory.deletedAt.isNull()))
        .getSingle();
    return row.read(n) ?? 0;
  }

  /// The novel is in at least one category that is left out of library updates.
  Future<bool> isNovelExcluded(String novelId) async {
    final row = await customSelect(
      'SELECT COUNT(*) AS n FROM novel_category nc JOIN category c ON c.id = nc.category_id '
      'WHERE nc.novel_id = ? AND nc.deleted_at IS NULL AND c.deleted_at IS NULL AND c.exclude_from_updates = 1',
      variables: [Variable.withString(novelId)],
    ).getSingle();
    return row.read<int>('n') > 0;
  }

  Future<void> renameCategory(String id, String name) =>
      (update(category)..where((c) => c.id.equals(id)))
          .write(CategoryCompanion(name: Value(name.trim()), updatedAt: Value(db.now())));

  /// Sets the order to [orderedIds].
  Future<void> reorderCategories(List<String> orderedIds) => batch((b) {
        final now = db.now();
        for (var i = 0; i < orderedIds.length; i++) {
          b.update(category, CategoryCompanion(sort: Value(i), updatedAt: Value(now)),
              where: (c) => c.id.equals(orderedIds[i]));
        }
      });

  Future<void> deleteCategory(String id) => transaction(() async {
        final now = db.now();
        await (update(category)..where((c) => c.id.equals(id)))
            .write(CategoryCompanion(deletedAt: Value(now), updatedAt: Value(now)));
        await (update(novelCategory)..where((nc) => nc.categoryId.equals(id) & nc.deletedAt.isNull()))
            .write(NovelCategoryCompanion(deletedAt: Value(now), updatedAt: Value(now)));
      });

  Future<Set<String>> categoriesOf(String novelId) async => (await (select(novelCategory)
            ..where((nc) => nc.novelId.equals(novelId) & nc.deletedAt.isNull()))
          .get())
      .map((nc) => nc.categoryId)
      .toSet();

  /// Makes [categoryIds] exactly the novel's categories.
  Future<void> setNovelCategories(String novelId, Set<String> categoryIds) => transaction(() async {
        final now = db.now();
        final current = await categoriesOf(novelId);
        await batch((b) {
          for (final id in categoryIds.difference(current)) {
            final row = NovelCategoryCompanion.insert(novelId: novelId, categoryId: id, updatedAt: now);
            b.insert(novelCategory, row,
                onConflict: DoUpdate((_) => NovelCategoryCompanion(deletedAt: const Value(null), updatedAt: Value(now))));
          }
          for (final id in current.difference(categoryIds)) {
            b.update(novelCategory, NovelCategoryCompanion(deletedAt: Value(now), updatedAt: Value(now)),
                where: (nc) => nc.novelId.equals(novelId) & nc.categoryId.equals(id));
          }
        });
      });
}
