import 'package:flutter/widgets.dart';

/// Llama a [onExit] cuando el foco sale de [child] (un campo de texto o un
/// grupo de ellos). Los formularios lo usan para validar el campo que se deja.
class FieldExitListener extends StatelessWidget {
  const FieldExitListener({super.key, required this.onExit, required this.child});

  final VoidCallback onExit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      skipTraversal: true,
      onFocusChange: (bool focused) {
        if (!focused) {
          onExit();
        }
      },
      child: child,
    );
  }
}
