import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sdui_core/sdui_core.dart' show SduiScope, SduiScreen;
import 'package:sdui_core/src/exceptions/sdui_exceptions.dart';
import 'package:sdui_core/src/models/sdui_action.dart';
import 'package:sdui_core/src/utils/sdui_logger.dart';
import 'package:url_launcher/url_launcher.dart';

/// Context passed to every [SduiActionHandler] and [SduiActionMiddleware].
@immutable
final class SduiActionContext {
  /// Creates a [SduiActionContext].
  const SduiActionContext({
    required this.flutterContext,
    required this.nodeProps,
    required this.nodePath,
    this.navigatorKey,
  });

  /// The ambient Flutter [BuildContext] at the time the action fired.
  ///
  /// Prefer [navigator] for navigation — it stays valid across async gaps.
  final BuildContext flutterContext;

  /// Optional [GlobalKey] for the app's root [NavigatorState].
  ///
  /// Provide this via [SduiScope] to keep navigation safe across async
  /// middleware and long-running action handlers:
  /// ```dart
  /// SduiScope(navigatorKey: myNavigatorKey, child: ...)
  /// ```
  final GlobalKey<NavigatorState>? navigatorKey;

  /// The `props` map of the node that triggered the action.
  final Map<String, Object?> nodeProps;

  /// Dot-separated path of the triggering node.
  final String nodePath;

  /// Returns a [NavigatorState] safely, even after async gaps.
  ///
  /// Resolution order:
  /// 1. [navigatorKey]`.currentState` — never goes stale.
  /// 2. [Navigator.maybeOf]([flutterContext]) if the context is still mounted.
  /// 3. `null` — caller should treat navigation as a no-op.
  NavigatorState? get navigator =>
      navigatorKey?.currentState ??
      (flutterContext.mounted ? Navigator.maybeOf(flutterContext) : null);
}

/// Return value from an [SduiActionHandler].
@immutable
final class SduiActionResult {
  const SduiActionResult._({
    required this.isSuccess,
    this.data,
    this.message,
    this.error,
  });

  /// Creates a successful result, optionally carrying [data].
  const SduiActionResult.success({Object? data})
      : this._(isSuccess: true, data: data);

  /// Creates a failure result with a required [message].
  const SduiActionResult.failure({required String message, Object? error})
      : this._(isSuccess: false, message: message, error: error);

  /// Whether the action completed without error.
  final bool isSuccess;

  /// Optional data returned by the handler.
  final Object? data;

  /// Failure description (only set when [isSuccess] is `false`).
  final String? message;

  /// The underlying error object (only set on failure).
  final Object? error;
}

/// An async function that handles a dispatched [SduiAction].
typedef SduiActionHandler = Future<SduiActionResult> Function(
  SduiAction action,
  SduiActionContext ctx,
);

/// Callback injected by [SduiScreen] to render overlay actions
/// (show_bottom_sheet, show_dialog) without creating a circular import
/// between the action registry and the renderer.
typedef SduiOverlayCallback = Future<SduiActionResult> Function(
  SduiAction action,
  SduiActionContext ctx,
);

/// Middleware that intercepts every action before it reaches the handler.
///
/// Call [next] to proceed to the next middleware or the final handler.
/// Return a result directly to short-circuit.
typedef SduiActionMiddleware = Future<SduiActionResult> Function(
  SduiAction action,
  SduiActionContext ctx,
  Future<SduiActionResult> Function() next,
);

/// Registry that maps event names to [SduiActionHandler] functions.
///
/// Each instance is fully isolated — create per-test instances:
/// ```dart
/// final reg = SduiActionRegistry()
///   ..register('add_to_cart', myHandler);
/// ```
///
/// The five built-in action types ([SduiActionType]) are handled automatically
/// without registration. Custom events are layered on top.
final class SduiActionRegistry {
  /// Creates an empty registry.
  SduiActionRegistry({this.onUnhandled});

  /// Called when a dispatched event has no registered handler.
  ///
  /// Useful for logging unknown events in production.
  final void Function(String eventName)? onUnhandled;

