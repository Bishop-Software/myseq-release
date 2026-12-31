; The setup wizard. Build it with build_installer.py, which sets these:
;   Version    the release tag, such as 2026-12-26
;   Source     the extracted MySEQ folder from the zip
;   VCMinor    the oldest Visual C++ 14.x runtime that the server can use
; FileVersion is optional: the version as numbers, such as 2026.12.26.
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
Name: "{group}\MySEQ"; Filename: "{app}\{#Client}"
Name: "{group}\MySEQ server"; Filename: "{app}\{#Server}"
; AppData is hidden, and users add maps and edit myseqserver.ini
Name: "{group}\MySEQ folder"; Filename: "{app}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#Client}"; Tasks: desktopicon
Name: "{autodesktop}\{#AppName} server"; Filename: "{app}\{#Server}"; Tasks: desktopicon

[Run]
; shellexec lets Windows ask for the administrator rights that the server needs
Filename: "{app}\{#Server}"; Description: "Start the MySEQ server"; Flags: postinstall nowait skipifsilent shellexec unchecked
Filename: "{app}\{#Client}"; Description: "Start MySEQ"; Flags: postinstall nowait skipifsilent unchecked

[Code]
const
  DotNetUrl = 'https://aka.ms/dotnet/11.0/windowsdesktop-runtime-win-x64.exe';
  VCUrl = 'https://aka.ms/vc14/vc_redist.x64.exe';
  DotNetName = '.NET 11 Desktop Runtime (x64)';
  VCName = 'Visual C++ Redistributable (x64)';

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

{ --- Prerequisites ---
  The user installs these. Virus scanners, Microsoft's included, took Setup for
  malware when it downloaded and installed them itself. }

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

function MissingNames(Prefix: String): String;
begin
  Result := '';
  if not HasDotNet then
    Result := Result + Prefix + DotNetName;
  if not HasVC then
    Result := Result + Prefix + VCName;
end;

procedure OpenDownloads;
var
  Code: Integer;
begin
  if not HasDotNet then
    if not ShellExec('open', DotNetUrl, '', '', SW_SHOWNORMAL, ewNoWait, Code) then
      Log('Could not open ' + DotNetUrl + ': ' + SysErrorMessage(Code));
  if not HasVC then
    if not ShellExec('open', VCUrl, '', '', SW_SHOWNORMAL, ewNoWait, Code) then
      Log('Could not open ' + VCUrl + ': ' + SysErrorMessage(Code));
end;

{ Asks until everything is installed or the user cancels }
function HasPrerequisites: Boolean;
var
  Answer: Integer;
begin
  Answer := IDNO;
  while (Answer <> IDCANCEL) and not (HasDotNet and HasVC) do begin
    Answer := SuppressibleTaskDialogMsgBox('MySEQ needs something that is not installed',
      'Missing or too old:' + MissingNames(#13#10 + '- ') + #13#10#13#10 +
      'Download it from Microsoft, install it, then choose Retry. If this message comes back, restart Windows and run Setup again.',
      mbInformation, MB_YESNOCANCEL, ['&Download from Microsoft', '&Retry'], 0, IDCANCEL);
    if Answer = IDYES then
      OpenDownloads;
  end;
  Result := HasDotNet and HasVC;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  Log(Format('Prerequisites needed: .NET %d, Visual C++ %d', [Ord(not HasDotNet), Ord(not HasVC)]));
  if not ServerIsClosed then
    Result := 'The MySEQ server is still running.'
  else if not HasPrerequisites then begin
    Result := 'Install this first, then run Setup again:';
    if not HasDotNet then
      Result := Result + #13#10 + DotNetName + ': ' + DotNetUrl;
    if not HasVC then
      Result := Result + #13#10 + VCName + ': ' + VCUrl;
  end;
end;

{ --- Wizard --- }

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
  if not (HasDotNet and HasVC) then
    Result := Result + NewLine + NewLine + 'Needed first, from Microsoft:' + MissingNames(NewLine + Space);
end;
