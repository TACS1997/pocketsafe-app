import 'dart:async';
import 'dart:math';

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/selectCategory.dart';
import 'package:budget/widgets/selectChips.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart' hide SliverReorderableList;
import 'package:provider/provider.dart';
import 'package:flutter/services.dart' hide TextInput;
import 'package:budget/widgets/editRowEntry.dart';
import 'package:budget/modified/reorderable_list.dart';

class EditCategoriesPage extends StatefulWidget {
  EditCategoriesPage({
    Key? key,
  }) : super(key: key);

  @override
  _EditCategoriesPageState createState() => _EditCategoriesPageState();
}

class _EditCategoriesPageState extends State<EditCategoriesPage> {
  bool dragDownToDismissEnabled = true;
  int currentReorder = -1;
  String searchValue = "";
  bool income = false;

  @override
  void initState() {
    Future.delayed(Duration.zero, () {
      database.fixOrderCategories();
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (searchValue != "") {
          setState(() {
            searchValue = "";
          });
          return false;
        } else {
          return true;
        }
      },
      child: PageFramework(
        horizontalPaddingConstrained: true,
        dragDownToDismiss: true,
        dragDownToDismissEnabled: dragDownToDismissEnabled,
        title: "edit-categories".tr(),
        scrollToTopButton: true,
        floatingActionButton: AnimateFABDelayed(
          fab: AddFAB(
            tooltip: "add-category".tr(),
            openPage: AddCategoryPage(
              routesToPopAfterDelete: RoutesToPopAfterDelete.None,
            ),
          ),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 8.0),
              child: TextInput(
                labelText: "search-categories-placeholder".tr(),
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.search_outlined
                    : Icons.search_rounded,
                onSubmitted: (value) {
                  setState(() {
                    searchValue = value;
                  });
                },
                onChanged: (value) {
                  setState(() {
                    searchValue = value;
                  });
                },
                autoFocus: false,
              ),
            ),
          ),
          if (searchValue == "")
            SliverToBoxAdapter(
              child: LivroTags(
                ["expense".tr(), "income".tr()],
                selected: {income ? 1 : 0},
                onTap: (i) => setState(() => income = i == 1),
                top: 0,
              ),
            ),
          SliverToBoxAdapter(child: LivroHeading("", top: 0, end: TextFont(text: "ps-this-month".tr(), fontSize: 13, textColor: getColor(context, "textLight")))),
          StreamBuilder<Map<String, List<TransactionCategory>>>(
              stream: database.watchAllSubCategoriesIndexedByMainCategoryPk(),
              builder: (context, snapshotSubCategories) {
                Map<String, List<TransactionCategory>>
                    subCategoriesIndexedByMainPk =
                    snapshotSubCategories.data ?? {};
                return StreamBuilder<List<CategoryWithDetails>>(
                  stream: database.watchAllMainCategoriesWithDetails(
                      searchFor: null),
                  // Do the search below, we search through any subcategories that may have a name
                  builder: (context, snapshot) {
                    List<CategoryWithDetails> categoriesToShow =
                        snapshot.data ?? [];

                    // Search through categories that have a subcategory name
                    categoriesToShow = categoriesToShow
                        .where(
                          (CategoryWithDetails c) =>
                              searchValue == "" ? c.category.income == income : c.category.name
                                  .toLowerCase()
                                  .trim()
                                  .contains(searchValue.toLowerCase().trim()) ||
                              (subCategoriesIndexedByMainPk[
                                          c.category.categoryPk] ??
                                      [])
                                  .any(
                                (TransactionCategory subCategory) => subCategory
                                    .name
                                    .toLowerCase()
                                    .trim()
                                    .contains(
                                      searchValue.toLowerCase().trim(),
                                    ),
                              ),
                        )
                        .toList();

                    if (snapshot.hasData && categoriesToShow.length <= 0) {
                      return SliverToBoxAdapter(
                        child: NoResults(
                          message: "no-categories-found".tr(),
                        ),
                      );
                    }
                    if (snapshot.hasData && categoriesToShow.length > 0) {
                      return SliverReorderableList(
                        onReorderStart: (index) {
                          HapticFeedback.heavyImpact();
                          setState(() {
                            dragDownToDismissEnabled = false;
                            currentReorder = index;
                          });
                        },
                        onReorderEnd: (_) {
                          setState(() {
                            dragDownToDismissEnabled = true;
                            currentReorder = -1;
                          });
                        },
                        itemBuilder: (context, index) {
                          CategoryWithDetails categoryDetails =
                              categoriesToShow[index];
                          TransactionCategory category =
                              categoryDetails.category;
                          List<TransactionCategory> subCategories =
                              subCategoriesIndexedByMainPk[
                                      category.categoryPk] ??
                                  [];
                          Widget amount(String pk, bool quiet) => WatchCategoryMonth(
                                categoryPk: pk,
                                builder: (context, total, count) => TextFont(
                                  text: convertToMoney(Provider.of<AllWallets>(context), total.abs()),
                                  fontSize: quiet ? 14 : 16,
                                  textColor: quiet || total == 0 ? getColor(context, "textLight") : null,
                                ),
                              );
                          return EditRowEntry(
                            quiet: true,
                            canReorder: searchValue == "" && categoriesToShow.length != 1,
                            currentReorder: currentReorder != -1 && currentReorder != index,
                            padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
                            key: ValueKey(category.categoryPk),
                            extraWidgetsBelow: [
                              for (final sub in subCategories)
                                InkWell(
                                  onTap: () => pushRoute(context, AddCategoryPage(category: sub, routesToPopAfterDelete: RoutesToPopAfterDelete.One)),
                                  child: Container(
                                    constraints: const BoxConstraints(minHeight: 44),
                                    padding: const EdgeInsetsDirectional.only(start: 46),
                                    child: Row(children: [
                                      CategoryIcon(categoryPk: "-1", category: sub, size: 18, sizePadding: 0, noBackground: true, canEditByLongPress: false, margin: const EdgeInsetsDirectional.only(end: 10)),
                                      Expanded(child: TextFont(text: sub.name, fontSize: 15, maxLines: 2)),
                                      amount(sub.categoryPk, true),
                                    ]),
                                  ),
                                ),
                              if (subCategories.isNotEmpty)
                                InkWell(
                                  onTap: () => pushRoute(context, AddCategoryPage(routesToPopAfterDelete: RoutesToPopAfterDelete.One, mainCategoryPkWhenSubCategory: category.categoryPk)),
                                  child: Container(
                                    constraints: const BoxConstraints(minHeight: 44),
                                    padding: const EdgeInsetsDirectional.only(start: 46),
                                    alignment: AlignmentDirectional.centerStart,
                                    child: TextFont(text: "+ " + "add-subcategory".tr(), fontSize: 14, textColor: Theme.of(context).colorScheme.primary),
                                  ),
                                ),
                            ],
                            content: Row(children: [
                              CategoryIcon(categoryPk: category.categoryPk, size: 22, category: category, canEditByLongPress: false, sizePadding: 14, margin: const EdgeInsetsDirectional.only(end: 10)),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                  TextFont(text: category.name, fontSize: 17, maxLines: 2),
                                  TextFont(
                                    text: (category.categoryPk == "0" ? "balance-correction".tr() + ", " : "") +
                                        categoryDetails.numberTransactions.toString() +
                                        " " +
                                        (categoryDetails.numberTransactions == 1 ? "transaction" : "transactions").tr().toLowerCase(),
                                    fontSize: 13,
                                    maxLines: 2,
                                    textColor: getColor(context, "textLight"),
                                  ),
                                ]),
                              ),
                              amount(category.categoryPk, false),
                            ]),
                            index: index,
                            onDelete: () async {
                              return (await deleteCategoryPopup(
                                    context,
                                    category: category,
                                    routesToPopAfterDelete:
                                        RoutesToPopAfterDelete.None,
                                  )) ==
                                  DeletePopupAction.Delete;
                            },
                            openPage: AddCategoryPage(
                              category: category,
                              routesToPopAfterDelete:
                                  RoutesToPopAfterDelete.One,
                            ),
                          );
                        },
                        itemCount: categoriesToShow.length,
                        onReorder: (_intPrevious, _intNew) async {
                          CategoryWithDetails oldCategoryDetails =
                              categoriesToShow[_intPrevious];
                          TransactionCategory oldCategory =
                              oldCategoryDetails.category;

                          // the list may hold one kind only, so the place comes from the line it lands on
                          await database.moveCategory(
                            oldCategory.categoryPk,
                            categoriesToShow[_intNew > _intPrevious ? _intNew - 1 : _intNew].category.order,
                            oldCategory.order,
                          );
                          return true;
                        },
                      );
                    }
                    return SliverToBoxAdapter(
                      child: Container(),
                    );
                  },
                );
              }),
          if (searchValue == "") SliverToBoxAdapter(child: LivroNote("ps-list-hold".tr())),
          SliverToBoxAdapter(
            child: SizedBox(height: 90),
          ),
        ],
      ),
    );
  }
}

