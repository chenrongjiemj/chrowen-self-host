// SPDX-License-Identifier: AGPL-3.0-only
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'profile.dart';

const selfHostBlue = Color(0xff4361ee);
String labelFor(String zh, String en) =>
    WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh'
        ? zh
        : en;
String get selfHostName => labelFor('辰远自托管', 'Chrowen Self-Host');

class _Screens extends CustomPainter {
  const _Screens();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64, size.height / 64);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    void draw(Rect bounds, Color color) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(bounds, const Radius.circular(9)),
          line..color = color);
    }

    draw(const Rect.fromLTRB(22, 29, 58, 58), const Color(0xff6652e8));
    draw(const Rect.fromLTRB(6, 8, 43, 40), selfHostBlue);
  }

  @override
  bool shouldRepaint(_Screens oldDelegate) => false;
}

class SelfHostWordmark extends StatelessWidget {
  const SelfHostWordmark({super.key, this.large = false});
  final bool large;
  @override
  Widget build(BuildContext context) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(
            size: Size.square(large ? 38 : 29), painter: const _Screens()),
        const SizedBox(width: 9),
        Text(selfHostName,
            style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : const Color(0xff162342),
                fontSize: large ? 21 : 17,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.none)),
      ]));
}

class SelfHostSetup extends StatefulWidget {
  const SelfHostSetup(
      {super.key, required this.onApply, this.initial, this.scan});
  final Future<void> Function(SelfHostProfile) onApply;
  final SelfHostProfile? initial;
  final Future<String?> Function()? scan;
  @override
  State<SelfHostSetup> createState() => _SelfHostSetupState();
}

class _SelfHostSetupState extends State<SelfHostSetup> {
  final input = TextEditingController();
  SelfHostProfile? profile;
  bool saving = false;
  String? failure;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void validate(String text) {
    setState(() {
      failure = null;
      profile = SelfHostProfile.parse(text);
    });
  }

