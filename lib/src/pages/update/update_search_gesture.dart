import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

class UpdateSearchGesture extends StatelessWidget {
  final Widget child;
  final VoidCallback? onReveal;

  const UpdateSearchGesture({
    super.key,
    required this.child,
    required this.onReveal,
  });

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      gestures: {
        if (onReveal != null)
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(
              duration: const Duration(seconds: 3),
            ),
            (recognizer) => recognizer.onLongPress = onReveal,
          ),
      },
      excludeFromSemantics: true,
      child: child,
    );
  }
}
