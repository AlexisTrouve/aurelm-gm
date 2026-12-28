import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Placed above a sheet that is embedded in another screen rather than being a page.
///
/// WHY: a sheet's "close" pops the router. Beside a conversation there is no page to
/// pop: it used to leave the conversation instead of closing the sheet.
class SheetHost extends InheritedWidget {
  const SheetHost({super.key, required this.onClose, required super.child});

  final VoidCallback onClose;

  @override
  bool updateShouldNotify(SheetHost oldWidget) => onClose != oldWidget.onClose;
}

/// Closes the sheet [context] belongs to: through its [SheetHost] when embedded,
/// else back to the page it was opened over, else to [fallback].
void closeSheet(BuildContext context, {required String fallback}) {
  final host = context.getInheritedWidgetOfExactType<SheetHost>();
  if (host != null) {
    host.onClose();
  } else if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}
