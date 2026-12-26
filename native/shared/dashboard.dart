// SPDX-License-Identifier: AGPL-3.0-only
import 'package:flutter/material.dart';
import 'setup.dart';

const _radius = BorderRadius.all(Radius.circular(11));
bool _dark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;
Color _ink(BuildContext context) =>
    Color(_dark(context) ? 0xfff1f5f9 : 0xff13203c);
Color _blue(BuildContext context) =>
    Color(_dark(context) ? 0xffb0beff : 0xff3451d1);
Color _sub(BuildContext context) =>
    Color(_dark(context) ? 0xffb2c0d6 : 0xff566784);
Color _edge(BuildContext context) =>
    Color(_dark(context) ? 0xff33415d : 0xffdfe6f1);
Color hostCanvas(BuildContext context) =>
    Color(_dark(context) ? 0xff101727 : 0xfff5f8fe);

class _Panel extends StatelessWidget {
  const _Panel(this.children, {this.dense = false});
  final List<Widget> children;
  final bool dense;
  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: BoxDecoration(
          color: Color(_dark(context) ? 0xff192236 : 0xffffffff),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: _edge(context)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x08163263), offset: Offset(0, 5), blurRadius: 18)
          ]),
      child: Material(
          type: MaterialType.transparency,
          child: Padding(
              padding: EdgeInsets.all(dense ? 14 : 20),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children))));
}

class _Heading extends StatelessWidget {
  const _Heading(this.icon, this.title, {this.end});
  final IconData icon;
  final String title;
  final Widget? end;
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
                color: _blue(context).withOpacity(.09), borderRadius: _radius),
            child: Icon(icon, color: _blue(context), size: 19)),
        const SizedBox(width: 10),
        Expanded(
            child: Text(title,
                style: TextStyle(
                    color: _ink(context),
                    fontSize: 16,
                    fontWeight: FontWeight.w700))),
        if (end != null) end!,
      ]);
}

class SelfHostDevicePane extends StatefulWidget {
  const SelfHostDevicePane(
      {super.key,
      required this.server,
      required this.id,
      required this.password,
      required this.outgoingOnly,
      required this.passwordDisabledReason,
      required this.generating,
      required this.copy,
      required this.refresh,
      this.security,
      this.settings});
  final Widget server;
  final TextEditingController id, password;
  final bool outgoingOnly;
  final String? passwordDisabledReason;
  final String generating;
  final ValueChanged<String> copy;
  final VoidCallback refresh;
  final VoidCallback? settings, security;
  @override
  State<SelfHostDevicePane> createState() => _SelfHostDevicePaneState();
}

class _SelfHostDevicePaneState extends State<SelfHostDevicePane> {
  bool revealed = false;
  bool ready(String value) =>
      value.isNotEmpty && value != '-' && value != widget.generating;

  @override
  void didUpdateWidget(SelfHostDevicePane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.passwordDisabledReason != null || widget.outgoingOnly)
      revealed = false;
  }

  Widget action(String tip, IconData icon, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      color: _blue(context),
      constraints: const BoxConstraints.tightFor(width: 32, height: 34),
      padding: EdgeInsets.zero);

  Widget value(String text,
          {bool primary = false, VoidCallback? copy}) =>
      Expanded(
          child: GestureDetector(
              onDoubleTap: copy,
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                          text,
                          style: TextStyle(
                              fontSize: primary ? 23 : 20,
                              letterSpacing: .4,
                              fontWeight: FontWeight.w700,
                              color: primary
                                  ? _blue(context)
                                  : _ink(context)))))));

  @override
  Widget build(BuildContext context) {
    final label = TextStyle(fontSize: 13, height: 1.5, color: _sub(context));
    return Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: SelfHostWordmark())),
            if (widget.settings != null)
              action(labelFor('系统设置', 'Settings'), Icons.settings_outlined,
                  widget.settings)
          ]),
          const SizedBox(height: 20),
          if (!widget.outgoingOnly) ...[
            _Panel([
              _Heading(Icons.desktop_windows_outlined,
                  labelFor('本机信息', 'This device')),
              const SizedBox(height: 16),
              Text(labelFor('本机设备 ID', 'Device ID'), style: label),
              ValueListenableBuilder<TextEditingValue>(
                  valueListenable: widget.id,
                  builder: (context, item, _) {
                    final id = item.text.trim();
                    final copyId = ready(id)
                        ? () => widget.copy(id.replaceAll(' ', ''))
                        : null;
                    return Row(children: [
                      value(id, primary: true, copy: copyId),
                      action(labelFor('复制设备 ID', 'Copy ID'), Icons.copy_rounded,
                          copyId)
                    ]);
                  }),
              Divider(height: 26, color: _edge(context)),
              Row(children: [
                Expanded(
                    child: Text(labelFor('临时访问密码', 'One-time password'),
                        style: label)),
                if (widget.passwordDisabledReason == null)
                  action(labelFor('刷新临时密码', 'Refresh password'),
                      Icons.refresh_rounded, () {
                    setState(() => revealed = false);
                    widget.refresh();
                  })
              ]),
              if (widget.passwordDisabledReason != null)
                Text(widget.passwordDisabledReason!,
                    style: TextStyle(
                        color: _ink(context), fontWeight: FontWeight.w600))
              else
                ValueListenableBuilder<TextEditingValue>(
                    valueListenable: widget.password,
                    builder: (context, item, _) {
                      final password = item.text;
                      final available = ready(password);
                      final copyPass =
                          available ? () => widget.copy(password) : null;
                      return Row(children: [
                        value(
                            !available
                                ? widget.generating
                                : revealed
                                    ? password
                                    : '••••••',
                            copy: copyPass),
                        action(
                            revealed
                                ? labelFor('隐藏密码', 'Hide password')
                                : labelFor('显示密码', 'Show password'),
                            revealed
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            available
                                ? () => setState(() => revealed = !revealed)
                                : null),
                        action(labelFor('复制临时密码', 'Copy password'),
                            Icons.copy_rounded, copyPass)
                      ]);
                    }),
              if (widget.security != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: _blue(context),
                        minimumSize: const Size(0, 38),
                        side: BorderSide(color: _edge(context)),
                        shape: const RoundedRectangleBorder(
                            borderRadius: _radius)),
                    onPressed: widget.security,
                    icon: const Icon(Icons.shield_outlined, size: 17),
                    label: Text(labelFor('访问权限与密码', 'Access & passwords'))),
              ],
            ], dense: true),
            const SizedBox(height: 10),
            Text(
                labelFor('仅向信任的人分享设备 ID 和密码。',
                    'Only share your ID and password with someone you trust.'),
                style: label),
          ],
          const SizedBox(height: 18),
          _Panel([
            Text(labelFor('自托管服务器', 'Your server'), style: label),
            Align(alignment: Alignment.centerLeft, child: widget.server)
          ], dense: true),
        ]));
  }
}