  Future<void> read({bool camera = false}) async {
    try {
      final text = camera
          ? await widget.scan!()
          : (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (!mounted || saving || (text == null && camera)) return;
      if (text == null || SelfHostProfile.parse(text) == null) {
        input.clear();
        profile = null;
        setState(() => failure = labelFor('未找到服务器配置，请复制完整的 CHROWEN2 行。',
            'No profile found. Copy the complete CHROWEN2 line.'));
        return;
      }
      input.text = text.trim();
      validate(input.text);
    } catch (_) {
      if (mounted)
        setState(() => failure = labelFor('无法读取，请手动粘贴配置。',
            'Unable to read. Paste the configuration manually.'));
    }
  }

  Future<void> save() async {
    final selected = profile;
    if (saving || selected == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      saving = true;
      failure = null;
    });
    try {
      await widget.onApply(selected);
    } catch (_) {
      if (mounted)
        setState(() {
          saving = false;
          failure = labelFor('保存失败。请确认本机服务正在运行，然后重试。',
              'Could not save. Check that the local service is running and try again.');
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canvas = Color(dark ? 0xff0f1420 : 0xfff6f8fc);
    final surface = Color(dark ? 0xff171e2e : 0xffffffff);
    final ink = Color(dark ? 0xfff1f5f9 : 0xff14203a);
    final muted = Color(dark ? 0xffb2c0d6 : 0xff52637e);
    final border = Color(dark ? 0xff32405a : 0xffdfe6f1);
    final blue = Color(dark ? 0xffa6baff : 0xff3451d1);
    final editing = widget.initial != null;
    final valid = profile;
    final warning = failure ??
        (input.text.trim().isNotEmpty && valid == null
            ? labelFor('配置无效，请检查服务器 IP 和公钥是否完整。',
                'Invalid configuration. Check the server IP and public key.')
            : null);
    final pad = MediaQuery.sizeOf(context).width < 460 ? 20.0 : 32.0;
    final helper = TextStyle(fontSize: 14, height: 1.5, color: muted);
    return PopScope(
        canPop: !saving,
        child: Scaffold(
          backgroundColor: canvas,
          body: SafeArea(
              child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                            constraints:
                                BoxConstraints(minHeight: box.maxHeight),
                            child: Center(
                              child: Container(
                                constraints:
                                    const BoxConstraints(maxWidth: 504),
                                decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(color: border),
                                    boxShadow: const [
                                      BoxShadow(
                                          blurRadius: 32,
                                          offset: Offset(0, 12),
                                          color: Color(0x0c163889))
                                    ]),
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 18),
                                padding: EdgeInsets.all(pad),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(children: [
                                        const Flexible(
                                            child:
                                                SelfHostWordmark(large: true)),
                                        const SizedBox(width: 10),
                                        Container(
                                            decoration: BoxDecoration(
                                                color: blue.withOpacity(.09),
                                                borderRadius:
                                                    BorderRadius.circular(6)),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            child: Text('2.0.1',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: blue))),
                                        if (editing)
                                          IconButton(
                                              onPressed: saving
                                                  ? null
                                                  : () =>
                                                      Navigator.pop(context),
                                              tooltip: MaterialLocalizations.of(
                                                      context)
                                                  .closeButtonTooltip,
                                              icon: Icon(Icons.close_rounded,
                                                  color: muted)),
                                      ]),
                                      const SizedBox(height: 24),
                                      Text(
                                          editing
                                              ? labelFor(
                                                  '更换服务器', 'Change server')
                                              : labelFor('连接你的服务器',
                                                  'Connect your server'),
                                          style: TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w700,
                                              color: ink)),
                                      const SizedBox(height: 7),
                                      if (editing)
                                        Text(
                                            labelFor(
                                                '当前服务器  ${widget.initial!.ip}',
                                                'Current server  ${widget.initial!.ip}'),
                                            style:
                                                helper.copyWith(color: blue)),
                                      Text(
                                          widget.scan != null
                                              ? labelFor(
                                                  '扫描部署向导的二维码，或粘贴服务器安装完成后显示的 CHROWEN2 配置行。',
                                                  'Scan the setup QR code or paste the CHROWEN2 line from your server.')
                                              : labelFor(
                                                  '复制服务器安装完成后显示的整行 CHROWEN2 配置，点击下方「粘贴配置」。',
                                                  'Copy the full CHROWEN2 line from your server, then click Paste below.'),
                                          style: helper),
                                      const SizedBox(height: 18),
                                      TextField(
                                          controller: input,
                                          enabled: !saving,
                                          onChanged: validate,
                                          autocorrect: false,
                                          enableSuggestions: false,
                                          maxLines: 3,
                                          minLines: 3,
                                          keyboardType: TextInputType.multiline,
                                          style: TextStyle(
                                              fontFamily: 'monospace',
                                              color: ink,
                                              fontSize: 14,
                                              height: 1.5),
                                          decoration: InputDecoration(
                                              filled: true,
                                              fillColor: canvas,
                                              hintText:
                                                  'CHROWEN2|IP|PUBLIC_KEY',
                                              hintStyle: helper,
                                              contentPadding:
                                                  const EdgeInsets.all(14),
                                              enabledBorder: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: BorderSide(
                                                      color: border)),
                                              focusedBorder: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                      color: selfHostBlue,
                                                      width: 1.5)))),
                                      Wrap(spacing: 8, children: [
                                        TextButton.icon(
                                            style: TextButton.styleFrom(
                                                foregroundColor: blue),
                                            onPressed: saving ? null : read,
                                            icon: const Icon(
                                                Icons.content_paste_rounded,
                                                size: 18),
                                            label: Text(
                                                labelFor('粘贴配置', 'Paste'))),
                                        if (widget.scan != null)
                                          TextButton.icon(
                                              style: TextButton.styleFrom(
                                                  foregroundColor: blue),
                                              onPressed: saving
                                                  ? null
                                                  : () => read(camera: true),
                                              icon: const Icon(
                                                  Icons.qr_code_scanner_rounded,
                                                  size: 18),
                                              label: Text(
                                                  labelFor('扫码导入', 'Scan QR'))),
                                      ]),
                                      if (warning != null)
                                        Semantics(
                                            liveRegion: true,
                                            child: Text(warning,
                                                style: helper.copyWith(
                                                    color: dark
                                                        ? Colors.red.shade200
                                                        : Colors
                                                            .red.shade800))),
                                      if (valid != null)
                                        Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                                color: blue.withOpacity(.08),
                                                borderRadius:
                                                    BorderRadius.circular(12)),
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(valid.ip,
                                                      style: TextStyle(
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: ink)),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                      labelFor(
                                                          '信令 21116   ·   中继 21117',
                                                          'ID 21116   ·   Relay 21117'),
                                                      style: helper),
                                                  Text(
                                                      '${labelFor("公钥", "Key")}  ${valid.key.substring(0, 8)}…${valid.key.substring(36)}',
                                                      style: helper),
                                                ])),
                                      if (editing &&
                                          valid != null &&
                                          (valid.ip != widget.initial!.ip ||
                                              valid.key != widget.initial!.key))
                                        Semantics(
                                          liveRegion: true,
                                          child: Padding(
                                            padding:
                                                const EdgeInsets.only(top: 12),
                                            child: Text(
                                              labelFor(
                                                '旧设备记录按 ID 保存。更换服务器或公钥前，请先移除已保存的访问密码。',
                                                'Device history is saved by ID. Remove saved access passwords before changing servers or public keys.',
                                              ),
                                              style: helper.copyWith(
                                                color: dark
                                                    ? Colors.amber.shade200
                                                    : const Color(0xff92400e),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 14),
                                      FilledButton(
                                          onPressed: valid == null || saving
                                              ? null
                                              : save,
                                          style: FilledButton.styleFrom(
                                              minimumSize: const Size(48, 48),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 14,
                                                      horizontal: 18),
                                              backgroundColor: selfHostBlue,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          12))),
                                          child: saving
                                              ? const SizedBox.square(
                                                  dimension: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Colors.white))
                                              : Text(labelFor('保存并继续', 'Save and continue'),
                                                  style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w600))),
                                      const SizedBox(height: 13),
                                      Text(
                                          labelFor('只使用你信任的服务器。远程访问仍需对方授权。',
                                              'Use a trusted server. Remote access still requires permission.'),
                                          style: helper.copyWith(fontSize: 13),
                                          textAlign: TextAlign.center),
                                    ]),
                              ),
                            )),
                      ))),
        ));
  }
}