  /// The shared default registry used by [SduiScope].
  static final SduiActionRegistry defaults = SduiActionRegistry();

  final Map<String, SduiActionHandler> _handlers = {};
  final List<SduiActionMiddleware> _middlewares = [];

  // Debounce: track last-fired timestamp per event.
  final Map<String, DateTime> _lastFired = {};

  /// Registers [handler] for [eventName].
  ///
  /// Overwrites any previously registered handler for the same name.
  void register(String eventName, SduiActionHandler handler) {
    _handlers[eventName] = handler;
  }

  /// Appends [middleware] to the execution chain.
  ///
  /// Middlewares run in registration order before the final handler.
  void addMiddleware(SduiActionMiddleware middleware) {
    _middlewares.add(middleware);
  }

  /// Returns `true` if a handler is registered for [eventName].
  bool hasHandler(String eventName) => _handlers.containsKey(eventName);

  /// Removes the handler for [eventName].
  void unregister(String eventName) => _handlers.remove(eventName);

  /// Removes all handlers, middlewares, and debounce state.
  void clear() {
    _handlers.clear();
    _middlewares.clear();
    _lastFired.clear();
  }

  /// Returns a new registry that fires [onEvent] before every dispatch,
  /// then delegates to this registry. Used by [SduiScreen] for analytics.
  SduiActionRegistry withEventInterceptor(
    void Function(String, Map<String, Object?>)? onEvent,
  ) =>
      onEvent == null
          ? this
          : _InterceptedRegistry(delegate: this, onEvent: onEvent);

  /// Returns a new registry that intercepts overlay actions
  /// (show_bottom_sheet, show_dialog) and routes them through [callback].
  ///
  /// [SduiScreen] uses this to inject a renderer-aware overlay handler without
  /// creating a circular import between the action registry and the renderer.
  SduiActionRegistry withOverlayCallback(SduiOverlayCallback callback) =>
      _OverlayRegistry(delegate: this, callback: callback);

  /// Dispatches [action] through the middleware chain and then to the handler.
  ///
  /// Built-in [SduiActionType] values are handled automatically.
  /// Unhandled custom events call [onUnhandled] (if set) and throw
  /// [SduiActionException].
  Future<SduiActionResult> dispatch(
    String eventName,
    SduiAction action,
    SduiActionContext ctx,
  ) =>
      _dispatchThroughChain(
        action,
        ctx,
        eventName: eventName,
        terminal: _executeBuiltIn,
      );

  /// Runs [action] through debounce + this registry's middleware chain, then
  /// invokes [terminal] as the final step.
  ///
  /// Used by [dispatch] and by [_OverlayRegistry] so overlay actions still
  /// observe debounce and middleware registered on the underlying registry.
  Future<SduiActionResult> _dispatchThroughChain(
    SduiAction action,
    SduiActionContext ctx, {
    required String eventName,
    required Future<SduiActionResult> Function(SduiAction, SduiActionContext)
        terminal,
  }) async {
    // Debounce check — record the attempt optimistically so concurrent
    // dispatches within the window are also swallowed, but roll back if the
    // handler fails so an immediate retry is not blocked.
    final debounceMs = action.debounceMs;
    DateTime? rolledBackTo;
    var recorded = false;
    if (debounceMs != null && debounceMs > 0) {
      final last = _lastFired[eventName];
      if (last != null) {
        final elapsed = DateTime.now().difference(last).inMilliseconds;
        if (elapsed < debounceMs) {
          SduiLogger.action(
            'Debounced "$eventName" (${elapsed}ms < ${debounceMs}ms)',
          );
          return const SduiActionResult.success();
        }
      }
      rolledBackTo = last;
      _lastFired[eventName] = DateTime.now();
      recorded = true;
    }

    void rollbackDebounce() {
      if (!recorded) return;
      if (rolledBackTo == null) {
        _lastFired.remove(eventName);
      } else {
        _lastFired[eventName] = rolledBackTo;
      }
    }

    SduiLogger.action('Dispatch "$eventName" via ${action.type}');

    final chain =
        _middlewares.reversed.fold<Future<SduiActionResult> Function()>(
      () => terminal(action, ctx),
      (next, mw) => () => mw(action, ctx, next),
    );

    try {
      final result = await chain();
      if (!result.isSuccess) rollbackDebounce();
      return result;
    } catch (_) {
      rollbackDebounce();
      rethrow;
    }
  }

