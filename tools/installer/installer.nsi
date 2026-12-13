; Toshkent Simulator: Windows o'rnatish dasturi (NSIS 3, MUI2)
; Qurish: makensis -DVERSION=0.7.1 -DEXE=../../build/ToshkentSimulator.exe tools/installer/installer.nsi
; Foydalanuvchi papkasiga o'rnatadi (%LOCALAPPDATA%), admin kerak emas, avto-yangilanish exe ni almashtira oladi.
Unicode true
!include "MUI2.nsh"
!include "FileFunc.nsh"

!ifndef VERSION
  !define VERSION "0.0.0"
!endif
!ifndef EXE
  !define EXE "..\..\build\ToshkentSimulator.exe"
!endif
!ifndef OUT
  !define OUT "..\..\build\ToshkentSimulator_Setup_v${VERSION}.exe"
!endif

!define NAME "Toshkent Simulator"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ToshkentSimulator"

Name "${NAME}"
Caption "${NAME} ${VERSION} — o'rnatish"
BrandingText "${NAME} ${VERSION}"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\Toshkent Simulator"
InstallDirRegKey HKCU "Software\ToshkentSimulator" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 64
ShowInstDetails nevershow
ShowUninstDetails nevershow
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${NAME}"
VIAddVersionKey "FileDescription" "${NAME} o'rnatish dasturi"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "(c) 2026 ${NAME}"

!define MUI_ICON "..\..\assets\app_icon.ico"
!define MUI_UNICON "..\..\assets\app_icon.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "side.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "side.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "header.bmp"
!define MUI_ABORTWARNING
!define MUI_ABORTWARNING_TEXT "O'rnatishni to'xtatmoqchimisiz?"
!define MUI_BGCOLOR "FFFFFF"

!define MUI_WELCOMEPAGE_TITLE "Toshkent Simulator'ga xush kelibsiz!"
!define MUI_WELCOMEPAGE_TEXT "Bu dastur Toshkent Simulator ${VERSION} o'yinini kompyuteringizga o'rnatadi.$\r$\n$\r$\nO'yin ish stolida va Pusk menyusida o'z yorlig'i bilan paydo bo'ladi. Yangi versiyalar o'yinning o'zidan avtomatik yuklanadi.$\r$\n$\r$\nDavom etish uchun «Oldinga» tugmasini bosing."
!insertmacro MUI_PAGE_WELCOME

!define MUI_DIRECTORYPAGE_TEXT_TOP "O'yin quyidagi papkaga o'rnatiladi. Boshqa joy tanlash uchun «Ko'rish...» tugmasini bosing. (Hujjatlar va Ish stoli papkalarini tanlamang: Windows ularni himoya qiladi.)"
!insertmacro MUI_PAGE_DIRECTORY

!define MUI_COMPONENTSPAGE_NODESC
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES

!define MUI_FINISHPAGE_TITLE "Tayyor!"
!define MUI_FINISHPAGE_TEXT "Toshkent Simulator o'rnatildi. Ish stolidagi yorliq orqali istalgan payt ochishingiz mumkin.$\r$\n$\r$\nYaxshi o'yin!"
!define MUI_FINISHPAGE_RUN "$INSTDIR\ToshkentSimulator.exe"
!define MUI_FINISHPAGE_RUN_TEXT "O'yinni hozir ochish"
!define MUI_FINISHPAGE_BUTTON "Tayyor"
!insertmacro MUI_PAGE_FINISH

!define MUI_WELCOMEPAGE_TITLE "Toshkent Simulator'ni o'chirish"
!define MUI_WELCOMEPAGE_TEXT "Bu dastur o'yinni kompyuteringizdan o'chiradi.$\r$\n$\r$\nSaqlangan o'yinlaringiz (progress) tegilmaydi, keyin qayta o'rnatsangiz davom ettirasiz."
!insertmacro MUI_UNPAGE_WELCOME
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "O'chirildi"
!define MUI_FINISHPAGE_BUTTON "Tayyor"
!define MUI_FINISHPAGE_TEXT "Toshkent Simulator kompyuteringizdan o'chirildi."
!insertmacro MUI_UNPAGE_FINISH

!insertmacro MUI_LANGUAGE "Uzbek"

Section "O'yin (majburiy)" SecGame
  SectionIn RO
  SetOutPath "$INSTDIR"
  ; O'yin ochiq bo'lsa yopilishini so'raymiz
  retry:
  ClearErrors
  FileOpen $0 "$INSTDIR\ToshkentSimulator.exe" a
  IfErrors 0 +3
    IfFileExists "$INSTDIR\ToshkentSimulator.exe" 0 +2
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "O'yin hozir ochiq. Uni yoping va «Qayta urinish»ni bosing." IDRETRY retry IDCANCEL abort_inst
  FileClose $0
  File "/oname=ToshkentSimulator.exe" "${EXE}"
  File "..\..\assets\app_icon.ico"
  File "..\..\CREDITS.txt"
  WriteUninstaller "$INSTDIR\Uninstall.exe"

  CreateDirectory "$SMPROGRAMS\Toshkent Simulator"
  CreateShortcut "$SMPROGRAMS\Toshkent Simulator\Toshkent Simulator.lnk" "$INSTDIR\ToshkentSimulator.exe" "" "$INSTDIR\app_icon.ico" 0
  CreateShortcut "$SMPROGRAMS\Toshkent Simulator\O'yinni o'chirish.lnk" "$INSTDIR\Uninstall.exe" "" "$INSTDIR\app_icon.ico" 0

  WriteRegStr HKCU "Software\ToshkentSimulator" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${NAME}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "${NAME}"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\ToshkentSimulator.exe,0"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${UNKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKCU "${UNKEY}" "EstimatedSize" "$0"
  Return
  abort_inst:
  Abort
SectionEnd

Section "Ish stolida yorliq" SecDesk
  CreateShortcut "$DESKTOP\Toshkent Simulator.lnk" "$INSTDIR\ToshkentSimulator.exe" "" "$INSTDIR\app_icon.ico" 0
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\Toshkent Simulator.lnk"
  RMDir /r "$SMPROGRAMS\Toshkent Simulator"
  Delete "$INSTDIR\ToshkentSimulator.exe"
  Delete "$INSTDIR\app_icon.ico"
  Delete "$INSTDIR\CREDITS.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${UNKEY}"
  DeleteRegKey HKCU "Software\ToshkentSimulator"
SectionEnd
