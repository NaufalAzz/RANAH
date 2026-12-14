import 'dart:async';

import 'package:web/web.dart' as web;

String readWebPath() => web.window.location.pathname;

void pushWebPath(String path) => web.window.history.pushState(null, '', path);

void replaceWebPath(String path) =>
    web.window.history.replaceState(null, '', path);

StreamSubscription<void> listenWebHistory(void Function() listener) =>
    web.EventStreamProviders.popStateEvent
        .forTarget(web.window)
        .listen((_) => listener());
