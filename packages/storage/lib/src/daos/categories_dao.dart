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

  Future<String> createCategory(String name) => transaction(() async {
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
          createdAt: now,
          updatedAt: now,
        ));
        return id;
      });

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
