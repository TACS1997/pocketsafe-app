// PocketSafe: wishlist (wait before buying, then it asks again) and warranties (receipt photo + reminder a
// month before the end). Settings: psWishlist = [{id,name,price,added,days,done}],
// psWarranties = [{id,name,price,bought,months,photo}].
import 'dart:io';

import 'package:budget/colors.dart' show getColor;
import 'package:budget/pocketsafe/analysisPages.dart' show psMoney;
import 'package:budget/pocketsafe/splitPage.dart' show askAmount, askText;
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:flutter/material.dart';
import 'package:budget/pocketsafe/psForm.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

List<Map<String, dynamic>> _list(String key) =>
    [for (final x in (appStateSettings[key] ?? []) as List) Map<String, dynamic>.from(x)];
Future _save(String key, List<Map<String, dynamic>> l) => updateSettings(key, l, updateGlobalState: false);

Future _schedule(int id, String title, String body, DateTime when) async {
  if (!when.isAfter(DateTime.now())) return;
  try {
    await flutterLocalNotificationsPlugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(when, tz.local),
      NotificationDetails(android: AndroidNotificationDetails("psAlerts", "Alerts", importance: Importance.high)),
      androidAllowWhileIdle: true,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  } catch (e) {
    print("PocketSafe schedule failed: $e");
  }
}

int _nid(String id, int base) => base + id.hashCode.abs() % 900;

// ---------- Wishlist ----------

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});
  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  /// One page for a new wish or for editing [item].
  Future _add([Map<String, dynamic>? item]) async {
    final v = await psForm(context,
        title: (item == null ? "ps-wish-add" : "ps-wish-edit").tr(),
        onDelete: item == null
            ? null
            : () async {
                await _save("psWishlist", _list("psWishlist")..removeWhere((x) => x["id"] == item["id"]));
                await flutterLocalNotificationsPlugin.cancel(_nid(item["id"], 77000));
                if (mounted) setState(() {});
              },
        fields: [
          PsField.text("name", "ps-wish-name".tr(), initial: item?["name"], icon: Icons.favorite_border_rounded, required: true),
          PsField.money("price", "ps-wish-price".tr(), initial: (item?["price"] as num?)?.toDouble(), icon: Icons.euro_rounded, required: true),
          PsField.choice("days", "ps-wish-wait".tr(),
              initial: item?["days"] ?? 7, options: [for (final (d, k) in [(1, "ps-wish-24h"), (7, "ps-wish-7d"), (30, "ps-wish-30d")]) (d, k.tr())]),
        ]);
    if (v == null || !mounted) return;
    final String name = (v["name"] as String).trim();
    final double price = (v["price"] as num).toDouble();
    final int days = v["days"];
    final id = item?["id"] ?? Uuid().v4();
    final added = item == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(item["added"]);
    final l = _list("psWishlist")..removeWhere((x) => x["id"] == id);
    await _save("psWishlist", [
      ...l,
      {...?item, "id": id, "name": name, "price": price, "added": added.millisecondsSinceEpoch, "days": days}
    ]);
    if (item?["done"] == null) {
      await flutterLocalNotificationsPlugin.cancel(_nid(id, 77000));
      final when = added.add(Duration(days: days));
      if (when.isAfter(DateTime.now()))
        await _schedule(_nid(id, 77000), "ps-wish-ready-title".tr(), "ps-wish-ready-body".tr(namedArgs: {"name": name}), when);
    }
    setState(() {});
  }

  /// [v]: "bought", "skipped" (no longer wanted) or "delete".
  Future mark(Map i, String v) async {
    final l = _list("psWishlist");
    if (v == "delete") {
      l.removeWhere((x) => x["id"] == i["id"]);
    } else {
      for (final x in l) if (x["id"] == i["id"]) x["done"] = v;
    }
    await _save("psWishlist", l);
    await flutterLocalNotificationsPlugin.cancel(_nid(i["id"], 77000));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = _list("psWishlist");
    Duration left(Map i) => DateTime.fromMillisecondsSinceEpoch(i["added"]).add(Duration(days: i["days"])).difference(DateTime.now());
    final open = items.where((i) => i["done"] == null).toList()..sort((a, b) => left(a).compareTo(left(b)));
    final ready = open.where((i) => left(i).isNegative).toList(), waiting = open.where((i) => !left(i).isNegative).toList();
    final saved = items.where((i) => i["done"] == "skipped").fold(0.0, (a, i) => a + (i["price"] as num));
    return PageFramework(
      title: "ps-f-wishlist".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        if (saved > 0) LivroSay("ps-wish-saved".tr(namedArgs: {"amount": "*${psMoney(context, saved)}*"}), colours: [getColor(context, "incomeAmount")]),
        LivroNote("ps-wish-intro".tr()),
        Padding(padding: livroSide, child: LivroRule(ink: true)),
        for (final i in ready) ...[
          InkWell(
            onTap: () => _add(i),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: TextFont(text: i["name"], fontSize: 19, fontWeight: FontWeight.bold, maxLines: 3)),
                  SizedBox(width: 12),
                  TextFont(text: psMoney(context, (i["price"] as num).toDouble()), fontSize: 18),
                ]),
                TextFont(text: "ps-wish-still".tr(), fontSize: 14, maxLines: 2, textColor: Theme.of(context).colorScheme.primary),
              ]),
            ),
          ),
          LivroButtons([
            LivroButton("ps-wish-mark-bought".tr(), onTap: () => mark(i, "bought")),
            LivroButton("ps-wish-mark-skipped".tr(), filled: false, onTap: () => mark(i, "skipped")),
          ]),
          Padding(padding: livroSide, child: LivroRule(ink: true)),
        ],
        for (final i in waiting)
          LivroBarRow(
            title: i["name"],
            value: psMoney(context, (i["price"] as num).toDouble()),
            part: (1 - left(i).inMinutes / Duration(days: i["days"]).inMinutes).clamp(0, 1).toDouble(),
            sub: "ps-wish-left".tr(namedArgs: {"n": left(i).inHours < 48 ? "${left(i).inHours + 1} h" : "${left(i).inDays + 1} d"}),
            onTap: () => _add(i),
            end: PopupMenuButton<String>(
              onSelected: (v) => v == "edit" ? _add(i) : mark(i, v),
              itemBuilder: (c) => [
                PopupMenuItem(value: "edit", child: Text("edit".tr())),
                PopupMenuItem(value: "bought", child: Text("ps-wish-mark-bought".tr())),
                PopupMenuItem(value: "skipped", child: Text("ps-wish-mark-skipped".tr())),
                PopupMenuItem(value: "delete", child: Text("delete".tr())),
              ],
            ),
          ),
        for (final (done, key) in [("skipped", "ps-wish-not-bought"), ("bought", "ps-wish-got")])
          if (items.any((i) => i["done"] == done)) ...[
            LivroHeading(key.tr(), end: TextFont(text: "${items.where((i) => i["done"] == done).length}", fontSize: 16)),
            for (final i in items.where((i) => i["done"] == done))
              LivroRow(
                title: i["name"],
                value: psMoney(context, (i["price"] as num).toDouble()),
                valueColour: done == "skipped" ? getColor(context, "incomeAmount") : null,
                onTap: () => _add(i),
              ),
          ],
        LivroButtons([LivroButton("ps-wish-add".tr(), onTap: () => _add())]),
        SizedBox(height: 40),
      ],
    );
  }
}

