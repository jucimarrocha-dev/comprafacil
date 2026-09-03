import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/painting.dart' show FileImage;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/app_database.dart';
import 'lww.dart';

/// Motor de sincronização offline-first.
///
/// - PUSH: registros com `isDirty = true` sobem via upsert; flag é limpa.
/// - PULL: registros remotos com `updated_at > lastSyncAt` descem;
///   conflitos resolvidos por last-write-wins (updatedAt mais recente vence).
/// - REALTIME: mudanças da família chegam por subscription e aplicam
///   o mesmo upsert local do pull.
/// - FOTOS: sobem para o bucket `product-photos/<family_id>/<product_id>.jpg`
///   no push e são baixadas no pull quando o produto remoto é mais novo.
class SyncService {
  SyncService({
    required this.db,
    required this.client,
    required this.prefs,
    required this.familyId,
  });

  final AppDatabase db;
  final SupabaseClient client;
  final SharedPreferences prefs;
  final String familyId;

  RealtimeChannel? _channel;

  /// Falha de um bloco que não interrompe o sync (lembretes, preços
  /// comunitários). Fica aqui para a tela de diagnóstico poder mostrar —
  /// antes esses erros sumiam e a única pista era um dado que nunca
  /// chegava ao servidor.
  String? lastSyncError;

  String get _lastSyncKey => 'lastSyncAt_$familyId';

  Future<void> syncNow() async {
    await _push();
    await _pull();
  }

  // ===================== PUSH =====================

