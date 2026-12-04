import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('navigator')
external JSObject get _navigator;

bool get contactPickerSupported =>
    _navigator.hasProperty('contacts'.toJS).toDart;

Future<Map<String, String>?> pickContact() async {
  final contacts = _navigator.getProperty<JSObject>('contacts'.toJS);
  final options = <String, Object>{'multiple': false}.jsify();
  final result = await contacts
      .callMethod<JSPromise<JSArray<JSObject>>>(
        'select'.toJS,
        ['name'.toJS, 'tel'.toJS].toJS,
        options,
      )
      .toDart;
  if (result.toDart.isEmpty) return null;
  final selected = result.toDart.first;
  final names = selected.getProperty<JSArray<JSString>?>('name'.toJS)?.toDart;
  final numbers = selected.getProperty<JSArray<JSString>?>('tel'.toJS)?.toDart;
  if (numbers == null || numbers.isEmpty) return null;
  return {
    'name': names?.isNotEmpty == true ? names!.first.toDart : '',
    'number': numbers.first.toDart,
  };
}
