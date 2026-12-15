import 'dart:async';

import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import '../core/config/app_controller.dart';
import '../core/json.dart';
import '../data/models.dart';
import '../features/catalog/catalog_pages.dart';
import '../shared/app_actions.dart';
import '../shared/widgets.dart';

/// To add a home block: write its widget, then add one line here.
final Map<String, Widget Function(Map<String, dynamic>)> _sections = {
  'banner': (d) => BannerSection(d),
  'carousel': (d) => CarouselSection(d),
  'text': (d) => TextSection(d),
  'categories': (d) => CategoriesSection(d),
  'products': (d) => ProductsSection(d),
};

/// Unknown types are skipped, so old APKs survive new section types.
Widget buildSection(SectionConfig s) =>
    _sections[s.type]?.call(s.data) ?? const SizedBox.shrink();

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        );
}

class BannerSection extends StatelessWidget {
  const BannerSection(this.data, {super.key, this.height});
  final Map<String, dynamic> data;

  /// Set when inside a carousel so every slide has the same height.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = asString(data['title']);
    final subtitle = asString(data['subtitle']);
    final image = asString(data['image']);
    final action = asMap(data['action']);
    final overImage = height != null && image.isNotEmpty;
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title.isNotEmpty)
          Text(title,
              style: theme.textTheme.headlineSmall?.copyWith(
                  color: overImage ? Colors.white : scheme.onPrimaryContainer)),
        if (subtitle.isNotEmpty)
          Text(subtitle,
              style: theme.textTheme.bodyLarge?.copyWith(
                  color: overImage ? Colors.white : scheme.onPrimaryContainer)),
      ],
    );
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: scheme.primaryContainer,
      child: InkWell(
        onTap: action.isEmpty ? null : () => runAction(context, action),
        child: height != null
            // Inside a carousel: picture fills the slide, text sits on top.
            ? Stack(
                fit: StackFit.expand,
                children: [
                  if (image.isNotEmpty) AppImage(image),
                  if (overImage)
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black54],
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                        padding: const EdgeInsets.all(16), child: texts),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (image.isNotEmpty)
                    AspectRatio(aspectRatio: 16 / 7, child: AppImage(image)),
                  if (title.isNotEmpty || subtitle.isNotEmpty)
                    Padding(padding: const EdgeInsets.all(20), child: texts),
                ],
              ),
      ),
    );
  }
}

/// Several banners that slide. Slides, speed and height come from admin.
class CarouselSection extends StatefulWidget {
  const CarouselSection(this.data, {super.key});
  final Map<String, dynamic> data;

  @override
  State<CarouselSection> createState() => _CarouselSectionState();
}

class _CarouselSectionState extends State<CarouselSection> {
  final _controller = PageController();
  Timer? _timer;
  int _index = 0;

  List<Map<String, dynamic>> get _slides =>
      asList(widget.data['slides']).map(asMap).toList();

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(CarouselSection old) {
    super.didUpdateWidget(old);
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final seconds = (asNum(widget.data['interval']) ?? 4).toInt().clamp(2, 30);
    if (!asBool(widget.data['autoplay'], true) || _slides.length < 2) return;
    _timer = Timer.periodic(Duration(seconds: seconds), (_) {
      if (!_controller.hasClients) return;
      _controller.animateToPage((_index + 1) % _slides.length,
          duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    if (slides.isEmpty) return const SizedBox.shrink();
    final height = (asNum(widget.data['height']) ?? 180)
        .toDouble()
        .clamp(100, 400)
        .toDouble();
    final dots = asBool(widget.data['dots'], true) && slides.length > 1;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: PageView.builder(
            controller: _controller,
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => BannerSection(slides[i], height: height),
          ),
        ),
        if (dots)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < slides.length; i++)
                  Container(
                    width: i == _index ? 18 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color:
                          i == _index ? scheme.primary : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class TextSection extends StatelessWidget {
  const TextSection(this.data, {super.key});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(asString(data['title'])),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(asString(data['body'])),
          ),
        ],
      );
}

class CategoriesSection extends StatelessWidget {
  const CategoriesSection(this.data, {super.key});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final catalog = AppScope.of(context).catalog!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(asString(data['title'])),
        AsyncView<List<Category>>(
          source: catalog,
          load: catalog.categories,
          isEmpty: (items) => items.isEmpty,
          builder: (context, items) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final c in items)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(c.name),
                      onPressed: () => openCategory(context, c.id, c.name),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ProductsSection extends StatelessWidget {
  const ProductsSection(this.data, {super.key});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final catalog = AppScope.of(context).catalog!;
    final category = asString(data['category']);
    final limit = (asNum(data['limit']) ?? 6).toInt();
    final grid = asString(data['style']) == 'grid';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(asString(data['title'])),
        AsyncView<List<Product>>(
          source: (catalog, category, limit),
          load: () => catalog.products(category: category, limit: limit),
          isEmpty: (items) => items.isEmpty,
          builder: (context, items) => grid
              ? GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisExtent: 290,
                  ),
                  itemCount: items.length,
                  itemBuilder: (_, i) => ProductCard(items[i]),
                )
              : SizedBox(
                  height: 300,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: items.length,
                    itemBuilder: (_, i) =>
                        SizedBox(width: 180, child: ProductCard(items[i])),
                  ),
                ),
        ),
      ],
    );
  }
}
