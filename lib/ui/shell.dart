import 'package:flutter/material.dart';

import '../app/engine_controller.dart';
import '../engine/models.dart';
import '../engine/view_state.dart';
import 'glass.dart';

class ManageApp extends StatefulWidget {
  const ManageApp({super.key, required this.controller, this.bindSensors = false});

  final EngineController controller;
  final bool bindSensors;

  @override
  State<ManageApp> createState() => _ManageAppState();
}

class _ManageAppState extends State<ManageApp> {
  @override
  void initState() {
    super.initState();
    widget.controller.start();
  }

  @override
  void didUpdateWidget(ManageApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      widget.controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Manage',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Nunito',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD7C4F7), brightness: Brightness.light),
        splashFactory: NoSplash.splashFactory,
      ),
      home: RootShell(key: ObjectKey(widget.controller), controller: widget.controller),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key, required this.controller});

  final EngineController controller;

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      TodayPage(controller: widget.controller),
      PlacesPage(controller: widget.controller),
      LogPage(controller: widget.controller),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BubbleBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(child: pages[_index]),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: GlassPanel(
                  radius: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      _NavButton(label: 'Today', selected: _index == 0, onTap: () => setState(() => _index = 0)),
                      _NavButton(label: 'Places', selected: _index == 1, onTap: () => setState(() => _index = 1)),
                      _NavButton(label: 'Log', selected: _index == 2, onTap: () => setState(() => _index = 2)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: selected ? const Color(0xFF2B2440) : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : const Color(0xFF6E6484),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TodayPage extends StatelessWidget {
  const TodayPage({super.key, required this.controller});

  final EngineController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final view = buildToday(controller.state);
        final pending = controller.state.pending;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            const Text('Today', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Color(0xFF2B2440))),
            const SizedBox(height: 6),
            const Text(
              'I learn places and ask once before I mark them.',
              style: TextStyle(color: Color(0xFF6E6484), fontSize: 16),
            ),
            const SizedBox(height: 22),
            Center(child: BlobFace(mood: view.mood.name)),
            const SizedBox(height: 16),
            Text(
              view.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFF2B2440)),
            ),
            const SizedBox(height: 6),
            Text(view.subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF6E6484), fontSize: 16)),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: _Bubble(label: 'Ring', value: view.ring)),
                const SizedBox(width: 10),
                Expanded(child: _Bubble(label: 'Wi-Fi', value: view.wifi)),
                const SizedBox(width: 10),
                Expanded(child: _Bubble(label: 'Bluetooth', value: view.bluetooth)),
              ],
            ),
            if (!controller.locationGranted && controller.ready) ...[
              const SizedBox(height: 14),
              const GlassPanel(
                child: Text(
                  'Location lets me learn home and quiet places. You can allow it when the phone asks.',
                  style: TextStyle(color: Color(0xFF2B2440), fontSize: 15),
                ),
              ),
            ],
            if (pending != null && pending.kind != NoticeKind.done) ...[
              const SizedBox(height: 14),
              GlassPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pending.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF2B2440))),
                    const SizedBox(height: 6),
                    Text(pending.body, style: const TextStyle(color: Color(0xFF6E6484), fontSize: 15)),
                    const SizedBox(height: 14),
                    if (pending.kind == NoticeKind.confirm)
                      Row(
                        children: [
                          _DecisionButton(
                            label: 'Yes',
                            filled: true,
                            key: const Key('decide-yes'),
                            onTap: () => controller.decide(Decision.yes),
                          ),
                          const SizedBox(width: 8),
                          _DecisionButton(
                            label: 'No',
                            key: const Key('decide-no'),
                            onTap: () => controller.decide(Decision.no),
                          ),
                          const SizedBox(width: 8),
                          _DecisionButton(
                            label: 'Later',
                            key: const Key('decide-later'),
                            onTap: () => controller.decide(Decision.later),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          _DecisionButton(
                            label: pending.actionLabel,
                            filled: true,
                            key: const Key('decide-step'),
                            onTap: () => controller.decide(Decision.yes),
                          ),
                          const SizedBox(width: 8),
                          _DecisionButton(
                            label: 'Not now',
                            key: const Key('decide-later'),
                            onTap: () => controller.decide(Decision.later),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class PlacesPage extends StatelessWidget {
  const PlacesPage({super.key, required this.controller});

  final EngineController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final places = controller.state.places;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            const Text('Places', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Color(0xFF2B2440))),
            const SizedBox(height: 6),
            const Text(
              'Marked places can change the phone. The rest stay in learning.',
              style: TextStyle(color: Color(0xFF6E6484), fontSize: 16),
            ),
            const SizedBox(height: 16),
            if (places.isEmpty)
              const GlassPanel(
                child: Text(
                  'No places yet. A few nights at home is enough for me to ask.',
                  style: TextStyle(color: Color(0xFF2B2440), fontSize: 16),
                ),
              ),
            for (final place in places) ...[
              GlassPanel(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.label.isEmpty ? place.kind.name : place.label,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF2B2440)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${place.supportDays.length} visits · ${place.radiusM.round()} m',
                            style: const TextStyle(color: Color(0xFF6E6484)),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      statusLabel(place.status),
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF2B2440)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class LogPage extends StatelessWidget {
  const LogPage({super.key, required this.controller});

  final EngineController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final lines = controller.state.log.reversed.toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            const Text('Log', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Color(0xFF2B2440))),
            const SizedBox(height: 6),
            const Text(
              'Learning stays here. I only pop up when a choice or a change matters.',
              style: TextStyle(color: Color(0xFF6E6484), fontSize: 16),
            ),
            const SizedBox(height: 16),
            if (lines.isEmpty)
              const GlassPanel(
                child: Text(
                  'I am learning quietly. Nothing to confirm yet.',
                  style: TextStyle(color: Color(0xFF2B2440), fontSize: 16),
                ),
              ),
            for (final line in lines) ...[
              GlassPanel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                radius: 24,
                child: Text(line, style: const TextStyle(color: Color(0xFF2B2440), fontSize: 15)),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF6E6484), fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF2B2440), fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _DecisionButton extends StatelessWidget {
  const _DecisionButton({required this.label, required this.onTap, this.filled = false, super.key});

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: filled ? const Color(0xFF2B2440) : Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800, color: filled ? Colors.white : const Color(0xFF2B2440)),
            ),
          ),
        ),
      ),
    );
  }
}
