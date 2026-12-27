import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oasis/app/home/presentation/ui/top_products.dart';
import 'package:oasis/app/shop/models/product.model.dart';
import 'package:oasis/app/shop/presentation/bloc/all_products/shop.bloc.dart';
import 'package:oasis/app/shop/presentation/bloc/all_products/shop.events.dart';
import 'package:oasis/app/shop/presentation/bloc/all_products/shop.state.dart';
import 'package:oasis/common/common.dart';
import 'package:oasis/components/themes/app_theme.dart';
import 'package:oasis/components/widgets/common/fetch_error_widget.dart';
import 'package:oasis/components/widgets/common/top_products_skeleton.dart';
import 'package:oasis/components/widgets/page_header.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final ScrollController _scrollController = ScrollController();

  bool _isGridView = true;
  String _sortBy = 'Most Recent';
  String _category = 'All';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreNearEnd);
    _fetch();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _fetch() =>
      context.read<AllProductsBloc>().add(const FetchAllProducts());

  void _fetchMore() =>
      context.read<AllProductsBloc>().add(const FetchMoreProducts());

  void _loadMoreNearEnd() {
    // After a failure, wait for the user to retry instead of looping.
    final state = context.read<AllProductsBloc>().state;
    if (state.status != FetchStatus.success || state.hasReachedMax) return;
    if (_scrollController.position.extentAfter < 400) _fetchMore();
  }

  // The scroll listener never fires if the results don't fill the screen
  // (for example, a category with one product), so check after each build too.
  void _fillScreen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) _loadMoreNearEnd();
    });
  }

  List<Product> _visibleProducts(List<Product> all) {
    final result = all
        .where((p) => _category == 'All' || p.category.name == _category)
        .toList();

    switch (_sortBy) {
      case 'Price: Low to High':
        result.sort(
          (a, b) => a.price.effectivePrice.compareTo(b.price.effectivePrice),
        );
      case 'Price: High to Low':
        result.sort(
          (a, b) => b.price.effectivePrice.compareTo(a.price.effectivePrice),
        );
      case 'Most Popular':
        result.sort((a, b) => b.popularity.compareTo(a.popularity));
      default:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return result;
  }

  Future<void> _showSortSheet() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(),
      builder: (_) => SortBottomSheet(currentSort: _sortBy),
    );
    if (selected != null && mounted) setState(() => _sortBy = selected);
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: BlocBuilder<AllProductsBloc, AllProductsState>(
          builder: (context, state) {
            final isEmpty = state.products.isEmpty;
            final isLoading =
                state.status == FetchStatus.initial ||
                state.status == FetchStatus.loading;
            final hasFailed = state.status == FetchStatus.failure;
            final products = _visibleProducts(state.products);

            if (state.status == FetchStatus.success) _fillScreen();

            return RefreshIndicator(
              color: AppColors.accent,
              onRefresh: () async => _fetch(),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: PageHeader(title: 'Shop', textStyle: textStyle),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),

                  if (isEmpty && isLoading)
                    ProductGridSkeleton(isGridView: _isGridView)
                  else if (isEmpty && hasFailed)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: FetchErrorWidget(
                        message: state.errorMessage,
                        onRetry: _fetch,
                      ),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: _CategoryChips(
                        categories: extractCategories(
                          state.products,
                        ).where((name) => name.isNotEmpty).toList(),
                        selected: _category,
                        onSelected: (name) => setState(() => _category = name),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: ProductToolbar(
                        itemCount: products.length,
                        isGridView: _isGridView,
                        onSortTap: _showSortSheet,
                        onToggleView: () =>
                            setState(() => _isGridView = !_isGridView),
                      ),
                    ),
                    ProductGrid(products: products, isGridView: _isGridView),
                    if (isLoading)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 1,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                      ),
                    if (hasFailed)
                      SliverToBoxAdapter(
                        child: Center(
                          child: TextButton(
                            onPressed: _fetchMore,
                            child: const Text(
                              'Couldn’t load more products. Try again',
                            ),
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final name = categories[index];
          final isSelected = name == selected;
          return Semantics(
            button: true,
            selected: isSelected,
            child: InkWell(
              onTap: () => onSelected(name),
              borderRadius: BorderRadius.circular(50),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.black : AppColors.background,
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Text(
                  name,
                  style: GoogleFonts.jost(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? AppColors.white : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