class RefreshButton extends StatefulWidget {
  final Function onTap;
  final EdgeInsetsDirectional? padding;
  final VisualDensity? visualDensity;
  final IconData? customIcon;
  final bool? flipIcon;
  final bool? halfAnimation;
  final bool iconOnly;
  final Duration timeout;

  RefreshButton({
    required this.onTap,
    this.padding,
    this.visualDensity,
    this.customIcon,
    this.flipIcon,
    this.halfAnimation,
    this.iconOnly = false,
    this.timeout = const Duration(seconds: 5),
    Key? key,
  }) : super(key: key);

  @override
  RefreshButtonState createState() => RefreshButtonState();
}

class RefreshButtonState extends State<RefreshButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;
  late Tween<double> _tween;
  bool _isEnabled = true;

  @override
  void initState() {
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 3),
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOutCubicEmphasized,
    );
    _tween = Tween<double>(
        begin: 0.0, end: 12.5664 / 2 / (widget.halfAnimation == true ? 2 : 1));
    super.initState();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void startAnimation() {
    _animationController.forward(from: 0.0);
  }

  void _onTap() async {
    if (_isEnabled) {
      startAnimation();
      setState(() {
        _isEnabled = false;
      });
      await widget.onTap();
      Timer(widget.timeout, () {
        if (mounted)
          setState(() {
            _isEnabled = true;
          });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return AnimatedOpacity(
          opacity: _isEnabled ? 1 : 0.3,
          duration: Duration(milliseconds: 500),
          child: Transform.rotate(
            angle: _tween.evaluate(_animation),
            child: Transform(
              alignment: AlignmentDirectional.center,
              transform: Matrix4.rotationY(widget.flipIcon == true ? pi : 0),
              child: widget.iconOnly == true
                  ? Icon(
                      widget.customIcon ??
                          (appStateSettings["outlinedIcons"]
                              ? Icons.refresh_outlined
                              : Icons.refresh_rounded),
                      color: Theme.of(context).colorScheme.secondary,
                    )
                  : IconButton(
                      padding: widget.padding ?? EdgeInsetsDirectional.all(15),
                      icon: Icon(widget.customIcon ??
                          (appStateSettings["outlinedIcons"]
                              ? Icons.refresh_outlined
                              : Icons.refresh_rounded)),
                      color: Theme.of(context).colorScheme.secondary,
                      onPressed: () => _onTap(),
                      visualDensity: widget.visualDensity,
                    ),
            ),
          ),
        );
      },
    );
  }
}

