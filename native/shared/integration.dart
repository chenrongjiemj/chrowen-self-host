// SPDX-License-Identifier: AGPL-3.0-only
import 'dart:io';
import 'package:flutter/material.dart';
import '../mobile/pages/scan_page.dart';
import '../models/platform_model.dart';
import 'bootstrap.dart';
import 'profile.dart';
import 'setup.dart';
export 'dashboard.dart';
export 'setup.dart' show SelfHostWordmark, selfHostName, labelFor;

SelfHostProfile? _current() {
  try {
    return SelfHostProfile.fromOptions(
        decodeOptions(bind.mainGetOptionsSync()));
  } catch (_) {
    return null;
  }
}

final _revision = ValueNotifier(0);

SelfHostSetup _setup(
    BuildContext context, SelfHostProfile? initial, VoidCallback saved) {
  return SelfHostSetup(
      initial: initial,
      scan: Platform.isAndroid
          ? () => Navigator.push<String>(
              context, MaterialPageRoute(builder: (_) => ScanPage()))
          : null,
      onApply: (profile) async {
        if (bind.isDisableSettings())
          throw StateError('Network settings are locked');
        await applyServer(bind, profile, Platform.isAndroid);
        _revision.value++;
        if (context.mounted) saved();
      });
}

// Home UI is mounted only once a validated profile has been saved.
class SelfHostGate extends StatefulWidget {
  const SelfHostGate({super.key, required this.child});
  final Widget child;
  @override
  State<SelfHostGate> createState() => _SelfHostGateState();
}

class _SelfHostGateState extends State<SelfHostGate> {
  late bool ready = _current() != null;
  @override
  Widget build(BuildContext context) => ready
      ? widget.child
      : _setup(context, null, () => setState(() => ready = true));
}

Future<void> openServerEditor(BuildContext context) async {
  if (bind.isDisableSettings()) return;
  final current = _current();
  if (current == null) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (page) =>
          _setup(page, current, () => Navigator.of(page).pop())));
}

class SelfHostServerButton extends StatelessWidget {
  const SelfHostServerButton({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
      valueListenable: _revision,
      builder: (context, _, __) {
        final ip = _current()?.ip ?? '';
        final hint = labelFor('更换服务器', 'Change server');
        final action =
            bind.isDisableSettings() ? null : () => openServerEditor(context);
        if (compact)
          return IconButton(
              onPressed: action,
              tooltip: '$hint  $ip',
              icon: const Icon(Icons.dns_outlined));
        return Tooltip(
            message: hint,
            child: TextButton.icon(
                onPressed: action,
                icon: const Icon(Icons.dns_outlined, size: 16),
                label: Text(ip,
                    style: const TextStyle(
                        fontWeight: FontWeight.w500, fontSize: 13))));
      });
}
