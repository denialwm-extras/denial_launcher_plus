part of 'launcher_plus.dart';

const iconStyles = ['None', 'Shake', 'Grow', 'Bounce', 'Spin'];

/// Finite icon-only paint transforms. The label and hit target never move.
class _AnimatedAppIcon extends ConsumerStatefulWidget {
  const _AnimatedAppIcon({
    required this.id,
    required this.size,
    this.selected = false,
    this.favorite = false,
  });
  final bool selected, favorite;
  final String id;
  final double size;
  @override
  ConsumerState<_AnimatedAppIcon> createState() => _AnimatedAppIconState();
}

class _AnimatedAppIconState extends ConsumerState<_AnimatedAppIcon>
    with SingleTickerProviderStateMixin, _PausedWhileScrolling {
  late final AnimationController _effect = AnimationController(vsync: this);
  bool _hover = false;
  bool _pressed = false;
  _LauncherScope? _scope;
  void _trigger() {
    final scope = _scope;
    if (scope == null ||
        scope.motion.reduced ||
        ref
                .read(shellSettingsProvider)
                .plugins
                .values[LauncherOptions.iconAnimation.id] ==
            'None') {
      return;
    }
    _effect.duration = scope.motion.scaled(const Duration(milliseconds: 300));
    if (_effect.duration == Duration.zero) return;
    unawaited(_effect.forward(from: 0));
  }

  @override
  bool get pausedByScroll => _hover;

  void _opened(AnimationStatus status) {
    if (status == AnimationStatus.forward) _openAfterLayout();
  }

  /// "Animate icons on open" plays only for icons on screen in the first
  /// frame of the open. Rows built later (virtualized rows that mount while
  /// scrolling) appear static.
  void _openAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !LauncherOptions.animateIcons.read(ref.read(shellSettingsProvider)) ||
          !_onScreen()) {
        return;
      }
      _trigger();
    });
  }

  bool _onScreen() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
      return true;
    }
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final view = viewport.localToGlobal(Offset.zero) & viewport.size;
    return rect.overlaps(view);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = _LauncherScope.of(context);
    if (_scope?.iconEntrance != next.iconEntrance) {
      _scope?.iconEntrance.removeStatusListener(_opened);
      next.iconEntrance.addStatusListener(_opened);
      // Built in the open's first frame (a reopen rebuilds the rows): still
      // part of the first screen. Built later during the open: static.
      if (next.iconEntrance.status == AnimationStatus.forward &&
          next.iconFirstFrame()) {
        _openAfterLayout();
      }
    }
    _scope = next;
    watchScrolling(next.scrolling);
    if (next.motion.reduced) _effect.stop();
  }

  @override
  void didUpdateWidget(covariant _AnimatedAppIcon old) {
    super.didUpdateWidget(old);
    if ((!old.selected && widget.selected && _scope!.motion.prefs.selection) ||
        (old.favorite != widget.favorite && _scope!.motion.prefs.favorites)) {
      _trigger();
    }
  }

  @override
  void deactivate() {
    super.deactivate();
  }

  @override
  void dispose() {
    _scope?.iconEntrance.removeStatusListener(_opened);
    _effect.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = _scope!;
    final style = watchOption(ref, LauncherOptions.iconAnimation);
    final enabled = !scope.motion.reduced && style != 'None';
    Widget icon = AnimatedBuilder(
      animation: _effect,
      child: _AppIcon(id: widget.id, size: widget.size),
      builder: (context, child) {
        final t = enabled ? _effect.value : 1.0;
        final wave = math.sin(math.pi * t);
        final angle = style == 'Shake'
            ? math.sin(t * math.pi * 6) * .12 * (1 - t)
            : style == 'Spin'
            ? t * math.pi * 2
            : 0.0;
        final grow = style == 'Grow';
        // A finite pulse for opening, selection and favorite changes, even
        // without hover. Hover has its own sustained scale outside this effect.
        final scale = enabled && (grow || style == 'Bounce')
            ? 1 + .08 * wave
            : 1.0;
        return Transform.rotate(
          angle: angle,
          child: Transform.scale(scale: scale, child: child),
        );
      },
    );
    icon = Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        duration: scrolling ? Duration.zero : scope.motion.hover,
        scale: _pressed && !scope.motion.reduced
            ? 0.96
            : enabled && _hover && !scrolling && (style == 'Grow')
            ? 1.06
            : 1,
        child: icon,
      ),
    );
    return SizedBox.square(
      dimension: widget.size * 1.42,
      child: Center(
        child: MouseRegion(
          onEnter: (_) {
            setState(() => _hover = true);
            // Rows passing under a still pointer while scrolling stay still.
            if (scrolling) return;
            _trigger();
            scope.tooltip(widget.id, context, true);
          },
          onExit: (_) {
            setState(() => _hover = false);
            scope.tooltip(widget.id, context, false);
          },
          child: icon,
        ),
      ),
    );
  }
}