  Future<void> _push() async {
    final nowIso = DateTime.now().toUtc().toIso8601String();

    // Categorias: poucas e sem flag — upsert sempre (ids canônicos).
    final cats = await db.select(db.categories).get();
    if (cats.isNotEmpty) {
      await client.from('categories').upsert([
        for (final c in cats)
          {
            'id': c.id,
            'family_id': familyId,
            'name': c.name,
            'icon': c.icon,
            'aisle_order': c.aisleOrder,
            'updated_at': nowIso,
          },
      ]);
    }

    final dirtyProducts = await (db.select(db.products)
          ..where((t) => t.isDirty.equals(true)))
        .get();
    if (dirtyProducts.isNotEmpty) {
      await client
          .from('products')
          .upsert([for (final p in dirtyProducts) _productOut(p)]);
      // Fotos: upload + grava o path no photo_url remoto (update separado
      // para nunca apagar a foto remota de quem não tem foto local).
      for (final p in dirtyProducts) {
        final path = p.photoPath;
        if (path == null || !File(path).existsSync()) continue;
        final storagePath = '$familyId/${p.id}.jpg';
        try {
          await client.storage.from('product-photos').uploadBinary(
                storagePath,
                await File(path).readAsBytes(),
                fileOptions:
                    const FileOptions(upsert: true, contentType: 'image/jpeg'),
              );
          await client
              .from('products')
              .update({'photo_url': storagePath}).eq('id', p.id);
        } catch (_) {
          // Foto fica para o próximo sync; dados já subiram.
        }
      }
      await (db.update(db.products)
            ..where((t) => t.id.isIn([for (final p in dirtyProducts) p.id])))
          .write(const ProductsCompanion(isDirty: Value(false)));
    }

    final dirtyStores = await (db.select(db.stores)
          ..where((t) => t.isDirty.equals(true)))
        .get();
    if (dirtyStores.isNotEmpty) {
      await client
          .from('stores')
          .upsert([for (final s in dirtyStores) _storeOut(s)]);
      await (db.update(db.stores)
            ..where((t) => t.id.isIn([for (final s in dirtyStores) s.id])))
          .write(const StoresCompanion(isDirty: Value(false)));
    }

    final dirtyLists = await (db.select(db.shoppingLists)
          ..where((t) => t.isDirty.equals(true)))
        .get();
    if (dirtyLists.isNotEmpty) {
      await client
          .from('shopping_lists')
          .upsert([for (final l in dirtyLists) _listOut(l)]);
      await (db.update(db.shoppingLists)
            ..where((t) => t.id.isIn([for (final l in dirtyLists) l.id])))
          .write(const ShoppingListsCompanion(isDirty: Value(false)));
    }

    final dirtyItems = await (db.select(db.listItems)
          ..where((t) => t.isDirty.equals(true)))
        .get();
    if (dirtyItems.isNotEmpty) {
      await client
          .from('list_items')
          .upsert([for (final i in dirtyItems) _itemOut(i)]);
      await (db.update(db.listItems)
            ..where((t) => t.id.isIn([for (final i in dirtyItems) i.id])))
          .write(const ListItemsCompanion(isDirty: Value(false)));
    }

    final dirtyInventory = await (db.select(db.inventoryItems)
          ..where((t) => t.isDirty.equals(true)))
        .get();
    if (dirtyInventory.isNotEmpty) {
      await client
          .from('inventory_items')
          .upsert([for (final i in dirtyInventory) _inventoryOut(i)]);
      await (db.update(db.inventoryItems)
            ..where(
                (t) => t.id.isIn([for (final i in dirtyInventory) i.id])))
          .write(const InventoryItemsCompanion(isDirty: Value(false)));
    }

    final dirtyPrices = await (db.select(db.priceRecords)
          ..where((t) => t.isDirty.equals(true)))
        .get();
    if (dirtyPrices.isNotEmpty) {
      await client.from('price_records').upsert([
        for (final p in dirtyPrices)
          {
            'id': p.id,
            'family_id': familyId,
            'product_id': p.productId,
            'price': p.price,
            'store_name': p.storeName,
            'store_id': p.storeId,
            'date': p.date.toUtc().toIso8601String(),
            // Cursor do sync — separado da data da compra.
            'updated_at': (p.updatedAt ?? p.date).toUtc().toIso8601String(),
          },
      ]);
      // Comparador comunitário: publica preços ANÔNIMOS (barcode + mercado
      // + preço) para todos os usuários do app. Upsert pelo id = idempotente.
      final communityRows = <Map<String, dynamic>>[];
      for (final p in dirtyPrices) {
        final store = p.storeName;
        if (store == null || store.isEmpty || p.price <= 0) continue;
        final product = await (db.select(db.products)
              ..where((t) => t.id.equals(p.productId)))
            .getSingleOrNull();
        final barcode = product?.barcode;
        if (product == null || barcode == null || barcode.isEmpty) continue;
        communityRows.add({
          'id': p.id,
          'barcode': barcode,
          'product_name': product.name,
          'store_name': store,
          'price': p.price,
          'created_at': p.date.toUtc().toIso8601String(),
        });
      }
      if (communityRows.isNotEmpty) {
        try {
          await client.from('community_prices').upsert(communityRows);
        } catch (e) {
          // Opcional: preços da família já subiram. Mas registra, senão é
          // mais um caminho que falha para sempre sem ninguém notar.
          lastSyncError = 'preços comunitários: $e';
        }
      }

      await (db.update(db.priceRecords)
            ..where((t) => t.id.isIn([for (final p in dirtyPrices) p.id])))
          .write(const PriceRecordsCompanion(isDirty: Value(false)));
    }

    // Lembretes server-side. Protocolo:
    // 1. PULL: o servidor é dono do estado de disparo (cron desativa únicos
    //    e avança recorrentes) — adota o que tiver updated_at mais novo.
    //    Lembrete remoto que não existe aqui é ADOTADO, não apagado: o
    //    banco local nasce vazio a cada reinstalação.
    // 2. PUSH: sobe tudo, inclusive os tombstones (deleted_at) — é assim
    //    que a exclusão viaja. Nunca apagamos linha remota por ausência.
    final userId = client.auth.currentUser?.id;
    if (userId != null) {
      try {
        // ----- PULL (last-write-wins) -----
        final remote =
            await client.from('reminders').select().eq('user_id', userId);
        final localAll = await db.reminderDao.getAllIncludingDeleted();
        final localById = {for (final r in localAll) r.id: r};
        // Guarda o carimbo remoto para o push não sobrescrever algo mais
        // novo que o servidor acabou de escrever.
        final remoteStamps = <String, DateTime>{};
        for (final row in remote) {
          final id = row['id'] as String;
          final local = localById[id];
          final remoteUpdated = row['updated_at'] != null
              ? DateTime.parse(row['updated_at'] as String).toLocal()
              : DateTime.fromMillisecondsSinceEpoch(0);
          remoteStamps[id] = remoteUpdated;
          final remoteDeleted = _dt(row['deleted_at']);

          if (local == null) {
            // Desconhecido aqui: veio de outro aparelho ou o app foi
            // reinstalado. Adota. (Antes isto caía no prune e apagava
            // os lembretes do servidor.)
            if (remoteDeleted != null) continue; // já excluído lá
            await db.reminderDao.upsertReminder(
              RemindersCompanion.insert(
                id: id,
                title: row['title'] as String,
                nextDate:
                    DateTime.parse(row['next_date'] as String).toLocal(),
                repeatDays: Value(row['repeat_days'] as int?),
                enabled: Value(row['enabled'] as bool? ?? true),
                createdAt: remoteUpdated,
                updatedAt: Value(remoteUpdated),
              ),
            );
            continue;
          }

          if (remoteWins(
            localUpdatedAt: local.updatedAt,
            remoteUpdatedAt: remoteUpdated,
          )) {
            await db.reminderDao.updateReminder(
              local.id,
              RemindersCompanion(
                title: Value(row['title'] as String),
                nextDate: Value(
                  DateTime.parse(row['next_date'] as String).toLocal(),
                ),
                repeatDays: Value(row['repeat_days'] as int?),
                enabled: Value(row['enabled'] as bool? ?? true),
                deletedAt: Value(remoteDeleted),
                updatedAt: Value(remoteUpdated),
              ),
            );
          }
        }

        // ----- PUSH (inclui tombstones) -----
        //
        // Só sobe o que é mais novo que o remoto. Antes o push era cego e
        // ressuscitava o que o servidor tinha acabado de desligar: ao
        // disparar um lembrete único o cron marca enabled=false, e o app
        // mandava enabled=true de volta com carimbo antigo — o lembrete
        // tocava de novo no minuto seguinte.
        final all = await db.reminderDao.getAllIncludingDeleted();
        bool aindaNaoSubiuOuEMaisNovo(Reminder r) {
          final remoto = remoteStamps[r.id];
          if (remoto == null) return true; // não existe no servidor
          return (r.updatedAt ?? r.createdAt).isAfter(remoto);
        }

        final aEnviar = all.where(aindaNaoSubiuOuEMaisNovo).toList();
        if (aEnviar.isNotEmpty) {
          await client.from('reminders').upsert([
            for (final r in aEnviar)
              {
                'id': r.id,
                'user_id': userId,
                'family_id': familyId,
                'title': r.title,
                'next_date': r.nextDate.toUtc().toIso8601String(),
                'repeat_days': r.repeatDays,
                'enabled': r.enabled,
                'deleted_at': r.deletedAt?.toUtc().toIso8601String(),
                'updated_at':
                    (r.updatedAt ?? r.createdAt).toUtc().toIso8601String(),
              },
          ]);
        }
      } catch (e) {
        // Este bloco NÃO derruba o sync: lembrete é secundário perto de
        // listas e estoque. Mas engolir o erro custou caro — quando o
        // servidor ficou sem `deleted_at`, o sintoma foi uma tabela vazia
        // sem nenhuma mensagem, e levou horas para achar. Agora fica
        // registrado e aparece no diagnóstico.
        lastSyncError = 'lembretes: $e';
      }
    }

    final dirtyBudgets = await (db.select(db.monthlyBudgets)
          ..where((t) => t.isDirty.equals(true)))
        .get();
    if (dirtyBudgets.isNotEmpty) {
      await client.from('monthly_budgets').upsert([
        for (final b in dirtyBudgets)
          {
            'id': b.id,
            'family_id': familyId,
            'year': b.year,
            'month': b.month,
            'limit_value': b.limitValue,
            'updated_at': (b.updatedAt ?? DateTime.now())
                .toUtc()
                .toIso8601String(),
          },
      ]);
      await (db.update(db.monthlyBudgets)
            ..where((t) => t.id.isIn([for (final b in dirtyBudgets) b.id])))
          .write(const MonthlyBudgetsCompanion(isDirty: Value(false)));
    }
  }

