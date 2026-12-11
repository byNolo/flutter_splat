import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('dev.bynolo/feasibility');

/// Opt-in harness screen, not the proposed package widget or controller API.
class LayoutChecksPage extends StatefulWidget {
  const LayoutChecksPage({super.key});
  @override
  State<LayoutChecksPage> createState() => _LayoutChecksPageState();
}

class _LayoutChecksPageState extends State<LayoutChecksPage> {
  final _scroll = ScrollController();
  int? _texture;
  int? _pointer;
  bool _embedded = false, _active = true, _compact = false, _busy = false;
  int _width = 960, _height = 640, _looks = 0, _drags = 0;
  String _phase = 'creating';
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (mounted) setState(() {});
    });
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'status' && mounted) {
        setState(() {
          _phase = (call.arguments as Map)['phase'] as String;
          _error = (call.arguments as Map)['error'] as String?;
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _create());
  }

  Future<void> _snapshot(String label) =>
      _channel.invokeMethod<void>('layoutEvent', {
        'label': label,
        'embedded': _embedded,
        'active': _active,
        'visible': _texture != null,
        'compact': _compact,
        'look_taps': _looks,
        'drag_updates': _drags,
        'scroll_offset': _scroll.hasClients ? _scroll.offset : 0,
        'render_width': _width,
        'render_height': _height,
      });

  Future<void> _create() async {
    if (_busy || _texture != null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await _channel.invokeMethod<int>('createTexture');
      if (!mounted) {
        await _channel.invokeMethod<void>('disposeTexture');
        return;
      }
      setState(() {
        _texture = id;
        _width = 960;
        _height = 640;
        _looks = 0;
        _drags = 0;
        _active = !_embedded;
      });
      await _channel.invokeMethod<void>('start');
      await _snapshot('viewer-created');
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    if (_busy || _texture == null) return;
    setState(() => _busy = true);
    await _channel.invokeMethod<void>('disposeTexture');
    if (!mounted) return;
    setState(() {
      _texture = null;
      _busy = false;
      _phase = 'removed';
    });
    await _snapshot('viewer-removed');
  }

  void _size(int width, int height) {
    if (_texture == null || (_width == width && _height == height)) return;
    final id = _texture;
    _width = width;
    _height = height;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _texture != id) return;
      try {
        await _channel.invokeMethod<void>('resizeTexture', {
          'width': width,
          'height': height,
        });
        await _snapshot('layout-resized');
      } catch (e) {
        if (mounted) setState(() => _error = '$e');
      }
    });
  }

  Widget _viewer() => LayoutBuilder(
    builder: (context, bounds) {
      final ratio = MediaQuery.devicePixelRatioOf(context);
      final scale =
          math.min(
            1.0,
            math.min(
              960 / (bounds.maxWidth * ratio),
              1280 / (bounds.maxHeight * ratio),
            ),
          ) *
          (_compact ? 0.5 : 1.0);
      _size(
        (bounds.maxWidth * ratio * scale).round().clamp(160, 960),
        (bounds.maxHeight * ratio * scale).round().clamp(160, 1280),
      );
      return ClipRRect(
        borderRadius: BorderRadius.circular(_embedded ? 16 : 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_texture != null)
              RawGestureDetector(
                // Own pointers only inside an activated viewer. Outside content
                // keeps its normal scroll recognizer; inactive viewers claim none.
                gestures: _active
                    ? {
                        EagerGestureRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                              EagerGestureRecognizer
                            >(() => EagerGestureRecognizer(), (_) {}),
                      }
                    : const {},
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _active
                      ? (event) => _pointer ??= event.pointer
                      : null,
                  onPointerMove: _active
                      ? (event) {
                          if (event.pointer != _pointer ||
                              _phase != 'interactive') {
                            return;
                          }
                          _drags++;
                          _channel.invokeMethod<void>('lookBy', {
                            'yaw': -event.delta.dx * 0.006,
                            'pitch': -event.delta.dy * 0.006,
                          });
                          setState(() {});
                        }
                      : null,
                  onPointerUp: (event) {
                    if (event.pointer != _pointer) return;
                    _pointer = null;
                    _snapshot('explore-drag-ended');
                  },
                  onPointerCancel: (_) => _pointer = null,
                  child: Texture(textureId: _texture!),
                ),
              )
            else
              const ColoredBox(
                color: Colors.black,
                child: Center(child: Text('Viewer removed')),
              ),
            if (_texture != null && !_active)
              Center(
                child: FilledButton(
                  onPressed: () {
                    setState(() => _active = true);
                    _snapshot('exploration-activated');
                  },
                  child: const Text('Activate to explore'),
                ),
              ),
            if (_texture != null && _active)
              Positioned(
                top: 8,
                right: 8,
                child: FilledButton(
                  onPressed: () {
                    setState(() => _active = false);
                    _snapshot('exploration-deactivated');
                  },
                  child: const Text('Done exploring'),
                ),
              ),
            if (_texture != null)
              Positioned(
                left: 8,
                bottom: 8,
                child: Row(
                  children: [
                    FilledButton(
                      onPressed: !_active
                          ? null
                          : () async {
                              await _channel.invokeMethod<void>('look');
                              if (mounted) setState(() => _looks++);
                              await _snapshot('overlay-look');
                            },
                      child: Text('Look $_looks'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: !_active
                          ? null
                          : () async {
                              await _channel.invokeMethod<void>('moveStep');
                              await _snapshot('overlay-forward');
                            },
                      child: const Text('Forward'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    _channel.invokeMethod<void>('disposeTexture');
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_embedded ? 'Embedded Residence' : 'Dedicated Residence'),
    ),
    body: _embedded
        ? SingleChildScrollView(
            controller: _scroll,
            child: Column(
              children: [
                const SizedBox(
                  height: 100,
                  child: Center(
                    child: Text(
                      'Scroll first — viewer is inactive until activated',
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(height: 260, child: _viewer()),
                ),
                const SizedBox(
                  height: 80,
                  child: Center(child: Text('Content after the viewer')),
                ),
                ...List.generate(
                  10,
                  (i) => SizedBox(
                    height: 100,
                    child: Center(child: Text('Application content ${i + 1}')),
                  ),
                ),
              ],
            ),
          )
        : _viewer(),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$_phase · looks $_looks · drags $_drags · scroll ${_scroll.hasClients ? _scroll.offset.round() : 0}',
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _embedded = !_embedded;
                      _active = !_embedded;
                    });
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _snapshot('layout-switched'),
                    );
                  },
                  child: Text(_embedded ? 'Dedicated' : 'Embedded'),
                ),
                TextButton(
                  onPressed: _texture == null
                      ? null
                      : () {
                          setState(() => _compact = !_compact);
                        },
                  child: Text(_compact ? 'Restore size' : 'Resize'),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : (_texture == null ? _create : _remove),
                  child: Text(
                    _texture == null ? 'Recreate viewer' : 'Remove viewer',
                  ),
                ),
                TextButton(
                  onPressed: () => _snapshot('snapshot'),
                  child: const Text('Snapshot'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
