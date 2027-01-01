; The setup wizard. Build it with build_installer.py, which sets these:
;   Version    the release tag, such as 2026-12-26
;   Source     the extracted MySEQ folder from the zip
;   VCMinor    the oldest Visual C++ 14.x runtime that the server can use
; TestBuild makes a separate app, so a test does not touch a real installation.
#if !defined(Version) || !defined(Source) || !defined(VCMinor)
  #error Use build_installer.py to build the installer
#endif

#ifdef TestBuild
  #define AppName "MySEQ installer test"
#else
  #define AppName "MySEQ"
#endif

; The names up to client 3.0.0 and server 3.1.0
#define OldClient "MySEQ.exe"
#define OldServer "MySEQ.server.exe"
#if FileExists(Source + "\client.exe")
  #define Client "client.exe"
#else
  #define Client OldClient
#endif
#if FileExists(Source + "\server.exe")
  #define Server "server.exe"
#else
  #define Server OldServer
#endif
#if FileExists(Source + "\patterns.ini")
  #define Patterns "patterns.ini"
#else
  #define Patterns "offsets.ini"
#endif

[Setup]
#ifdef TestBuild
AppId=MySEQ-installer-test
#else
AppId={{6F0B6A52-3C1D-4E0B-9C55-7D1E6B0C4A11}
#endif
AppName={#AppName}
AppVersion={#Version}
AppVerName={#AppName} {#Version}
AppPublisher=Bishop Software
AppCopyright=Free software under the GPL 3.0
#ifdef FileVersion
VersionInfoVersion={#FileVersion}
#endif
AppPublisherURL=https://github.com/Bishop-Software/myseq-release
; The server saves myseqserver.ini next to the exe, so the folder has to be
; writable. Not {userappdata}\MySEQ: the client keeps its own config.ini there.
DefaultDirName={localappdata}\Programs\{#AppName}
; Only the prerequisites need administrator rights, and they ask for them
PrivilegesRequired=lowest
DisableDirPage=no
; Installing over a folder from the zip is fine
DirExistsWarning=no
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#Client}
OutputBaseFilename=MySEQ-Setup-{#Version}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
WizardStyle=modern
; This closes the client. See ServerIsClosed for the server.
CloseApplications=force
RestartApplications=no

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "{#Source}\*"; DestDir: "{app}"; Excludes: "\patterns.ini,\offsets.ini,\cfg,\maps"; Flags: ignoreversion recursesubdirs
; New patterns have to reach everyone, but keep a copy of an edited file
Source: "{#Source}\{#Patterns}"; DestDir: "{app}"; Flags: ignoreversion; BeforeInstall: BackUpIfEdited; AfterInstall: RememberFile
; Replaced only if the user has not edited them
Source: "{#Source}\cfg\*"; DestDir: "{app}\cfg"; Flags: ignoreversion recursesubdirs uninsneveruninstall; Check: NotEdited; AfterInstall: RememberFile
Source: "{#Source}\maps\*"; DestDir: "{app}\maps"; Flags: ignoreversion recursesubdirs uninsneveruninstall; Check: NotEdited; AfterInstall: RememberFile

[InstallDelete]
; Old shortcuts would start the old version
#if Client != OldClient
Type: files; Name: "{app}\{#OldClient}"
#endif
#if Server != OldServer
Type: files; Name: "{app}\{#OldServer}"
#endif

[Icons]
Name: "{group}\MySEQ Client"; Filename: "{app}\{#Client}"
Name: "{group}\MySEQ Server"; Filename: "{app}\{#Server}"
; AppData is hidden, and users add maps and edit myseqserver.ini
Name: "{group}\MySEQ folder"; Filename: "{app}"
Name: "{autodesktop}\{#AppName} Client"; Filename: "{app}\{#Client}"; Tasks: desktopicon
Name: "{autodesktop}\{#AppName} Server"; Filename: "{app}\{#Server}"; Tasks: desktopicon

[Run]
; shellexec lets Windows ask for the administrator rights that the server needs
Filename: "{app}\{#Server}"; Description: "Start MySEQ Server"; Flags: postinstall nowait skipifsilent shellexec unchecked
Filename: "{app}\{#Client}"; Description: "Start MySEQ Client"; Flags: postinstall nowait skipifsilent unchecked

[Code]
const
  DotNetUrl = 'https://aka.ms/dotnet/11.0/windowsdesktop-runtime-win-x64.exe';
  VCUrl = 'https://aka.ms/vc14/vc_redist.x64.exe';
  DotNetName = '.NET 11 Desktop Runtime (x64)';
  VCName = 'Visual C++ Redistributable (x64)';

var
  DownloadPage: TDownloadWizardPage;
  ProgressPage: TOutputProgressWizardPage;
  RestartAtEnd: Boolean;

{ --- Files the user may have edited ---
  installed.ini holds the hash of each file as it was installed. A file with
  another hash, or without one, has been edited or came from the zip. }

function RecordFile: String;
begin
  Result := ExpandConstant('{app}\installed.ini');
end;

function CurrentFile: String;
begin
  Result := ExpandConstant(CurrentFileName);
end;

function RecordKey: String;
begin
  Result := Copy(CurrentFile, Length(AddBackslash(ExpandConstant('{app}'))) + 1, MaxInt);
end;

function NotEdited: Boolean;
begin
  Result := not FileExists(CurrentFile) or
    (GetSHA256OfFile(CurrentFile) = GetIniString('SHA256', RecordKey, '', RecordFile));
end;

procedure BackUpIfEdited;
begin
  if not NotEdited then
    if not CopyFile(CurrentFile, CurrentFile + '.bak', False) then
      RaiseException('Could not back up ' + CurrentFile);
end;

procedure RememberFile;
begin
  SetIniString('SHA256', RecordKey, GetSHA256OfFile(CurrentFile), RecordFile);
end;

{ --- Running server ---
  The server runs as administrator, so Setup cannot close it unless it does
  too. Windows does not allow writing to the exe of a running program. }

function IsRunning(FileName: String): Boolean;
var
  Stream: TFileStream;
begin
  Result := False;
  if FileExists(FileName) then
    try
      Stream := TFileStream.Create(FileName, fmOpenReadWrite or fmShareDenyNone);
      Stream.Free;
    except
      Result := True;
    end;
end;

function ServerIsRunning: Boolean;
begin
  Result := IsRunning(ExpandConstant('{app}\{#Server}')) or IsRunning(ExpandConstant('{app}\{#OldServer}'));
end;

function ServerIsClosed: Boolean;
begin
  Result := True;
  while Result and not IsAdmin and ServerIsRunning do
    Result := SuppressibleMsgBox('The MySEQ server is running. Choose Exit in its window or in the menu of its icon in the notification area, then choose Retry.' + #13#10#13#10 +
      'Closing its window only hides it.', mbError, MB_RETRYCANCEL, IDCANCEL) = IDRETRY;
end;

function InitializeUninstall: Boolean;
begin
  Result := ServerIsClosed;
end;

{ --- Prerequisites --- }

function HasDotNet: Boolean;
var
  Versions: TArrayOfString;
  I: Integer;
begin
  Result := False;
  if RegGetValueNames(HKLM32, 'SOFTWARE\dotnet\Setup\InstalledVersions\x64\sharedfx\Microsoft.WindowsDesktop.App', Versions) then
    for I := 0 to GetArrayLength(Versions) - 1 do
      { A preview, such as 11.0.0-preview.1, is older than the release }
      if (Pos('11.', Versions[I]) = 1) and (Pos('-', Versions[I]) = 0) then
        Result := True;
end;

{ Checks the files that the server loads }
function HasVC: Boolean;
var
  Names: TArrayOfString;
  I: Integer;
  Version: Int64;
begin
  Result := True;
  Names := ['msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll'];
  for I := 0 to GetArrayLength(Names) - 1 do
    if not GetPackedVersion(ExpandConstant('{sys}\') + Names[I], Version) or
      (ComparePackedVersion(Version, PackVersionComponents(14, {#VCMinor}, 0, 0)) < 0) then
      Result := False;
end;

function InstallPrerequisite(FileName, Name: String; var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Result := '';
  ProgressPage.SetText('Installing ' + Name + '...', 'This can take a few minutes.');
  { runas makes Windows ask for administrator rights }
  if not ShellExec('runas', ExpandConstant('{tmp}\') + FileName, '/install /quiet /norestart', '', SW_SHOW, ewWaitUntilTerminated, Code) then
    Result := Name + ' could not be started: ' + SysErrorMessage(Code)
  else if (Code = 3010) or (Code = 1641) then
    NeedsRestart := True
  { 1638: another version is already installed. PrepareToInstall checks if it will do. }
  else if (Code <> 0) and (Code <> 1638) then
    Result := Format('%s could not be installed (error %d).', [Name, Code]);
  Log(Format('%s: exit code %d', [Name, Code]));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  NeedDotNet, NeedVC: Boolean;
begin
  Result := '';
  if not ServerIsClosed then begin
    Result := 'The MySEQ server is still running.';
    Exit;
  end;

  NeedDotNet := not HasDotNet;
  NeedVC := not HasVC;
  Log(Format('Prerequisites needed: .NET %d, Visual C++ %d', [Ord(NeedDotNet), Ord(NeedVC)]));
  if not (NeedDotNet or NeedVC) then
    Exit;

  DownloadPage.Clear;
  if NeedDotNet then
    DownloadPage.Add(DotNetUrl, 'dotnet.exe', '');
  if NeedVC then
    DownloadPage.Add(VCUrl, 'vc_redist.exe', '');
  DownloadPage.Show;
  try
    try
      DownloadPage.Download;
    except
      if DownloadPage.AbortedByUser then
        Result := 'The download was stopped.'
      else
        Result := 'The download failed: ' + GetExceptionMessage;
    end;
  finally
    DownloadPage.Hide;
  end;

  if Result = '' then begin
    ProgressPage.Show;
    try
      if NeedDotNet then
        Result := InstallPrerequisite('dotnet.exe', DotNetName, NeedsRestart);
      if (Result = '') and NeedVC then
        Result := InstallPrerequisite('vc_redist.exe', VCName, NeedsRestart);
    finally
      ProgressPage.Hide;
    end;
    if (Result = '') and not NeedsRestart and not (HasDotNet and HasVC) then
      Result := 'Something that MySEQ needs is still missing after installing it.';
    { With an empty result, Setup goes on and offers the restart at the end }
    if (Result = '') and NeedsRestart then begin
      RestartAtEnd := True;
      NeedsRestart := False;
    end;
  end;

  if Result <> '' then begin
    Result := Result + #13#10#13#10 + 'You can also install what is missing yourself and run Setup again:';
    if NeedDotNet then
      Result := Result + #13#10 + DotNetName + ': ' + DotNetUrl;
    if NeedVC then
      Result := Result + #13#10 + VCName + ': ' + VCUrl;
  end;
end;

function NeedRestart: Boolean;
begin
  Result := RestartAtEnd;
end;

{ --- Wizard --- }

procedure InitializeWizard;
begin
  { Inno Setup does not scale this, which cuts off the checkboxes on a scaled display }
  WizardForm.TasksList.Offset := ScaleX(4);
  WizardForm.RunList.Offset := ScaleX(4);
  DownloadPage := CreateDownloadPage(SetupMessage(msgWizardPreparing), 'Downloading what MySEQ needs from Microsoft.', nil);
  ProgressPage := CreateOutputProgressPage(SetupMessage(msgWizardPreparing), 'Installing what MySEQ needs.');
end;

function IsIn(Dir, Parent: String): Boolean;
begin
  Result := Pos(Lowercase(AddBackslash(Parent)), Lowercase(AddBackslash(Dir))) = 1;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = wpSelectDir) and
    (IsIn(WizardDirValue, ExpandConstant('{commonpf32}')) or IsIn(WizardDirValue, ExpandConstant('{commonpf64}'))) then begin
    SuppressibleMsgBox('The MySEQ server saves its offsets in this folder, which does not work in Program Files. Choose another folder, such as ' +
      ExpandConstant('{localappdata}\Programs\MySEQ') + '.', mbError, MB_OK, IDOK);
    Result := False;
  end;
end;

function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo, MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
begin
  Result := MemoDirInfo;
  if MemoTasksInfo <> '' then
    Result := Result + NewLine + NewLine + MemoTasksInfo;
  if not (HasDotNet and HasVC) then begin
    Result := Result + NewLine + NewLine + 'Download from Microsoft and install:';
    if not HasDotNet then
      Result := Result + NewLine + Space + DotNetName;
    if not HasVC then
      Result := Result + NewLine + Space + VCName;
  end;
end;