  Map<String, dynamic> _productOut(Product p) => {
        'id': p.id,
        'family_id': familyId,
        'name': p.name,
        'brand': p.brand,
        'category_id': p.categoryId,
        'barcode': p.barcode,
        'notes': p.notes,
        'default_unit': p.defaultUnit,
        'package_quantity': p.packageQuantity,
        'package_unit': p.packageUnit,
        'created_at': p.createdAt.toUtc().toIso8601String(),
        'updated_at': p.updatedAt.toUtc().toIso8601String(),
        'deleted_at': p.deletedAt?.toUtc().toIso8601String(),
      };

  Map<String, dynamic> _storeOut(Store s) => {
        'id': s.id,
        'family_id': familyId,
        'name': s.name,
        'chain': s.chain,
        'address': s.address,
        'cnpj': s.cnpj,
        'lat': s.lat,
        'lng': s.lng,
        'created_at': s.createdAt.toUtc().toIso8601String(),
        'updated_at': s.updatedAt.toUtc().toIso8601String(),
        'deleted_at': s.deletedAt?.toUtc().toIso8601String(),
      };

  Map<String, dynamic> _listOut(ShoppingList l) => {
        'id': l.id,
        'family_id': familyId,
        'name': l.name,
        'budget': l.budget,
        'store_name': l.storeName,
        'store_id': l.storeId,
        'status': l.status.index,
        'created_at': l.createdAt.toUtc().toIso8601String(),
        'updated_at': l.updatedAt.toUtc().toIso8601String(),
        'completed_at': l.completedAt?.toUtc().toIso8601String(),
        'deleted_at': l.deletedAt?.toUtc().toIso8601String(),
      };

