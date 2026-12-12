import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

void main() => runApp(const MaterialApp(home: ResidenceHost()));

class ResidenceHost extends StatefulWidget {
  const ResidenceHost({super.key});

  @override
  State<ResidenceHost> createState() => _ResidenceHostState();
}

class _ResidenceHostState extends State<ResidenceHost> {
  MethodChannel? _channel;
  String _status = 'Waiting for Metal';
  bool _ready = false;
  int _looks = 0;
  String _diagnostic = '';
  bool _embedded = false;
  bool _active = false;
  bool _visible = true;
  bool _small = false;
  final _viewerKey = GlobalKey();
  final _scroll = ScrollController();

  Future<void> _remove() async {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    setState(() => _visible = false);
  }

  Future<void> _snapshot() async {
    final value = await _channel?.invokeMapMethod<String, dynamic>('snapshot');
    final box = _viewerKey.currentContext?.findRenderObject() as RenderBox?;
    final top = box?.localToGlobal(Offset.zero).dy;
    final recorded = await const MethodChannel('residence/diagnostics')
        .invokeMapMethod<String, dynamic>('record', {
          ...?value,
          'scroll': _scroll.offset,
          'viewer_top': top,
          'visible': _visible,
          'active': _active,
          'embedded': _embedded,
        });
    if (mounted)
      setState(() => _diagnostic = 'Diagnostic ${jsonEncode(recorded)}');
  }

  Future<void> _viewCreated(int id) async {
    if (!mounted) return;
    final channel = MethodChannel('residence/view/$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'status') {
        _updateStatus(Map<Object?, Object?>.from(call.arguments as Map));
      }
    });
    final status = await channel.invokeMapMethod<Object?, Object?>('status');
    if (status != null) _updateStatus(status);
  }

  void _updateStatus(Map<Object?, Object?> status) {
    if (!mounted) return;
    setState(() {
      _status = status['text'] as String;
      _ready = status['ready'] as bool;
    });
  }

  Future<void> _look() async {
    final accepted = await _channel?.invokeMethod<bool>('look');
    if (mounted && accepted == true) setState(() => _looks++);
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controls = Wrap(
      spacing: 6,
      children: [
        FilledButton(
          onPressed: _ready ? _look : null,
          child: Text('Look +15° ($_looks)'),
        ),
        FilledButton(
          onPressed: _ready
              ? () => _channel?.invokeMethod<void>('forward')
              : null,
          child: const Text('Forward'),
        ),
        if (_embedded)
          FilledButton(
            onPressed: () => setState(() => _active = !_active),
            child: Text(_active ? 'Done exploring' : 'Explore'),
          ),
      ],
    );
    final viewer = _visible
        ? SizedBox(
            key: _viewerKey,
            height: _small ? 180 : (_embedded ? 300 : 500),
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: UiKitView(
                    viewType: 'residence/metal',
                    onPlatformViewCreated: _viewCreated,
                  ),
                ),
                IgnorePointer(
                  ignoring: _embedded && !_active,
                  child: RawGestureDetector(
                    key: ValueKey(_active || !_embedded),
                    behavior: HitTestBehavior.opaque,
                    gestures: (_active || !_embedded)
                        ? <Type, GestureRecognizerFactory>{
                            EagerGestureRecognizer:
                                GestureRecognizerFactoryWithHandlers<
                                  EagerGestureRecognizer
                                >(EagerGestureRecognizer.new, (instance) {}),
                          }
                        : const <Type, GestureRecognizerFactory>{},
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerMove: (_active || !_embedded)
                          ? (event) {
                              _channel?.invokeMethod<void>('pan', [
                                -event.delta.dx * 0.005,
                                -event.delta.dy * 0.005,
                              ]);
                            }
                          : null,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: ColoredBox(
                    color: const Color(0xb3000000),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _status,
                            style: const TextStyle(color: Colors.white),
                          ),
                          controls,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        : const SizedBox(
            height: 120,
            child: Center(child: Text('Viewer removed')),
          );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Residence feasibility'),
        actions: [
          TextButton(onPressed: _snapshot, child: const Text('Snapshot')),
        ],
      ),
      body: SingleChildScrollView(
        controller: _scroll,
        child: Column(
          children: [
            Wrap(
              children: [
                TextButton(
                  onPressed: _ready
                      ? () => _channel?.invokeMethod<void>('run')
                      : null,
                  child: const Text('Run 10 minutes'),
                ),
                TextButton(
                  onPressed: () => _channel?.invokeMethod<void>('share'),
                  child: const Text('Share results'),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _embedded = !_embedded;
                    _active = false;
                  }),
                  child: Text(_embedded ? 'Dedicated' : 'Embedded'),
                ),
                TextButton(
                  onPressed: () => setState(() => _small = !_small),
                  child: const Text('Resize'),
                ),
                TextButton(
                  onPressed: _visible
                      ? _remove
                      : () => setState(() {
                          _visible = true;
                          _ready = false;
                        }),
                  child: Text(_visible ? 'Remove' : 'Recreate'),
                ),
              ],
            ),
            if (_diagnostic.isNotEmpty)
              Semantics(
                label: _diagnostic,
                child: const Text("Snapshot recorded"),
                excludeSemantics: true,
              ),
            viewer,
            if (_embedded)
              const SizedBox(
                height: 900,
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Scroll this page. Choose Explore to move the camera inside the viewer.',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
