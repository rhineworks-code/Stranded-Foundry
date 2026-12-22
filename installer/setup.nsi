; Stranded Foundry – Windows-Installer (NSIS)
; Bau: makensis -DVERSION="build-…" -DSRC=builds/windows -DOUT=StrandedFoundry-Setup.exe installer/setup.nsi
; Installiert ohne Adminrechte nach %LOCALAPPDATA%\Programs\Stranded Foundry,
; damit sich das Spiel später selbst aktualisieren kann.

Unicode true
!include "MUI2.nsh"

!ifndef VERSION
  !define VERSION "dev"
!endif
!ifndef SRC
  !define SRC "..\builds\windows"
!endif
!ifndef OUT
  !define OUT "StrandedFoundry-Setup.exe"
!endif

!define APP "Stranded Foundry"
!define EXE "StrandedFoundry.exe"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\StrandedFoundry"

Name "${APP}"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\${APP}"
InstallDirRegKey HKCU "Software\StrandedFoundry" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
BrandingText "${APP} ${VERSION}"

!define MUI_ICON "..\assets\branding\icon.ico"
!define MUI_UNICON "..\assets\branding\icon.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Stranded Foundry jetzt starten"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "German"

VIProductVersion "1.0.0.0"
VIAddVersionKey /LANG=${LANG_GERMAN} "ProductName" "${APP}"
VIAddVersionKey /LANG=${LANG_GERMAN} "FileDescription" "${APP} Installer"
VIAddVersionKey /LANG=${LANG_GERMAN} "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=${LANG_GERMAN} "FileVersion" "1.0.0.0"
VIAddVersionKey /LANG=${LANG_GERMAN} "CompanyName" "rhineworks"
VIAddVersionKey /LANG=${LANG_GERMAN} "LegalCopyright" "Alexander Horle"

Section "Spiel" SecGame
  SectionIn RO
  SetOutPath "$INSTDIR"
  Delete "$INSTDIR\StrandedFoundry.new.exe"
  File "${SRC}\${EXE}"
  File "${SRC}\LIESMICH.txt"
  WriteUninstaller "$INSTDIR\Deinstallieren.exe"

  CreateDirectory "$SMPROGRAMS\${APP}"
  CreateShortcut "$SMPROGRAMS\${APP}\${APP}.lnk" "$INSTDIR\${EXE}"
  CreateShortcut "$SMPROGRAMS\${APP}\${APP} deinstallieren.lnk" "$INSTDIR\Deinstallieren.exe"
  CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\${EXE}"

  WriteRegStr HKCU "Software\StrandedFoundry" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "rhineworks"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\${EXE}"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Deinstallieren.exe"'
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\${EXE}"
  Delete "$INSTDIR\StrandedFoundry.new.exe"
  Delete "$INSTDIR\LIESMICH.txt"
  Delete "$INSTDIR\Deinstallieren.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${APP}\${APP}.lnk"
  Delete "$SMPROGRAMS\${APP}\${APP} deinstallieren.lnk"
  RMDir "$SMPROGRAMS\${APP}"
  Delete "$DESKTOP\${APP}.lnk"
  DeleteRegKey HKCU "${UNKEY}"
  DeleteRegKey HKCU "Software\StrandedFoundry"
  MessageBox MB_YESNO|MB_ICONQUESTION|MB_DEFBUTTON2 "Spielstände und Einstellungen ebenfalls löschen?" IDNO keep
    RMDir /r "$APPDATA\Godot\app_userdata\Stranded Foundry"
  keep:
SectionEnd
