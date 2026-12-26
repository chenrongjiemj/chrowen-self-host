; SPDX-License-Identifier: AGPL-3.0-only
Unicode True
RequestExecutionLevel user
ManifestDPIAware True
!include "MUI2.nsh"
!include "x64.nsh"
!include "${FILES}"

Name "辰远自托管"
OutFile "${OUTPUT}"
InstallDir "$LOCALAPPDATA\Programs\ChrowenSelfHost"
BrandingText "Chrowen Self-Host · 2.0.0"
VIProductVersion "2.0.0.1"
VIAddVersionKey "ProductName" "辰远自托管"
VIAddVersionKey "ProductVersion" "2.0.0"
VIAddVersionKey "CompanyName" "Chrowen"
VIAddVersionKey "FileDescription" "辰远自托管 2.0.0 安装程序"
VIAddVersionKey "FileVersion" "2.0.0.1"
VIAddVersionKey "LegalCopyright" "Chrowen contributors · RustDesk contributors · AGPL-3.0"
SetCompressor /SOLID lzma
!define MUI_ICON "chrowen.ico"
!define MUI_UNICON "chrowen.ico"
!define MUI_WELCOMEPAGE_TITLE "安装辰远自托管版 2.0.0"
!define MUI_WELCOMEPAGE_TEXT "适用于已部署自有服务器的用户。安装后，请在两台设备导入服务器输出的 CHROWEN2 配置行。$\r$\n$\r$\n安装范围为当前用户。此版本独立保存设置，不会替换辰远账号版。$\r$\n$\r$\n如已运行自托管版，请先从系统托盘退出。"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "SimpChinese"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ChrowenSelfHost"

Function .onInit
    ${IfNot} ${RunningX64}
        MessageBox MB_ICONSTOP "请在 64 位 Windows 上安装。"
        Abort
    ${EndIf}
    StrCpy $INSTDIR "$LOCALAPPDATA\Programs\ChrowenSelfHost"
FunctionEnd

Section
    SetShellVarContext current
    SetOverwrite on
    !insertmacro InstallChrowen
    SetOutPath "$INSTDIR"
    WriteUninstaller "$INSTDIR\Uninstall.exe"
    CreateShortcut "$SMPROGRAMS\辰远自托管.lnk" "$INSTDIR\ChrowenSelfHost.exe"
    CreateShortcut "$DESKTOP\辰远自托管.lnk" "$INSTDIR\ChrowenSelfHost.exe"
    WriteRegStr HKCU "${UNKEY}" "DisplayName" "辰远自托管"
    WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "2.0.0"
    WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\ChrowenSelfHost.exe"
    WriteRegStr HKCU "${UNKEY}" "Publisher" "Chrowen"
    WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
    WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
    WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
    SetShellVarContext current
    StrCmp $INSTDIR "$LOCALAPPDATA\Programs\ChrowenSelfHost" +2
    Abort
    !insertmacro RemoveChrowen
    Delete "$SMPROGRAMS\辰远自托管.lnk"
    Delete "$DESKTOP\辰远自托管.lnk"
    DeleteRegKey HKCU "${UNKEY}"
    Delete "$INSTDIR\Uninstall.exe"
    RMDir "$INSTDIR"
SectionEnd
