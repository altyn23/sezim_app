import 'package:flutter/material.dart';

enum AppToastType { success, error, info }

void showAppToast(
  BuildContext context, {
  required String title,
  String? message,
  AppToastType type = AppToastType.info,
}) {
  final cs = Theme.of(context).colorScheme;
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;

  final (icon, color) = switch (type) {
    AppToastType.success => (Icons.check_circle_outline, cs.primary),
    AppToastType.error => (Icons.error_outline, cs.error),
    AppToastType.info => (Icons.info_outline, cs.tertiary),
  };

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) {
      return Positioned(
        top: MediaQuery.paddingOf(context).top + 12,
        left: 16,
        right: 16,
        child: SafeArea(
          top: false,
          child: Material(
            color: Colors.transparent,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withValues(alpha: 0.26)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: cs.onSurface,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          if (message != null && message.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              message,
                              style: TextStyle(
                                color: cs.onSurface.withValues(alpha: 0.72),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => entry.remove(),
                      icon: Icon(
                        Icons.close,
                        color: cs.onSurface.withValues(alpha: 0.56),
                      ),
                      tooltip: 'Жабу',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  overlay.insert(entry);
  Future.delayed(const Duration(seconds: 3), () {
    if (entry.mounted) entry.remove();
  });
}
