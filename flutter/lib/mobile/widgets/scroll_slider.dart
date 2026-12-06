// Spring-return scroll slider ("jog lever") for the mobile remote page.
//
// A vertical slot with a knob in the middle. Drag the knob up/down:
// the farther from the centre, the faster the remote scrolls (rate control,
// like a joystick). Release and the knob springs back to the centre and
// scrolling stops.
//
// It lives in the layer above the canvas gesture region (see
// `withKeyHelpTools` in remote_page.dart), so touches on it never reach the
// canvas recognizers and are not sent to the remote as mouse events.

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_hbb/models/input_model.dart';

const double _kSlotWidth = 44;
const double _kSlotHeight = 200;
const double _kKnobSize = 44;
const double _kEdgeMargin = 6;
// Fraction of travel near the centre that does nothing.
const double _kDeadZone = 0.15;
// Wheel ticks per second at the edge of the dead zone and at full travel.
const double _kMinTicksPerSec = 3;
const double _kMaxTicksPerSec = 30;
const int _kTimerMillis = 40;

class ScrollSlider extends StatefulWidget {
  final InputModel inputModel;
  const ScrollSlider({super.key, required this.inputModel});

  @override
  State<ScrollSlider> createState() => _ScrollSliderState();
}

class _ScrollSliderState extends State<ScrollSlider>
    with SingleTickerProviderStateMixin {
  static const double _maxTravel = (_kSlotHeight - _kKnobSize) / 2;

  // Knob offset from the centre in pixels; negative = up.
  double _offset = 0;
  bool _dragging = false;
  bool _wasActive = false;
  double _accumulator = 0;
  Timer? _timer;
  late final AnimationController _spring;
  Animation<double>? _springAnim;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() {
        if (_springAnim != null) setState(() => _offset = _springAnim!.value);
      });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _spring.dispose();
    super.dispose();
  }

  // -1..1, positive = scroll up (wheel y > 0, same as the existing up button).
  double get _ratio => (-_offset / _maxTravel).clamp(-1.0, 1.0);

  double get _ticksPerSec {
    final a = _ratio.abs();
    if (a < _kDeadZone) return 0;
    final t = (a - _kDeadZone) / (1 - _kDeadZone); // 0..1
    return _kMinTicksPerSec + (_kMaxTicksPerSec - _kMinTicksPerSec) * t * t;
  }

  void _onStart(DragStartDetails d) {
    _spring.stop();
    _springAnim = null;
    _dragging = true;
    _accumulator = 0;
    _timer?.cancel();
    _timer = Timer.periodic(
        const Duration(milliseconds: _kTimerMillis), (_) => _tick());
    setState(() {});
  }

  void _onUpdate(DragUpdateDetails d) {
    setState(() {
      _offset = (_offset + d.delta.dy).clamp(-_maxTravel, _maxTravel);
    });
    final active = _ticksPerSec > 0;
    if (active != _wasActive) {
      HapticFeedback.selectionClick();
      _wasActive = active;
    }
  }

  void _tick() {
    final rate = _ticksPerSec;
    if (rate <= 0) {
      _accumulator = 0;
      return;
    }
    _accumulator += rate * _kTimerMillis / 1000;
    final n = _accumulator.floor();
    if (n > 0) {
      _accumulator -= n;
      widget.inputModel.scroll(_ratio > 0 ? n : -n);
    }
  }

  void _release() {
    _timer?.cancel();
    _timer = null;
    _dragging = false;
    _wasActive = false;
    _accumulator = 0;
    _springAnim = Tween<double>(begin: _offset, end: 0)
        .animate(CurvedAnimation(parent: _spring, curve: Curves.easeOutBack));
    _spring.forward(from: 0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final active = _ticksPerSec > 0;
    return Positioned(
      right: _kEdgeMargin,
      top: max(0.0, (size.height - _kSlotHeight) / 2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: _onStart,
        onVerticalDragUpdate: _onUpdate,
        onVerticalDragEnd: (_) => _release(),
        onVerticalDragCancel: _release,
        child: Container(
          width: _kSlotWidth,
          height: _kSlotHeight,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(_dragging ? 0.45 : 0.25),
            borderRadius: BorderRadius.circular(_kSlotWidth / 2),
            border: Border.all(color: Colors.white.withOpacity(0.5), width: 1),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Centre line of the slot.
              Container(
                  width: 2,
                  height: _kSlotHeight - 24,
                  color: Colors.white.withOpacity(0.25)),
              Positioned(
                  top: 4,
                  child: Icon(Icons.keyboard_arrow_up,
                      size: 16, color: Colors.white.withOpacity(0.5))),
              Positioned(
                  bottom: 4,
                  child: Icon(Icons.keyboard_arrow_down,
                      size: 16, color: Colors.white.withOpacity(0.5))),
              Transform.translate(
                offset: Offset(0, _offset),
                child: Container(
                  width: _kKnobSize - 6,
                  height: _kKnobSize - 6,
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.blue.withOpacity(0.85)
                        : Colors.white.withOpacity(_dragging ? 0.85 : 0.6),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.unfold_more,
                      size: 18, color: Colors.black.withOpacity(0.6)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