// ---------- Warranties ----------

class WarrantyPage extends StatefulWidget {
  const WarrantyPage({super.key});
  @override
  State<WarrantyPage> createState() => _WarrantyPageState();
}

class _WarrantyPageState extends State<WarrantyPage> {
  Future _delete(Map<String, dynamic> i) async {
    await _save("psWarranties", _list("psWarranties")..removeWhere((x) => x["id"] == i["id"]));
    await flutterLocalNotificationsPlugin.cancel(_nid(i["id"], 78000));
    final photo = i["photo"] as String?;
    if (photo != null && File(photo).existsSync()) File(photo).deleteSync();
    if (mounted) setState(() {});
  }

  /// One page for a new warranty or for editing [item].
  Future _add([Map<String, dynamic>? item]) async {
    final String? oldPhoto = item?["photo"];
    final v = await psForm(context,
        title: (item == null ? "ps-war-add" : "ps-war-edit").tr(),
        onDelete: item == null ? null : () => _delete(item),
        fields: [
          PsField.text("name", "ps-war-name".tr(), initial: item?["name"], icon: Icons.inventory_2_rounded, required: true),
          PsField.date("bought", "ps-war-bought".tr(),
              initial: item == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(item["bought"]),
              first: DateTime(2000),
              last: DateTime.now(),
              icon: Icons.event_rounded,
              required: true),
          // 3 years for goods bought in Portugal since 2022
          PsField.number("months", "ps-war-months".tr(),
              initial: ((item?["months"] ?? 36) as num).toDouble(), suffix: " " + "ps-war-months-unit".tr(), icon: Icons.verified_user_rounded, required: true),
          PsField.pick("photo", "ps-war-photo".tr(),
              icon: Icons.photo_camera_rounded,
              initialLabel: (oldPhoto == null ? "ps-war-photo-none" : "ps-war-photo-taken").tr(),
              pick: (c) async {
                final XFile? x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80).catchError((_) => null);
                return x == null ? null : (x.path, "ps-war-photo-taken".tr());
              }),
        ]);
    if (v == null || !mounted) return;
    final String name = (v["name"] as String).trim();
    final DateTime bought = v["bought"];
    final int months = (v["months"] as num).round();
    final id = item?["id"] ?? Uuid().v4();
    String? photo = oldPhoto;
    final String? xPath = v["photo"];
    if (xPath != null) {
      final dir = Directory("${(await getApplicationDocumentsDirectory()).path}/warranties")..createSync(recursive: true);
      photo = (await File(xPath).copy("${dir.path}/$id.jpg")).path;
      imageCache.clear(); // same file name: show the new photo
    }
    final end = DateTime(bought.year, bought.month + months, bought.day);
    final l = _list("psWarranties")..removeWhere((x) => x["id"] == id);
    await _save("psWarranties", [
      ...l,
      {"id": id, "name": name, "bought": bought.millisecondsSinceEpoch, "months": months, "photo": photo}
    ]);
    await flutterLocalNotificationsPlugin.cancel(_nid(id, 78000));
    await _schedule(_nid(id, 78000), "ps-war-ending-title".tr(), "ps-war-ending-body".tr(namedArgs: {"name": name}),
        end.subtract(Duration(days: 30)));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = _list("psWarranties");
    DateTime endOf(Map i) {
      final b = DateTime.fromMillisecondsSinceEpoch(i["bought"]);
      return DateTime(b.year, b.month + (i["months"] as int), b.day);
    }