  Future<SduiActionResult> _executeBuiltIn(
    SduiAction action,
    SduiActionContext ctx,
  ) async {
    switch (action.type) {
      case SduiActionType.navigate:
        final route = action.payload['route'] as String? ?? action.event;
        // Use ctx.navigator to stay safe across async middleware gaps.
        ctx.navigator?.pushNamed(route);
        return const SduiActionResult.success();

      case SduiActionType.openUrl:
        final raw = action.payload['url'] as String? ?? action.event;
        final uri = Uri.tryParse(raw);
        if (uri != null) {
          await launchUrl(uri);
          return const SduiActionResult.success();
        }
        return SduiActionResult.failure(
          message: 'Invalid URL: "$raw"',
        );

      case SduiActionType.copyToClipboard:
        final text = action.payload['text'] as String? ??
            ctx.nodeProps['text'] as String? ??
            '';
        await Clipboard.setData(ClipboardData(text: text));
        return const SduiActionResult.success();

      case SduiActionType.showSnackbar:
        final msg = action.payload['message'] as String? ?? '';
        if (ctx.flutterContext.mounted) {
          ScaffoldMessenger.of(ctx.flutterContext)
              .showSnackBar(SnackBar(content: Text(msg)));
        }
        return const SduiActionResult.success();

      case SduiActionType.dismissBottomSheet:
        ctx.navigator?.pop();
        return const SduiActionResult.success();

      // show_bottom_sheet and show_dialog are handled by the overlay callback
      // injected via withOverlayCallback (SduiScreen) when present.
      //
      // refresh is a no-op built-in: SduiController.refresh() is NOT wired
      // automatically. Register a custom handler for action.event (or call
      // controller.refresh() yourself) to react to refresh actions.
      case SduiActionType.showBottomSheet:
      case SduiActionType.showDialog:
      case SduiActionType.refresh:
        break;

      default:
        break;
    }

    // Custom dispatch.
    final handler = _handlers[action.event];
    if (handler == null) {
      onUnhandled?.call(action.event);
      throw SduiActionException(
        actionName: action.event,
        message: 'No handler registered for event "${action.event}".',
      );
    }
    return handler(action, ctx);
  }
}

// Intercepts overlay action types so show_bottom_sheet and show_dialog can
// be rendered by a renderer-aware callback injected from SduiScreen.
//
// Overlay actions run through the DELEGATE's debounce + middleware chain
// (via _dispatchThroughChain) before the callback; non-overlay actions are
// fully delegated to the wrapped registry.
final class _OverlayRegistry extends SduiActionRegistry {
  _OverlayRegistry({
    required SduiActionRegistry delegate,
    required this.callback,
  }) : _delegate = delegate;

  final SduiActionRegistry _delegate;
  final SduiOverlayCallback callback;

  @override
  Future<SduiActionResult> dispatch(
    String eventName,
    SduiAction action,
    SduiActionContext ctx,
  ) {
    if (action.type == SduiActionType.showBottomSheet ||
        action.type == SduiActionType.showDialog) {
      return _delegate._dispatchThroughChain(
        action,
        ctx,
        eventName: eventName,
        terminal: callback,
      );
    }
    return _delegate.dispatch(eventName, action, ctx);
  }
}

final class _InterceptedRegistry extends SduiActionRegistry {
  _InterceptedRegistry({
    required SduiActionRegistry delegate,
    required this.onEvent,
  }) : _delegate = delegate;

  final SduiActionRegistry _delegate;
  final void Function(String, Map<String, Object?>) onEvent;

  @override
  Future<SduiActionResult> dispatch(
    String eventName,
    SduiAction action,
    SduiActionContext ctx,
  ) async {
    onEvent(eventName, action.payload);
    return _delegate.dispatch(eventName, action, ctx);
  }
}
