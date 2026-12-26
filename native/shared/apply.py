# SPDX-License-Identifier: AGPL-3.0-only
"""Install the Chrowen Self-Host Flutter overlay into a disposable 1.5.3 source copy."""
import argparse
from pathlib import Path
from shutil import copyfile

SOURCE = Path(__file__).resolve().parent
IMPORT = "import 'package:flutter_hbb/chrowen_oss/integration.dart';\n"


def install(core: Path) -> None:
    lib = core.resolve() / "flutter/lib"
    if not (lib / "main.dart").is_file():
        raise SystemExit("Pass a RustDesk 1.5.3 source COPY containing flutter/lib/main.dart")
    destination = lib / "chrowen_oss"
    changes: dict[Path, str] = {}

    def read(path: str, extra: str = "") -> str:
        return extra + (lib / path).read_text(encoding="utf-8")

    def edit(path: str, result: str) -> None:
        changes[lib / path] = result

    def sub(text: str, old: str, new: str, count: int = 1) -> str:
        if text.count(old) != count:
            raise ValueError(f"Expected {count} exact matches in 1.5.3 for {old!r}, found {text.count(old)}")
        return text.replace(old, new)

    def cut(text: str, first: str, after: str, replace: str = "") -> str:
        start = text.index(first)
        return text[:start] + replace + text[text.index(after, start + len(first)):]

    if "SelfHostGate(child: HomePage())" not in read("main.dart"):
        # Set the mobile app directory before Config2 is read. Initialization
        # failures must not silently fall through to a public server.
        path = "models/native_model.dart"
        text = read(path, "import '../chrowen_oss/bootstrap.dart';\n")
        text = sub(text, "      await _ffiBind.mainInit(",
                   "      if (isAndroid) await prepareAndroid(_ffiBind, _dir);\n      await _ffiBind.mainInit(")
        text = sub(text, "      debugPrintStack(label: 'initialize failed: $e');\n    }\n    version",
                   "      if (isAndroid) rethrow;\n      debugPrintStack(label: 'initialize failed: $e');\n    }\n    version")
        edit(path, text)

        path = "main.dart"
        text = read(path, IMPORT)
        text = sub(text, "  checkUpdate();\n", "", 2)
        text = sub(text, "  gFFI.userModel.refreshCurrentUser();\n", "", 2)
        text = sub(text, "  await initUniLinks();\n", "")
        text = sub(text, "void runMobileApp() async {\n  await initEnv(kAppTypeMain);", """void runMobileApp() async {
  try {
    await initEnv(kAppTypeMain);
  } catch (_) {
    runApp(MaterialApp(home: Scaffold(body: SafeArea(child: Center(child:
      Column(mainAxisSize:MainAxisSize.min,children:[
        const SelfHostWordmark(large:true),
        const SizedBox(height:20),
        Text(labelFor('无法读取本地配置，请重启应用。','Could not read local settings. Restart the app.'))
      ]))))));
    return;
  }""")
        text = sub(text, ": HomePage(),", ": SelfHostGate(child: HomePage()),")
        text = sub(text, "              : bind.mainGetAppNameSync(),", "              : selfHostName,")
        text = cut(text, "              ? (context, child) => AccessibilityListener(",
                   "              : (context, child) {", "              ? (context, child) => child ?? const SizedBox.shrink()\n")
        edit(path, text)

        path = "common.dart"
        text = read(path, "import 'chrowen_oss/setup.dart';\n")
        for old in ("FF0071FF", "770071FF", "AA0071FF", "FF00B6F0"):
            text = sub(text, f"0x{old}", f"0x{old[:2]}4361EE")
        text = sub(text, "final name = bind.mainGetAppNameSync();", "final name = selfHostName;")
        text = cut(text, "class _Logo extends StatefulWidget", "Widget loadIcon(double size)",
                   "Widget loadLogo() => const SelfHostWordmark();\n\n")
        edit(path, text)

        path = "desktop/pages/desktop_tab_page.dart"
        text = sub(read(path, IMPORT), "page: DesktopHomePage(\n          key: const ValueKey(kTabLabelHomePage),\n        )));",
                   "page: SelfHostGate(child: DesktopHomePage(\n          key: const ValueKey(kTabLabelHomePage),\n        ))));")
        edit(path, text)

        path = "desktop/pages/desktop_home_page.dart"
        text = sub(read(path, IMPORT), "        child: loadLogo(),", """        child: const Padding(
          padding: EdgeInsets.fromLTRB(12, 16, 12, 0),
          child: Column(children:[SelfHostWordmark(), SelfHostServerButton()]),
        ),""")
        text = sub(text, "                SingleChildScrollView(\n                  controller: _leftPaneScrollController,",
                   "                Expanded(child: SingleChildScrollView(\n                  controller: _leftPaneScrollController,")
        text = sub(text, "                ),\n                Expanded(child: Container())", "                )),")
        text = sub(text, " : 200.0,", " : 230.0,")
        edit(path, text)

        path = "desktop/pages/desktop_setting_page.dart"
        text = sub(read(path, IMPORT), "onTap: () => showServerSettings(gFFI.dialogManager, setState),",
                   "onTap: () => openServerEditor(context),")
        text = sub(text, "    if (!bind.isDisableAccount()) SettingsTabKey.account,\n", "")
        text = cut(text, "    final showAutoUpdate =", "    final children = <Widget>[")
        text = cut(text, "      if (!isWeb && !bind.isCustomClient())\n        _OptionCheckBox(\n          context,\n          'Check for software update",
                   "      if (isWindows && !outgoingOnly)")
        text = cut(text, "    if (!bind.isDisableAccount()) {", "    children.add(_OptionCheckBox(\n      context,\n      'Show monitor")
        text = sub(text, "title: translate('About RustDesk')", "title: selfHostName")
        text = sub(text, "Text('${translate('Version')}: $version')", "Text('2.0.0  ·  RustDesk OSS $version  ·  AGPL-3.0')")
        edit(path, text)

        path = "mobile/pages/home_page.dart"
        text = cut(read(path, IMPORT), "    if (isAndroid && !bind.isOutgoingOnly()) {", "    _pages.add(SettingsPage());")
        text = sub(text, "actions: _pages.elementAt(_selectedIndex).appBarActions,",
                   "actions: _selectedIndex == 0 ? const [SelfHostServerButton(compact:true)] : _pages.elementAt(_selectedIndex).appBarActions,")
        text = sub(text, "return Text(bind.mainGetAppNameSync());", "return const SelfHostWordmark();")
        for unused in ("package:flutter_hbb/mobile/pages/server_page.dart", "../../common/widgets/chat_page.dart"):
            text = sub(text, f"import '{unused}';\n", "")
        edit(path, text)

        path = "mobile/pages/settings_page.dart"
        text = sub(read(path, IMPORT), "final outgoingOnly = bind.isOutgoingOnly();", "final outgoingOnly = isAndroid || bind.isOutgoingOnly();")
        text = sub(text, "[ScanButton()]", "[const SelfHostServerButton(compact:true)]")
        text = cut(text, "class ScanButton extends StatelessWidget", "class _DisplayPage")
        text = cut(text, "        if (!bind.isDisableAccount())\n", '        SettingsSection(title: Text(translate("Settings"))')
        text = cut(text, "                  showServerSettings(gFFI.dialogManager,", "                }),",
                   "                  openServerEditor(context);\n")
        text = cut(text, "          if (isAndroid && !bind.isOutgoingOnly())", "          if (!disabledSettings && !_hideNetwork && !_hideWebSocket)")
        text = cut(text, "          if (!bind.isDisableAccount())", "          if (!incomingOnly)")
        text = cut(text, "    if (!bind.isCustomClient()) {\n      enhancementsTiles.add(", "    enhancementsTiles.add(\n      SettingsTile.switchTile(\n        initialValue: _showTerminalExtraKeys,")
        text = cut(text, "      var checkUpdateOnStartup =", "      var floatingWindowDisabled =")
        text = cut(text, "    _allowAskForNoteAtEndOfConnection =", "    _preventSleepWhileConnected =")
        text = sub(text, "  var _checkUpdateOnStartup = false;\n", "")
        text = sub(text, "  var _allowAskForNoteAtEndOfConnection = false;\n", "")
        text = sub(text, "Text(translate(\"Version: \") + version)", "Text('$selfHostName 2.0.0')")
        text = sub(text, "                  child: Text('rustdesk.com',", "                  child: Text('RustDesk OSS $version',")
        for unused in ("scan_page.dart", "../../common/widgets/login.dart", "../widgets/deploy_dialog.dart"):
            text = sub(text, f"import '{unused}';\n", "")
        edit(path, text)

        path = "mobile/pages/scan_page.dart"
        text = read(path, "import '../../chrowen_oss/setup.dart';\n")
        text = sub(text, "import '../../models/platform_model.dart';\n", "")
        text = sub(text, "import '../widgets/dialog.dart';\n", "")
        text = sub(text, "const Text('Scan QR')", "Text(labelFor('扫码导入服务器','Scan server profile'))")
        text = sub(text, "borderColor: Colors.red,", "borderColor: selfHostBlue,")
        text = cut(text, "        if (result.text.startsWith(", "      } catch (e)", "        showServerSettingFromQr(result.text);\n")
        text = text[:text.index("  void showServerSettingFromQr(")] + """  bool _returned = false;
  void showServerSettingFromQr(String data) {
    if (!mounted || _returned) return;
    _returned = true;
    Navigator.pop(context, data);
  }
}
"""
        edit(path, text)

        path = "models/peer_tab_model.dart"
        text = sub(read(path), "    !(bind.isDisableAb() || bind.isDisableAccount()),\n    !(bind.isDisableGroupPanel() || bind.isDisableAccount()),",
                   "    false, // No Pro address book\n    false, // No Pro device groups")
        edit(path, text)
        path = "common/widgets/toolbar.dart"
        edit(path, cut(read(path), "  // note\n  if (isDefaultConn && !bind.isDisableAccount())", "  // divider"))

    source = "https://github.com/chenrongjiemj/chrowen-self-host/tree/clients-2.0.0/native"
    for path in ("mobile/pages/settings_page.dart", "desktop/pages/desktop_setting_page.dart"):
        text = changes.get(lib / path) or read(path)
        text = text.replace("https://rustdesk.com/privacy.html", source)
        text = text.replace("https://rustdesk.com/", source)
        text = text.replace("https://rustdesk.com'", source + "'")
        text = text.replace("translate('Privacy Statement')", "labelFor('开源与许可', 'Source and license')")
        text = text.replace('translate("Privacy Statement")', "labelFor('开源与许可', 'Source and license')")
        text = text.replace("translate('Website')", "labelFor('项目主页', 'Project home')")
        text = text.replace("Text('rustdesk.com',", "Text('Chrowen Self-Host',")
        text = text.replace("translate('About RustDesk')", "selfHostName")
        text = text.replace("translate('Slogan_tip')", "'Chrowen Self-Host 2.0.0  ·  RustDesk OSS'")
        text = text.replace("Color(0xFF2c8cff)", "Color(0xFF4361EE)")
        edit(path, text)
    for path, imports in {
        "common.dart": ["dart:math"],
        "common/widgets/toolbar.dart": [
            "package:flutter_hbb/common/widgets/login.dart",
            "package:flutter_hbb/utils/multi_window_manager.dart",
        ],
        "desktop/pages/desktop_setting_page.dart": ["package:flutter_hbb/mobile/widgets/dialog.dart"],
        "mobile/pages/settings_page.dart": ["../widgets/dialog.dart"],
    }.items():
        text = changes.get(lib / path) or read(path)
        for unused in imports:
            text = text.replace(f"import '{unused}';\n", "")
        if path == "mobile/pages/settings_page.dart":
            text = text.replace("final outgoingOnly = true;", "final outgoingOnly = isAndroid || bind.isOutgoingOnly();")
        edit(path, text)
    # Cover both normal UI entry points and sessions created by a secondary
    # window. Never rewrite a peer ID to silently strip a server suffix.
    for path, anchor in {
        "common.dart": "  if (id == '') return;\n",
        "models/model.dart": "    closed = false;\n    if (isMobile) mobileReset();",
    }.items():
        text = changes.get(lib / path) or read(path)
        if "isSelfHostedPeer(id)" not in text:
            text = "import 'package:flutter_hbb/chrowen_oss/profile.dart' show isSelfHostedPeer;\n" + text
            if path == "common.dart":
                text = sub(text, anchor, anchor + """  if (!isSelfHostedPeer(id)) {
    showToast(labelFor('请输入当前服务器的设备 ID 或本地地址', 'Enter an ID on this server or a local address'));
    return;
  }
""")
            else:
                text = sub(text, anchor, "    if (!isSelfHostedPeer(id)) return;\n" + anchor)
        edit(path, text)
    destination.mkdir(exist_ok=True)
    for name in ("profile", "bootstrap", "setup", "integration"):
        copyfile(SOURCE / f"{name}.dart", destination / f"{name}.dart")
    for path, content in changes.items():
        path.write_text(content, encoding="utf-8")
    print(f"Chrowen Self-Host 2.0.0 - {len(changes)} upstream sources patched, 4 Flutter files installed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("core", type=Path)
    install(parser.parse_args().core)