InputDecoration hostIdDecoration(BuildContext context, {bool focused = false}) {
  final border = OutlineInputBorder(
      borderRadius: _radius, borderSide: BorderSide(color: _edge(context)));
  return InputDecoration(
      filled: true,
      fillColor: hostCanvas(context),
      counterText: '',
      hintText: focused ? null : labelFor('输入对方设备 ID', 'Enter remote ID'),
      hintStyle: TextStyle(
          fontSize: 15, color: _sub(context), fontWeight: FontWeight.w400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: selfHostBlue, width: 1.5)));
}

class SelfHostConnectCard extends StatelessWidget {
  const SelfHostConnectCard(
      {super.key,
      required this.field,
      required this.controller,
      required this.desktop,
      required this.transfer,
      this.more,
      this.server});
  final Widget field;
  final TextEditingController controller;
  final VoidCallback desktop, transfer;
  final Widget? more, server;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final compact = c.maxWidth < 440;
        return _Panel([
          _Heading(Icons.devices_rounded, labelFor('连接远程设备', 'Remote access'),
              end: more),
          if (server != null)
            Align(alignment: Alignment.centerLeft, child: server!),
          SizedBox(height: server == null ? 14 : 4),
          field,
          const SizedBox(height: 12),
          ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final enabled = value.text.trim().isNotEmpty;
                Widget content(IconData icon, String title) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, size: 18),
                      const SizedBox(width: 7),
                      Text(title,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600))
                    ]));
                const shape = RoundedRectangleBorder(borderRadius: _radius);
                const pad = EdgeInsets.symmetric(horizontal: 8);
                final main = FilledButton(
                    style: FilledButton.styleFrom(
                        shape: shape,
                        padding: pad,
                        backgroundColor: selfHostBlue,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: selfHostBlue.withOpacity(.14),
                        disabledForegroundColor: _blue(context)),
                    onPressed: enabled ? desktop : null,
                    child: content(Icons.open_in_new_rounded,
                        labelFor('远程桌面', 'Remote desktop')));
                final files = OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        shape: shape,
                        side: BorderSide(color: _edge(context)),
                        padding: pad,
                        foregroundColor: _blue(context),
                        disabledForegroundColor: _sub(context)),
                    onPressed: enabled ? transfer : null,
                    child: content(Icons.folder_outlined,
                        labelFor('文件传输', 'Transfer files')));
                return SizedBox(
                    height: 44,
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: main),
                          const SizedBox(width: 10),
                          Expanded(child: files)
                        ]));
              })
        ], dense: compact);
      });
}

Color hostPeerTabColor(BuildContext context, bool selected) =>
    selected ? _blue(context) : _sub(context);

String hostPeerTabLabel(int index) => switch (index) {
      0 => labelFor('最近连接', 'Recent'),
      1 => labelFor('收藏', 'Favorites'),
      2 => labelFor('发现', 'Discover'),
      _ => '',
    };

Widget hostEmptyPeers(BuildContext context, int index, String fallback) {
  final (icon, title, tip) = switch (index) {
    0 => (
        Icons.history_rounded,
        labelFor('还没有最近连接', 'No recent connections'),
        labelFor('在上方输入设备 ID，连接过的电脑会显示在这里。',
            'Enter a device ID above. Connected devices will appear here.')
      ),
    1 => (
        Icons.star_border_rounded,
        labelFor('还没有收藏设备', 'No favorites yet'),
        labelFor(
            '从最近连接中收藏常用设备，方便下次访问。', 'Add devices from Recent for quick access.')
      ),
    2 => (
        Icons.radar_rounded,
        labelFor('暂未发现设备', 'No devices found'),
        labelFor('确认两台设备在同一局域网，或使用设备 ID 连接。',
            'Check that both devices share a network, or connect by ID.')
      ),
    _ => (Icons.devices_rounded, fallback, ''),
  };
  return Center(
      child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                    color: _blue(context).withOpacity(.08),
                    shape: BoxShape.circle),
                child: Icon(icon, size: 27, color: _blue(context))),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _ink(context))),
            if (tip.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(tip,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13, height: 1.5, color: _sub(context)))
            ],
          ])));
}
