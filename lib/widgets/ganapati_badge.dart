import 'dart:async';

import 'package:flutter/material.dart';

import '../services/festival_calendar_service.dart';
import '../services/national_day_service.dart';

class GanapatiBadge extends StatelessWidget {
  const GanapatiBadge({super.key, required this.diameter});
  final double diameter;

  @override
  Widget build(BuildContext context) => Container(
    width: diameter, height: diameter, padding: EdgeInsets.all(diameter * .12),
    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xff633720)),
    child: ColorFiltered(colorFilter: const ColorFilter.matrix([
      0,0,0,0,255, 0,0,0,0,255, 0,0,0,0,255, -.299,-.587,-.114,1,0,
    ]), child: Image.asset('assets/images/ganapati_sketch.png', semanticLabel: 'Ganapati', fit: BoxFit.contain)),
  );
}

class FestivalProfilePhoto extends StatefulWidget {
  const FestivalProfilePhoto({super.key, required this.diameter, required this.child, this.enabled = true});
  final bool enabled;
  final double diameter;
  final Widget child;
  @override
  State<FestivalProfilePhoto> createState() => _FestivalProfilePhotoState();
}

class _FestivalProfilePhotoState extends State<FestivalProfilePhoto> with WidgetsBindingObserver {
  Timer? _timer;
  bool _active = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.enabled) _refresh();
  }

  @override
  void didUpdateWidget(FestivalProfilePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _timer?.cancel();
      _active = false;
      if (widget.enabled) _refresh();
    }
  }

  Future<void> _refresh() async {
    final country = await NationalDayService.selectedCountry();
    if (!mounted || !widget.enabled) return;
    final now = DateTime.now();
    final active = FestivalCalendarService.activeWindowsOn(now, countryCode: country)
        .any((window) => window.kind == FestivalKind.ganapati);
    if (_active != active) setState(() => _active = active);
    _timer?.cancel();
    _timer = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), _refresh);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.enabled && state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _active ? GanapatiBadge(diameter: widget.diameter) : widget.child;
}