Future<DeletePopupAction?> deleteCategoryPopup(
  BuildContext context, {
  required TransactionCategory category,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) async {
  bool isSubCategory = false;
  if (category.mainCategoryPk != null) {
    isSubCategory = true;
  }
  DeletePopupAction? action = await openDeletePopup(
    context,
    title: isSubCategory
        ? "delete-subcategory-question".tr()
        : "delete-category-question".tr(),
    subtitle: category.name,
    description: isSubCategory
        ? "delete-subcategory-question-description".tr()
        : "delete-category-question-description".tr(),
  );
  if (action == DeletePopupAction.Delete) {
    int transactionsFromCategoryLength = isSubCategory
        ? (await database
                .getAllTransactionsFromSubCategory(category.categoryPk))
            .length
        : (await database.getAllTransactionsFromCategory(category.categoryPk))
            .length;
    dynamic result = true;
    if (transactionsFromCategoryLength > 0) {
      result = await openPopup(
        context,
        title: isSubCategory
            ? "remove-all-transactions-from-subcategory-question".tr()
            : "delete-all-transactions-question".tr(),
        description: isSubCategory
            ? "delete-subcategory-merge-warning".tr()
            : "delete-category-merge-warning".tr(),
        icon: appStateSettings["outlinedIcons"]
            ? Icons.warning_outlined
            : Icons.warning_rounded,
        onCancel: () {
          popRoute(context, false);
        },
        onCancelLabel: "cancel".tr(),
        onSubmit: () async {
          popRoute(context, true);
        },
        onExtra2: () async {
          popRoute(context, false);
          isSubCategory
              ? mergeSubcategoryPopup(
                  context,
                  subcategoryOriginal: category,
                  routesToPopAfterDelete: routesToPopAfterDelete,
                )
              : mergeCategoryPopup(
                  context,
                  categoryOriginal: category,
                  routesToPopAfterDelete: routesToPopAfterDelete,
                );
        },
        onExtraLabel2: "move-transactions".tr(),
        onSubmitLabel: "delete".tr(),
      );
    }
    if (result == true) {
      if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
        popAllRoutes(context);
      } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
        popRoute(context);
      }
      openLoadingPopupTryCatch(() async {
        await database.deleteCategory(category.categoryPk, category.order);
        openSnackbar(
          SnackbarMessage(
            title: "deleted-category".tr(),
            icon: Icons.delete,
            description: category.name,
          ),
        );
      });
    }
  }
  return action;
}

