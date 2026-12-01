import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RanahTooltip extends StatefulWidget {
  const RanahTooltip({
    required this.message,
    this.child,
    this.iconColor,
    super.key,
  });

  final String message;
  final Widget? child;
  final Color? iconColor;

  static const theme = TooltipThemeData(
    waitDuration: Duration(milliseconds: 350),
    showDuration: Duration(seconds: 4),
    triggerMode: TooltipTriggerMode.longPress,
    preferBelow: false,
    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    margin: EdgeInsets.all(12),
    textStyle: TextStyle(color: Colors.white, fontSize: 14),
    decoration: BoxDecoration(
      color: Color(0xFF172742),
      borderRadius: BorderRadius.all(Radius.circular(8)),
    ),
  );

  @override
  State<RanahTooltip> createState() => _RanahTooltipState();
}

class _RanahTooltipState extends State<RanahTooltip> {
  final _tooltip = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onFocusChange: (focused) {
      if (focused) {
        _tooltip.currentState?.ensureTooltipVisible();
      } else {
        Tooltip.dismissAllToolTips();
      }
    },
    onKeyEvent: (_, event) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        Tooltip.dismissAllToolTips();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: TooltipTheme(
      data: RanahTooltip.theme,
      child: Tooltip(
        key: _tooltip,
        message: widget.message,
        constraints: const BoxConstraints(maxWidth: 280),
        child:
            widget.child ??
            IconButton(
              onPressed: () => _tooltip.currentState?.ensureTooltipVisible(),
              icon: Icon(
                Icons.info_outline,
                size: 20,
                color: widget.iconColor,
                semanticLabel: widget.message,
              ),
            ),
      ),
    ),
  );
}

class RanahTooltipFocus extends StatefulWidget {
  const RanahTooltipFocus({required this.child, super.key});
  final Widget child;

  @override
  State<RanahTooltipFocus> createState() => _RanahTooltipFocusState();
}

class _RanahTooltipFocusState extends State<RanahTooltipFocus> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_showFocusedTooltip);
  }

  void _showFocusedTooltip() {
    Tooltip.dismissAllToolTips();
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<TooltipState>()
        ?.ensureTooltipVisible();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_showFocusedTooltip);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        Tooltip.dismissAllToolTips();
      }
      return KeyEventResult.ignored;
    },
    child: widget.child,
  );
}