    items.sort((a, b) => endOf(a).compareTo(endOf(b)));
    final now = DateTime.now();
    bool over(Map i) => endOf(i).isBefore(now);
    int left(Map i) => (endOf(i).year - now.year) * 12 + endOf(i).month - now.month - (endOf(i).day < now.day ? 1 : 0); // whole months
    return PageFramework(
      title: "ps-f-warranty".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        LivroNote("ps-war-intro".tr()),
        for (final (key, list) in [
          ("ps-war-ending", items.where((i) => !over(i) && left(i) < 2).toList()),
          ("ps-war-valid", items.where((i) => !over(i) && left(i) >= 2).toList()),
          ("ps-war-over", items.where(over).toList()),
        ])
          if (list.isNotEmpty) ...[
            LivroHeading(key.tr(), end: TextFont(text: "${list.length}", fontSize: 16)),
            for (final i in list)
              Builder(builder: (context) {
                final end = endOf(i), bought = DateTime.fromMillisecondsSinceEpoch(i["bought"]);
                final path = i["photo"] as String?, photo = path != null && File(path).existsSync() ? File(path) : null;
                final n = left(i);
                return LivroBarRow(
                  before: photo == null
                      ? null
                      : InkWell(
                          onTap: () => showDialog(context: context, builder: (c) => Dialog(child: InteractiveViewer(child: Image.file(photo)))),
                          child: Image.file(photo, width: 44, height: 44, fit: BoxFit.cover, semanticLabel: "ps-war-photo".tr()),
                        ),
                  title: i["name"],
                  value: over(i) ? "" : ("ps-war-left" + (n > 1 ? "" : "-$n")).tr(namedArgs: {"n": "$n"}),
                  part: over(i) ? 1 : (DateTime.now().difference(bought).inDays / end.difference(bought).inDays.clamp(1, 1 << 30)).clamp(0, 1).toDouble(),
                  colour: getColor(context, over(i) ? "textLight" : n < 2 ? "expenseAmount" : "incomeAmount"),
                  sub: (over(i) ? "ps-war-ended" : "ps-war-until").tr(namedArgs: {"date": DateFormat.yMMMd(context.locale.toString()).format(end)}) +
                      ", " + (photo == null ? "ps-war-photo-without" : "ps-war-photo-with").tr(),
                  onTap: () => _add(i),
                );
              }),
          ],
        LivroButtons([LivroButton("ps-war-add".tr(), onTap: () => _add())]),
        SizedBox(height: 40),
      ],
    );
  }
}