void mergeCategoryPopup(
  BuildContext context, {
  required TransactionCategory categoryOriginal,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) {
  openBottomSheet(
    context,
    PopupFramework(
      title: "select-category".tr(),
      subtitle: "category-to-transfer-all-transactions-to".tr(),
      child: SelectCategory(
        hideCategoryFks: [categoryOriginal.categoryPk],
        allowRearrange: false,
        popRoute: true,
        setSelectedCategory: (category) async {
          Future.delayed(Duration(milliseconds: 90), () async {
            final result = await openPopup(
              context,
              title: "merge-into".tr() + " " + category.name + "?",
              description: "merge-into-description-categories".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.merge_outlined
                  : Icons.merge_rounded,
              onSubmit: () async {
                popRoute(context, true);
              },
              onSubmitLabel: "merge".tr(),
              onCancelLabel: "cancel".tr(),
              onCancel: () {
                popRoute(context);
              },
            );
            if (result == true) {
              if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
                popAllRoutes(context);
              } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
                popRoute(context);
              }
              openLoadingPopupTryCatch(() async {
                await database.mergeAndDeleteCategory(
                    categoryOriginal, category);
                openSnackbar(
                  SnackbarMessage(
                    title: "merged-category".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.merge_outlined
                        : Icons.merge_rounded,
                    description: categoryOriginal.name + " → " + category.name,
                  ),
                );
              });
            }
          });
        },
      ),
    ),
  );
}

