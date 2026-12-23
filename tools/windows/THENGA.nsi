Unicode true
!include "MUI2.nsh"
!include "x64.nsh"
!ifndef VERSION
  !error "Set VERSION using tools/package-windows.ps1"
!endif
!define PRODUCT "THENGA"
!define APPKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\THENGA"
Name "THENGA ${VERSION}"
OutFile "..\..\THENGA-${VERSION}-Setup.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\THENGA"
SetCompressor /SOLID lzma
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "THENGA"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "FileDescription" "THENGA Windows installer"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "THENGA contributors. Third-party notices included."
BrandingText "THENGA   /   Alappuzha"

!define MUI_ICON "THENGA.ico"
!define MUI_UNICON "THENGA.ico"
!define MUI_WELCOMEPAGE_TITLE "Install THENGA ${VERSION}"
!define MUI_WELCOMEPAGE_TEXT "Harvest coconuts in five Kerala courtyards. Play solo or bring up to three friends.$\r$\n$\r$\nSetup installs the Windows x64 game and multiplayer library for your user account and adds a Start menu shortcut.$\r$\n$\r$\nClose any running copy of THENGA before continuing."
!define MUI_FINISHPAGE_RUN "$INSTDIR\THENGA.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Play THENGA"
!define MUI_FINISHPAGE_SHOWREADME "$INSTDIR\How to play.txt"
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Open the controls guide"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "This build needs 64-bit Windows."
    Abort
  ${EndIf}
FunctionEnd

Section "THENGA"
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File "..\..\build\THENGA.exe"
  File "..\..\build\thenga_link.dll"
  File "..\..\build\*.txt"
  File "..\..\build\*.png"
  SetOutPath "$INSTDIR\credits"
  File "..\..\build\credits\*.txt"
  File "..\..\build\credits\ASSETS.md"
  SetOutPath "$INSTDIR"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\THENGA"
  CreateShortCut "$SMPROGRAMS\THENGA\THENGA.lnk" "$INSTDIR\THENGA.exe"
  CreateShortCut "$SMPROGRAMS\THENGA\How to play.lnk" "$INSTDIR\How to play.txt"
  CreateShortCut "$SMPROGRAMS\THENGA\Play with a friend.lnk" "$INSTDIR\Play with a friend.txt"
  WriteRegStr HKCU "${APPKEY}" "DisplayName" "THENGA"
  WriteRegStr HKCU "${APPKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${APPKEY}" "DisplayIcon" "$INSTDIR\THENGA.exe"
  WriteRegStr HKCU "${APPKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${APPKEY}" "URLInfoAbout" "https://github.com/nithinp1/Thenga-game"
  WriteRegStr HKCU "${APPKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${APPKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${APPKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  ${If} $INSTDIR != "$LOCALAPPDATA\Programs\THENGA"
    MessageBox MB_OK "Run Uninstall.exe from the THENGA install folder."
    Abort
  ${EndIf}
  Delete "$SMPROGRAMS\THENGA\THENGA.lnk"
  Delete "$SMPROGRAMS\THENGA\How to play.lnk"
  Delete "$SMPROGRAMS\THENGA\Play with a friend.lnk"
  RMDir "$SMPROGRAMS\THENGA"
  Delete "$INSTDIR\THENGA.exe"
  Delete "$INSTDIR\thenga_link.dll"
  Delete "$INSTDIR\How to play.txt"
  Delete "$INSTDIR\Play with a friend.txt"
  Delete "$INSTDIR\THENGA-Crew.png"
  Delete "$INSTDIR\THENGA-Route.png"
  Delete "$INSTDIR\THENGA-Field-Guide.png"
  Delete "$INSTDIR\credits\ASSETS.md"
  Delete "$INSTDIR\credits\Godot-COPYRIGHT.txt"
  Delete "$INSTDIR\credits\Godot-LICENSE.txt"
  Delete "$INSTDIR\credits\Iroh-Apache-2.0.txt"
  Delete "$INSTDIR\credits\NotoSansMalayalam-OFL.txt"
  Delete "$INSTDIR\credits\Online-notices.txt"
  Delete "$INSTDIR\credits\OpenSLR63-LICENSE.txt"
  Delete "$INSTDIR\credits\barlow-OFL.txt"
  Delete "$INSTDIR\credits\barlowcondensed-OFL.txt"
  Delete "$INSTDIR\credits\gdext-MPL-2.0.txt"
  RMDir "$INSTDIR\credits"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${APPKEY}"
SectionEnd