  Map<String, dynamic> _itemOut(ListItem i) => {
        'id': i.id,
        'family_id': familyId,
        'list_id': i.listId,
        'product_id': i.productId,
        'quantity': i.quantity,
        'unit_price': i.unitPrice,
        'is_checked': i.isChecked,
        'note': i.note,
        'sort_order': i.sortOrder,
        'created_at': i.createdAt.toUtc().toIso8601String(),
        'updated_at': i.updatedAt.toUtc().toIso8601String(),
        'deleted_at': i.deletedAt?.toUtc().toIso8601String(),
      };

  Map<String, dynamic> _inventoryOut(InventoryItem i) => {
        'id': i.id,
        'family_id': familyId,
        'product_id': i.productId,
        'quantity': i.quantity,
        'min_quantity': i.minQuantity,
        'updated_at': i.updatedAt.toUtc().toIso8601String(),
        'deleted_at': i.deletedAt?.toUtc().toIso8601String(),
      };

  // ===================== PULL =====================

  Future<void> _pull() async {
    final lastRaw = prefs.getString(_lastSyncKey);
    final last = lastRaw ?? DateTime.utc(2000).toIso8601String();
    final syncStart = DateTime.now().toUtc();

    // Ordem importa: categorias → produtos → listas → itens → resto.
    final cats =
        await client.from('categories').select().eq('family_id', familyId);
    for (final r in cats) {
      await _applyCategory(r);
    }

    final products = await client
        .from('products')
        .select()
        .eq('family_id', familyId)
        .gt('updated_at', last);
    for (final r in products) {
      await _applyProduct(r);
    }

    final storeRows = await client
        .from('stores')
        .select()
        .eq('family_id', familyId)
        .gt('updated_at', last);
    for (final r in storeRows) {
      await _applyStore(r);
    }

    final lists = await client
        .from('shopping_lists')
        .select()
        .eq('family_id', familyId)
        .gt('updated_at', last);
    for (final r in lists) {
      await _applyList(r);
    }

    final items = await client
        .from('list_items')
        .select()
        .eq('family_id', familyId)
        .gt('updated_at', last);
    for (final r in items) {
      await _applyItem(r);
    }

    final inventory = await client
        .from('inventory_items')
        .select()
        .eq('family_id', familyId)
        .gt('updated_at', last);
    for (final r in inventory) {
      await _applyInventory(r);
    }

    // Cursor = updated_at (quando o registro entrou/mudou), NÃO date (data
    // da compra): com date, um preço lançado retroativamente nascia mais
    // antigo que o último sync e nunca descia nos outros aparelhos.
    final prices = await client
        .from('price_records')
        .select()
        .eq('family_id', familyId)
        .gt('updated_at', last);
    for (final r in prices) {
      await _applyPrice(r);
    }

    final budgets = await client
        .from('monthly_budgets')
        .select()
        .eq('family_id', familyId);
    for (final r in budgets) {
      await _applyBudget(r);
    }

    await prefs.setString(_lastSyncKey, syncStart.toIso8601String());
  }

  // ----- apply (upsert local com last-write-wins) -----

