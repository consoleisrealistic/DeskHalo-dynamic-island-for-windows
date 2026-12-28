; DeskHalo installer. Build with release.ps1, or:  ISCC.exe /DAppVer=1.0.0 pack\installer.iss
#ifndef AppVer
  #error Pass the version: ISCC /DAppVer=1.2.3 installer.iss
#endif
#define AppName "DeskHalo"
#define AppExe "Island.exe"
#define AppPub "consoleisrealistic"
#define AppUrl "https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows"
#define RunName "DynamicIsland"
#define Root ".."
#ifndef AppSize
  #define AppSize "190 MB"
#endif
#ifndef Dist
  #define Dist Root + "\dist\Island"
#endif

[Setup]
AppId={{6F2B9C1E-4D7A-4E58-9B2F-3A1C7E5D8F40}
AppName={#AppName}
AppVersion={#AppVer}
AppVerName={#AppName} {#AppVer}
AppPublisher={#AppPub}
AppPublisherURL={#AppUrl}
AppSupportURL={#AppUrl}/issues
AppUpdatesURL={#AppUrl}/releases
AppCopyright=Copyright (c) 2026 {#AppPub}
VersionInfoVersion={#AppVer}.0
VersionInfoCompany={#AppPub}
VersionInfoProductName={#AppName}
VersionInfoDescription={#AppName} Setup
DefaultDirName={autopf}\Island
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
DisableWelcomePage=no
DisableDirPage=yes
DisableReadyPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#Root}\release
OutputBaseFilename=IslandSetup
SetupIconFile={#Root}\brand\out\island.ico
UninstallDisplayIcon={app}\uninstall.ico
UninstallDisplayName={#AppName}
WizardStyle=modern dynamic windows11
WizardImageFile=
WizardSmallImageFile=
ShowLanguageDialog=no
Compression=lzma2/ultra64
SolidCompression=yes
LZMANumBlockThreads=2
LZMAUseSeparateProcess=yes
CloseApplications=yes
CloseApplicationsFilter=*.exe
RestartApplications=no
UsePreviousAppDir=yes
UsePreviousTasks=yes
SetupLogging=yes
#ifdef Sign
SignTool=island $f
SignedUninstaller=yes
#endif

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
; Only for rare system messages (disk full, file errors). The window itself uses pack\setup\lang.txt.
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "bulgarian"; MessagesFile: "compiler:Languages\Bulgarian.isl"
Name: "catalan"; MessagesFile: "compiler:Languages\Catalan.isl"
Name: "czech"; MessagesFile: "compiler:Languages\Czech.isl"
Name: "danish"; MessagesFile: "compiler:Languages\Danish.isl"
Name: "dutch"; MessagesFile: "compiler:Languages\Dutch.isl"
Name: "finnish"; MessagesFile: "compiler:Languages\Finnish.isl"
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "german"; MessagesFile: "compiler:Languages\German.isl"
Name: "hungarian"; MessagesFile: "compiler:Languages\Hungarian.isl"
Name: "italian"; MessagesFile: "compiler:Languages\Italian.isl"
Name: "japanese"; MessagesFile: "compiler:Languages\Japanese.isl"
Name: "korean"; MessagesFile: "compiler:Languages\Korean.isl"
Name: "norwegian"; MessagesFile: "compiler:Languages\Norwegian.isl"
Name: "polish"; MessagesFile: "compiler:Languages\Polish.isl"
Name: "portuguese"; MessagesFile: "compiler:Languages\Portuguese.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "slovak"; MessagesFile: "compiler:Languages\Slovak.isl"
Name: "slovenian"; MessagesFile: "compiler:Languages\Slovenian.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "swedish"; MessagesFile: "compiler:Languages\Swedish.isl"
Name: "tamil"; MessagesFile: "compiler:Languages\Tamil.isl"
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "ukrainian"; MessagesFile: "compiler:Languages\Ukrainian.isl"

[CustomMessages]
StartupTask=Start DeskHalo when I sign in to Windows
RemoveData=Also remove your DeskHalo settings, notes, clipboard history and other data?%n%nChoose No to keep them in case you install DeskHalo again.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "startup"; Description: "{cm:StartupTask}"

[Files]
Source: "{#Root}\pack\setup\icon.png"; Flags: dontcopy
Source: "{#Root}\pack\setup\s*.jpg"; Flags: dontcopy
Source: "{#Root}\pack\setup\lang.txt"; Flags: dontcopy
Source: "{#Root}\pack\EULA.txt"; Flags: dontcopy
Source: "{#Dist}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Root}\brand\out\uninstall.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Root}\pack\EULA.txt"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "{#Root}\pack\THIRD-PARTY-NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Comment: "DeskHalo for Windows"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "{#RunName}"; ValueData: """{app}\{#AppExe}"""; Tasks: startup; Flags: uninsdeletevalue

[InstallDelete]
Type: files; Name: "{autoprograms}\Island.lnk"
Type: files; Name: "{autodesktop}\Island.lnk"

[UninstallDelete]
Type: files; Name: "{app}\lang.txt"
Type: files; Name: "{app}\uninstall.txt"
Type: files; Name: "{app}\channel.txt"
Type: dirifempty; Name: "{app}"

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\{#AppExe}"; Flags: nowait runasoriginaluser; Check: IsUpdate

[Code]
#include "setup\ui.iss"

function IsUpdate: Boolean;
begin
  Result := ExpandConstant('{param:UPDATE|0}') = '1';
end;

function Channel: String;
begin
  Result := Lowercase(ExpandConstant('{param:CHANNEL|exe}'));
  if (Result <> 'exe') and (Result <> 'winget') then
    Result := 'exe';
end;

function WaitForIsland(Patient: Boolean; Msg: String): Boolean;
var
  I, Code: Integer;
begin
  Result := True;
  I := 0;
  while CheckForMutexes('IslandAppMutex') do
  begin
    if Patient then
    begin
      if I = 60 then
      begin
        Log('Island is still running after 15 seconds, closing it');
        Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM {#AppExe}', '', SW_HIDE, ewWaitUntilTerminated, Code);
      end;
      if I >= 160 then
      begin
        Log('Island did not close, giving up');
        Result := False;
        Exit;
      end;
      Sleep(250);
      I := I + 1;
    end
    else if MsgBox(FmtMessage(Msg, ['{#AppName}']), mbError, MB_OKCANCEL) = IDCANCEL then
    begin
      Result := False;
      Exit;
    end;
  end;
  if I > 0 then
    Log(Format('Island closed after %d ms', [I * 250]));
end;

function InitializeSetup: Boolean;
begin
  // With the window open, a running copy is closed after Install is pressed.
  Result := True;
  if IsUpdate or WizardSilent then
    Result := WaitForIsland(True, SetupMessage(msgSetupAppRunningError));
end;

procedure InitializeWizard;
begin
  OpenUi;
end;

procedure DeinitializeSetup;
begin
  CloseUi;
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := Ui and (PageID <> wpWelcome) and (PageID <> wpFinished);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Result := '';
  if not Ui then
    Exit;
  if CheckForMutexes('IslandAppMutex') then
    Exec(ExpandConstant('{sys}\taskkill.exe'), '/IM {#AppExe}', '', SW_HIDE, ewWaitUntilTerminated, Code);
  if not WaitForIsland(True, '') then
    Result := Tr(23);
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if not Ui then
    Exit;
  Strip;
  if CurPageID = wpWelcome then
    Phase := PReady;
  if CurPageID = wpFinished then
  begin
    Target := 1000;
    Phase := PDone;
  end;
  Relabel;
end;

procedure CurInstallProgressChanged(CurProgress, MaxProgress: Integer);
begin
  if Ui and (MaxProgress > 0) then
  begin
    Target := MulDiv(CurProgress, 1000, MaxProgress);
    if Target > 1000 then
      Target := 1000;
  end;
end;

procedure CancelButtonClick(CurPageID: Integer; var Cancel, Confirm: Boolean);
begin
  if not Ui then
    Exit;
  Confirm := False;
  if Phase = PBusy then
    Cancel := MsgBox(Tr(22), mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES;
end;

function InitializeUninstall: Boolean;
begin
  Result := WaitForIsland(UninstallSilent, SetupMessage(msgUninstallAppRunningError));
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Ask: TArrayOfString;
begin
  if CurStep = ssPostInstall then
  begin
    SaveStringToFile(ExpandConstant('{app}\channel.txt'), Channel, False);
    if Ui then
    begin
      SaveStringToFile(ExpandConstant('{app}\lang.txt'), Words[0], False);
      SetArrayLength(Ask, 1);
      Ask[0] := Tr(25);
      SaveStringsToUTF8File(ExpandConstant('{app}\uninstall.txt'), Ask, False);
    end;
  end;
end;

procedure DropRunValue;
var
  Data: String;
begin
  if RegQueryStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#RunName}', Data) then
    if Pos(Lowercase(ExpandConstant('{app}\{#AppExe}')), Lowercase(Data)) > 0 then
      RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#RunName}');
end;

var
  RemoveAsk: String;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Data, Msg: String;
  Ask: TArrayOfString;
  Code: Integer;
begin
  if CurUninstallStep = usUninstall then
  begin
    if LoadStringsFromFile(ExpandConstant('{app}\uninstall.txt'), Ask) then
      if GetArrayLength(Ask) > 0 then
        RemoveAsk := Ask[0];
    DropRunValue;
    Exec(ExpandConstant('{app}\{#AppExe}'), '--helper curs', '', SW_HIDE, ewWaitUntilTerminated, Code);
  end;
  if CurUninstallStep = usPostUninstall then
  begin
    Data := ExpandConstant('{userappdata}\island');
    if (not UninstallSilent) and DirExists(Data) and FileExists(Data + '\cfg.json') then
    begin
      Msg := RemoveAsk;
      if Msg = '' then
        Msg := CustomMessage('RemoveData');
      if MsgBox(Msg, mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
        DelTree(Data, True, True, True);
    end;
  end;
end;
