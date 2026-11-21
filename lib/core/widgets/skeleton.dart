import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pulses every placeholder below it together, standing in for content that is still loading.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});

  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  late final _opacity = Tween<double>(begin: 0.45, end: 1).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: ExcludeSemantics(
        child: IgnorePointer(child: FadeTransition(opacity: _opacity, child: widget.child)),
      ),
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius = 8, this.color});

  final double? width;
  final double height;
  final double radius;

  /// Defaults to the outline color; pass a lighter one over colored headers.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.outlineVariant,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SkeletonBox(width: size, height: size, radius: size / 2);
}

/// One line of text, as wide as [widthFactor] of the space available.
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({super.key, this.widthFactor = 1, this.height = 12, this.color});

  final double widthFactor;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: SkeletonBox(height: height, radius: height / 2, color: color),
    );
  }
}

/// A list row: an avatar beside a title and a subtitle.
class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({super.key, this.avatarSize = 44, this.titleWidth = 0.55, this.subtitleWidth = 0.8});

  final double avatarSize;
  final double titleWidth;
  final double subtitleWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SkeletonCircle(size: avatarSize),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLine(widthFactor: titleWidth, height: 14),
                const SizedBox(height: 8),
                SkeletonLine(widthFactor: subtitleWidth),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A rounded card the size of a typical list card.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.height = 96});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SkeletonBox(height: height, radius: 16),
    );
  }
}

/// A few list rows with varied widths, so the placeholder doesn't look like a grid.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 8, this.avatarSize = 44, this.padding = EdgeInsets.zero});

  final int count;
  final double avatarSize;
  final EdgeInsetsGeometry padding;

  static const _titleWidths = [0.55, 0.4, 0.62, 0.48, 0.35, 0.58];
  static const _subtitleWidths = [0.8, 0.7, 0.9, 0.6, 0.75, 0.85];

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        itemCount: count,
        itemBuilder: (_, index) => SkeletonListTile(
          avatarSize: avatarSize,
          titleWidth: _titleWidths[index % _titleWidths.length],
          subtitleWidth: _subtitleWidths[index % _subtitleWidths.length],
        ),
      ),
    );
  }
}

/// Labeled input fields, for forms that load what they edit.
class SkeletonForm extends StatelessWidget {
  const SkeletonForm({super.key, this.fields = 4});

  final int fields;

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          for (var i = 0; i < fields; i++) ...[
            SkeletonLine(widthFactor: i.isEven ? 0.3 : 0.22),
            const SizedBox(height: 10),
            SkeletonBox(height: i == 1 ? 96 : 52, radius: 12),
            const SizedBox(height: 22),
          ],
        ],
      ),
    );
  }
}

/// Stacked cards, for lists of sessions, plans, questions and the like.
class SkeletonCards extends StatelessWidget {
  const SkeletonCards({super.key, this.count = 4, this.height = 88, this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 24)});

  final int count;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        children: [for (var i = 0; i < count; i++) SkeletonCard(height: height)],
      ),
    );
  }
}

/// Fades between loading, error and loaded content instead of cutting from one to the next.
class LoadSwitcher extends StatelessWidget {
  const LoadSwitcher({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: child,
    );
  }
}

/// [AsyncValue.when] with a fade between its states. Refreshes keep showing the data, as `when` does.
class AsyncSwitcher<T> extends StatelessWidget {
  const AsyncSwitcher({super.key, required this.value, required this.data, required this.loading, required this.error});

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget Function() loading;
  final Widget Function(Object error, StackTrace stackTrace) error;

  @override
  Widget build(BuildContext context) {
    return LoadSwitcher(
      child: value.when(
        data: (value) => KeyedSubtree(key: const ValueKey('data'), child: data(value)),
        loading: () => KeyedSubtree(key: const ValueKey('loading'), child: loading()),
        error: (e, stackTrace) => KeyedSubtree(key: const ValueKey('error'), child: error(e, stackTrace)),
      ),
    );
  }
}