  DateTime? _dt(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  double? _numOrNull(Object? v) => v == null ? null : (v as num).toDouble();

  Future<void> _applyCategory(Map<String, dynamic> r) async {
    await db.into(db.categories).insertOnConflictUpdate(
          CategoriesCompanion(
            id: Value(r['id'] as String),
            name: Value(r['name'] as String),
            icon: Value(r['icon'] as String? ?? '🛒'),
            aisleOrder: Value(r['aisle_order'] as int? ?? 0),
          ),
        );
  }

  Future<void> _applyProduct(Map<String, dynamic> r) async {
    final remoteUpdated = _dt(r['updated_at'])!;
    final local = await (db.select(db.products)
          ..where((t) => t.id.equals(r['id'] as String)))
        .getSingleOrNull();
    if (local != null &&
        !remoteWins(
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remoteUpdated,
          localIsDirty: local.isDirty,
        )) {
      return;
    }

    final localPhotoPath = await _downloadPhoto(
      r['photo_url'] as String?,
      r['id'] as String,
    );

    await db.into(db.products).insertOnConflictUpdate(
          ProductsCompanion(
            id: Value(r['id'] as String),
            name: Value(r['name'] as String),
            brand: Value(r['brand'] as String?),
            categoryId:
                Value((r['category_id'] as String?) ?? kOtherCategoryId),
            photoPath: localPhotoPath != null
                ? Value(localPhotoPath)
                : const Value.absent(), // preserva foto local se houver
            barcode: Value(r['barcode'] as String?),
            notes: Value(r['notes'] as String?),
            defaultUnit: Value(r['default_unit'] as String? ?? 'un'),
            packageQuantity:
                Value((r['package_quantity'] as num?)?.toDouble()),
            packageUnit: Value(r['package_unit'] as String?),
            createdAt: Value(_dt(r['created_at']) ?? remoteUpdated),
            updatedAt: Value(remoteUpdated),
            deletedAt: Value(_dt(r['deleted_at'])),
            isDirty: const Value(false),
          ),
        );
  }

  /// Baixa a foto do Storage para o diretório local do app.
  /// Retorna o path local ou null (sem foto / falha — tenta no próximo sync).
  Future<String?> _downloadPhoto(String? storagePath, String productId) async {
    if (storagePath == null) return null;
    try {
      final bytes =
          await client.storage.from('product-photos').download(storagePath);
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/product_photos');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final file = File('${dir.path}/$productId.jpg');
      await file.writeAsBytes(bytes);
      // Atualiza o cache de imagens da UI (o arquivo pode ter sido trocado).
      await FileImage(file).evict();
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _applyStore(Map<String, dynamic> r) async {
    final remoteUpdated = _dt(r['updated_at'])!;
    final local = await (db.select(db.stores)
          ..where((t) => t.id.equals(r['id'] as String)))
        .getSingleOrNull();
    if (local != null &&
        !remoteWins(
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remoteUpdated,
          localIsDirty: local.isDirty,
        )) {
      return;
    }

    await db.into(db.stores).insertOnConflictUpdate(
          StoresCompanion(
            id: Value(r['id'] as String),
            name: Value(r['name'] as String),
            chain: Value(r['chain'] as String?),
            address: Value(r['address'] as String?),
            cnpj: Value(r['cnpj'] as String?),
            lat: Value(_numOrNull(r['lat'])),
            lng: Value(_numOrNull(r['lng'])),
            createdAt: Value(_dt(r['created_at']) ?? remoteUpdated),
            updatedAt: Value(remoteUpdated),
            deletedAt: Value(_dt(r['deleted_at'])),
            isDirty: const Value(false),
          ),
        );
  }

  Future<void> _applyList(Map<String, dynamic> r) async {
    final remoteUpdated = _dt(r['updated_at'])!;
    final local = await (db.select(db.shoppingLists)
          ..where((t) => t.id.equals(r['id'] as String)))
        .getSingleOrNull();
    if (local != null &&
        !remoteWins(
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remoteUpdated,
          localIsDirty: local.isDirty,
        )) {
      return;
    }

    await db.into(db.shoppingLists).insertOnConflictUpdate(
          ShoppingListsCompanion(
            id: Value(r['id'] as String),
            name: Value(r['name'] as String),
            budget: Value(_numOrNull(r['budget'])),
            storeName: Value(r['store_name'] as String?),
            storeId: Value(r['store_id'] as String?),
            status: Value(ListStatus.values[(r['status'] as int?) ?? 0]),
            createdAt: Value(_dt(r['created_at']) ?? remoteUpdated),
            updatedAt: Value(remoteUpdated),
            completedAt: Value(_dt(r['completed_at'])),
            deletedAt: Value(_dt(r['deleted_at'])),
            isDirty: const Value(false),
          ),
        );
  }

  Future<void> _applyItem(Map<String, dynamic> r) async {
    final remoteUpdated = _dt(r['updated_at'])!;
    final local = await (db.select(db.listItems)
          ..where((t) => t.id.equals(r['id'] as String)))
        .getSingleOrNull();
    if (local != null &&
        !remoteWins(
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remoteUpdated,
          localIsDirty: local.isDirty,
        )) {
      return;
    }

    await db.into(db.listItems).insertOnConflictUpdate(
          ListItemsCompanion(
            id: Value(r['id'] as String),
            listId: Value(r['list_id'] as String),
            productId: Value(r['product_id'] as String),
            quantity: Value(_numOrNull(r['quantity']) ?? 1),
            unitPrice: Value(_numOrNull(r['unit_price'])),
            isChecked: Value(r['is_checked'] as bool? ?? false),
            note: Value(r['note'] as String?),
            sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
            createdAt: Value(_dt(r['created_at']) ?? remoteUpdated),
            updatedAt: Value(remoteUpdated),
            deletedAt: Value(_dt(r['deleted_at'])),
            isDirty: const Value(false),
          ),
        );
  }

  Future<void> _applyInventory(Map<String, dynamic> r) async {
    final remoteUpdated = _dt(r['updated_at'])!;
    final local = await (db.select(db.inventoryItems)
          ..where((t) => t.id.equals(r['id'] as String)))
        .getSingleOrNull();
    if (local != null &&
        !remoteWins(
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remoteUpdated,
          localIsDirty: local.isDirty,
        )) {
      return;
    }

    await db.into(db.inventoryItems).insertOnConflictUpdate(
          InventoryItemsCompanion(
            id: Value(r['id'] as String),
            productId: Value(r['product_id'] as String),
            quantity: Value(_numOrNull(r['quantity']) ?? 0),
            minQuantity: Value(_numOrNull(r['min_quantity']) ?? 1),
            updatedAt: Value(remoteUpdated),
            deletedAt: Value(_dt(r['deleted_at'])),
            isDirty: const Value(false),
          ),
        );
  }

  Future<void> _applyPrice(Map<String, dynamic> r) async {
    await db.into(db.priceRecords).insert(
          PriceRecordsCompanion(
            id: Value(r['id'] as String),
            productId: Value(r['product_id'] as String),
            price: Value(_numOrNull(r['price']) ?? 0),
            storeName: Value(r['store_name'] as String?),
            storeId: Value(r['store_id'] as String?),
            date: Value(_dt(r['date'])!),
            updatedAt: Value(_dt(r['updated_at']) ?? _dt(r['date'])),
            isDirty: const Value(false),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyBudget(Map<String, dynamic> r) async {
    final remoteUpdated = _dt(r['updated_at']);
    final local = await (db.select(db.monthlyBudgets)
          ..where((t) => t.id.equals(r['id'] as String)))
        .getSingleOrNull();

    // Antes isto sobrescrevia o local incondicionalmente e ainda limpava
    // o isDirty — alteração que não tinha subido morria aqui.
    if (local != null &&
        !remoteWins(
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remoteUpdated,
          localIsDirty: local.isDirty,
        )) {
      return;
    }

    await db.into(db.monthlyBudgets).insertOnConflictUpdate(
          MonthlyBudgetsCompanion(
            id: Value(r['id'] as String),
            year: Value(r['year'] as int),
            month: Value(r['month'] as int),
            limitValue: Value(_numOrNull(r['limit_value']) ?? 0),
            updatedAt: Value(remoteUpdated),
            isDirty: const Value(false),
          ),
        );
  }

  // ===================== REALTIME =====================

  void startRealtime() {
    final channel = client.channel('sync-$familyId');
    for (final table in const [
      'products',
      'shopping_lists',
      'list_items',
      'inventory_items',
    ]) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'family_id',
          value: familyId,
        ),
        callback: (payload) => unawaited(_applyRealtime(table, payload)),
      );
    }
    channel.subscribe();
    _channel = channel;
  }

  Future<void> _applyRealtime(
    String table,
    PostgresChangePayload payload,
  ) async {
    final r = payload.newRecord;
    if (r['id'] == null) return; // ex.: DELETE (não usamos)
    try {
      switch (table) {
        case 'products':
          await _applyProduct(r);
        case 'shopping_lists':
          await _applyList(r);
        case 'list_items':
          await _applyItem(r);
        case 'inventory_items':
          await _applyInventory(r);
      }
    } catch (_) {
      // Falha pontual no realtime é recuperada no próximo pull periódico.
    }
  }

  void dispose() {
    final channel = _channel;
    if (channel != null) {
      unawaited(client.removeChannel(channel));
    }
    _channel = null;
  }
}