void mergeSubcategoryPopup(
  BuildContext context, {
  required TransactionCategory subcategoryOriginal,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) {
  openBottomSheet(
    context,
    PopupFramework(
      title: "select-subcategory".tr(),
      subtitle: "subcategory-to-transfer-all-transactions-to".tr(),
      child: SelectCategory(
        hideCategoryFks: [subcategoryOriginal.categoryPk],
        allowRearrange: false,
        popRoute: true,
        mainCategoryPks: [subcategoryOriginal.mainCategoryPk ?? ""],
        setSelectedCategory: (subcategory) async {
          Future.delayed(Duration(milliseconds: 90), () async {
            final result = await openPopup(
              context,
              title: "merge-into".tr() + " " + subcategory.name + "?",
              description: "merge-into-description-subcategories".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.merge_outlined
                  : Icons.merge_rounded,
              onSubmit: () async {
                popRoute(context, true);
              },
              onSubmitLabel: "merge".tr(),
              onCancelLabel: "cancel".tr(),
              onCancel: () {
                popRoute(context);
              },
            );
            if (result == true) {
              if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
                popAllRoutes(context);
              } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
                popRoute(context);
              }
              openLoadingPopupTryCatch(() async {
                await database.mergeAndDeleteSubCategory(
                    subcategoryOriginal, subcategory);
                openSnackbar(
                  SnackbarMessage(
                    title: "merged-subcategory".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.merge_outlined
                        : Icons.merge_rounded,
                    description:
                        subcategoryOriginal.name + " → " + subcategory.name,
                  ),
                );
              });
            }
          });
        },
      ),
    ),
  );
}

void makeMainCategoryPopup(
  BuildContext context, {
  required TransactionCategory subcategoryOriginal,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) async {
  final result = await openPopup(
    context,
    title: "make-main-category-question".tr(),
    description: "make-main-category-description".tr(),
    icon: appStateSettings["outlinedIcons"]
        ? Icons.move_down_outlined
        : Icons.move_down_rounded,
    onSubmit: () async {
      popRoute(context, true);
    },
    onSubmitLabel: "make-main-category".tr(),
    onCancelLabel: "cancel".tr(),
    onCancel: () {
      popRoute(context);
    },
  );
  if (result == true) {
    if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
      popAllRoutes(context);
    } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
      popRoute(context);
    }
    openLoadingPopupTryCatch(() async {
      await database.makeSubcategoryIntoMainCategory(subcategoryOriginal);
      openSnackbar(
        SnackbarMessage(
          title: "main-category-created".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.inbox_outlined
              : Icons.inbox_rounded,
          description: subcategoryOriginal.name,
        ),
      );
    });
  }
}

void makeSubCategoryPopup(
  BuildContext context, {
  required TransactionCategory categoryOriginal,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) {
  openBottomSheet(
    context,
    PopupFramework(
      title: "select-category".tr(),
      subtitle: "select-the-main-category-for-this-subcategory".tr(),
      child: SelectCategory(
        hideCategoryFks: [categoryOriginal.categoryPk],
        allowRearrange: false,
        popRoute: true,
        setSelectedCategory: (category) async {
          Future.delayed(Duration(milliseconds: 90), () async {
            final result = await openPopup(
              context,
              title: "make-subcategory-of".tr() + " " + category.name + "?",
              description: "make-subcategory-description-categories".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.move_up_outlined
                  : Icons.move_up_rounded,
              onSubmit: () async {
                popRoute(context, true);
              },
              onSubmitLabel: "make-subcategory".tr(),
              onCancelLabel: "cancel".tr(),
              onCancel: () {
                popRoute(context);
              },
            );
            if (result == true) {
              if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
                popAllRoutes(context);
              } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
                popRoute(context);
              }
              openLoadingPopupTryCatch(() async {
                await database.makeMainCategoryIntoSubcategory(
                    categoryOriginal, category);
                openSnackbar(
                  SnackbarMessage(
                    title: "subcategory-created".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.move_to_inbox_outlined
                        : Icons.move_to_inbox_rounded,
                    description: categoryOriginal.name + " → " + category.name,
                  ),
                );
              });
            }
          });
        },
      ),
    ),
  );
}

class CategorySettings extends StatelessWidget {
  const CategorySettings({super.key});

  @override
  Widget build(BuildContext context) {
    //return CategoryIconPackSelection();
    return SizedBox.shrink();
  }
}
