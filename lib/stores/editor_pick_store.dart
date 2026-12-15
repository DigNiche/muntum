import 'package:flutter/foundation.dart';

/// Invalidates visible public lists after an administrator saves or deletes a pick.
class EditorPickStore extends ChangeNotifier {
  EditorPickStore._();
  static final instance = EditorPickStore._();
  void changed() => notifyListeners();
}
