import 'package:flutter/widgets.dart';

/// Disponibiliza um provider para a árvore de widgets, sem pacote externo.
///
/// ```dart
/// // Escuta e reconstrói o widget quando o provider notificar:
/// final animais = NotifierScope.of<AnimalsProvider>(context);
///
/// // Só acessa (initState, callbacks), sem reconstruir:
/// NotifierScope.read<AnimalsProvider>(context).carregar();
/// ```
class NotifierScope<T extends ChangeNotifier> extends InheritedNotifier<T> {
  const NotifierScope({
    super.key,
    required T provider,
    required super.child,
  }) : super(notifier: provider);

  static T of<T extends ChangeNotifier>(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<NotifierScope<T>>();
    assert(scope != null, 'NotifierScope<$T> não encontrado. Envolva o app com ele.');
    return scope!.notifier!;
  }

  static T read<T extends ChangeNotifier>(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<NotifierScope<T>>();
    assert(scope != null, 'NotifierScope<$T> não encontrado. Envolva o app com ele.');
    return scope!.notifier!;
  }
}
