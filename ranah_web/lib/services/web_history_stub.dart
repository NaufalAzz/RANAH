import 'dart:async';

String readWebPath() => '';

void pushWebPath(String path) {}

void replaceWebPath(String path) {}

StreamSubscription<void> listenWebHistory(void Function() listener) =>
    const Stream<void>.empty().listen((_) {});
