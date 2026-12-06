#ifndef AppVersion
  #define AppVersion "2.4.0"
#endif

#define AppName "Farzin Call Popup"

[Setup]
AppId={{39BD630D-84AB-4F4B-91D1-395B4D411B24}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Farzin
AppComments=Issabel call notifications and Windows service monitoring
DefaultDirName={autopf}\Farzin\CallPopup
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\..\release
OutputBaseFilename=CallPopup-Setup-v{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x86 x64
ArchitecturesInstallIn64BitMode=x64
MinVersion=10.0
UninstallDisplayIcon={app}\CallPopup.exe
SetupLogging=yes
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts:"; Flags: unchecked

[Files]
Source: "..\..\client\CallPopup\dist\CallPopup.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\client\CallPopup\dist\CallPopup.exe.config"; DestDir: "{app}"; Flags: ignoreversion
Source: "Install-CallPopup-Service.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion
Source: "Remove-CallPopup-Service.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion
Source: "Prepare-CallPopupUpgrade.ps1"; Flags: dontcopy
Source: "Validate-CallPopupSetup.ps1"; Flags: dontcopy

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\CallPopup.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\CallPopup.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\CallPopup.exe"; Description: "Launch {#AppName}"; Flags: postinstall nowait skipifsilent runasoriginaluser

[UninstallRun]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer\Remove-CallPopup-Service.ps1"""; Flags: runhidden waituntilterminated

[UninstallDelete]
Type: filesandordirs; Name: "{autopf}\Farzin\CallPopup\2.3.0"

[Code]
var
  SetupPage: TInputQueryWizardPage;

function IsDotNet481Installed: Boolean;
var
  ReleaseValue: Cardinal;
begin
  if IsWin64 then
    Result := RegQueryDWordValue(HKLM64, 'SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full', 'Release', ReleaseValue) and (ReleaseValue >= 533320)
  else
    Result := RegQueryDWordValue(HKLM32, 'SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full', 'Release', ReleaseValue) and (ReleaseValue >= 533320);
end;

function InitializeSetup: Boolean;
begin
  Result := IsDotNet481Installed;
  if not Result then
    MsgBox('.NET Framework 4.8.1 is required. Install it, then run this installer again.' + #13#10 + 'https://dotnet.microsoft.com/download/dotnet-framework/net481', mbError, MB_OK);
end;

procedure InitializeWizard;
begin
  SetupPage := CreateInputQueryPage(wpSelectDir,
    'Issabel connection',
    'Enter this computer''s Issabel settings',
    'For a new computer, enter the device key shown once in Issabel. For an existing managed installation, leave the device key empty to keep its current settings.');
  SetupPage.Add('HTTPS API base URL:', False);
  SetupPage.Values[0] := 'https://pbx.example.com/modules/call_popup/api/';
  SetupPage.Add('Assigned extension:', False);
  SetupPage.Add('Device key (64 hexadecimal characters):', True);
end;

function IsHexToken(const Value: String): Boolean;
var
  Index: Integer;
  Character: Char;
begin
  Result := Length(Value) = 64;
  if not Result then Exit;
  for Index := 1 to Length(Value) do
  begin
    Character := Value[Index];
    if not (((Character >= '0') and (Character <= '9')) or
            ((Character >= 'a') and (Character <= 'f')) or
            ((Character >= 'A') and (Character <= 'F'))) then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  TokenValue: String;
  ApiValue: String;
  ExtensionValue: String;
  ExistingConfig: String;
begin
  Result := True;
  if CurPageID <> SetupPage.ID then Exit;

  ApiValue := Trim(SetupPage.Values[0]);
  ExtensionValue := Trim(SetupPage.Values[1]);
  TokenValue := Trim(SetupPage.Values[2]);
  ExistingConfig := ExpandConstant('{commonappdata}\Farzin\CallPopup\config.json');

  if TokenValue = '' then
  begin
    if not FileExists(ExistingConfig) then
    begin
      MsgBox('Enter the API URL, assigned extension, and device key for a new installation.', mbError, MB_OK);
      Result := False;
    end;
    Exit;
  end;

  if (Length(ApiValue) < 9) or (CompareText(Copy(ApiValue, 1, 8), 'https://') <> 0) then
  begin
    MsgBox('The API URL must begin with https://', mbError, MB_OK);
    Result := False;
    Exit;
  end;
  if ExtensionValue = '' then
  begin
    MsgBox('Enter the extension assigned to this computer in Issabel.', mbError, MB_OK);
    Result := False;
    Exit;
  end;
  if not IsHexToken(TokenValue) then
  begin
    MsgBox('The device key must contain exactly 64 hexadecimal characters.', mbError, MB_OK);
    Result := False;
    Exit;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
  PowerShellPath: String;
  ScriptPath: String;
  SettingsPath: String;
  SettingsText: String;
  ValidationScript: String;
begin
  Result := '';
  SettingsPath := ExpandConstant('{tmp}\CallPopup-Setup.ini');
  SettingsText := 'ApiBaseUrl=' + Trim(SetupPage.Values[0]) + #13#10 +
    'Extension=' + Trim(SetupPage.Values[1]) + #13#10 +
    'DeviceToken=' + Trim(SetupPage.Values[2]) + #13#10;
  if not SaveStringToFile(SettingsPath, SettingsText, False) then
  begin
    Result := 'Could not write temporary setup settings.';
    Exit;
  end;

  ExtractTemporaryFile('Validate-CallPopupSetup.ps1');
  ValidationScript := ExpandConstant('{tmp}\Validate-CallPopupSetup.ps1');
  PowerShellPath := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(PowerShellPath,
    '-NoProfile -ExecutionPolicy Bypass -File "' + ValidationScript + '" -SettingsFile "' + SettingsPath + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
  begin
    DeleteFile(SettingsPath);
    Result := 'Could not start PowerShell to validate the Issabel connection.';
    Exit;
  end;
  if ResultCode <> 0 then
  begin
    DeleteFile(SettingsPath);
    Result := 'Issabel could not validate the device key and IP. Check the API URL, assigned extension, device key, and PBX version.';
    Exit;
  end;

  ExtractTemporaryFile('Prepare-CallPopupUpgrade.ps1');
  ScriptPath := ExpandConstant('{tmp}\Prepare-CallPopupUpgrade.ps1');
  if not Exec(PowerShellPath,
    '-NoProfile -ExecutionPolicy Bypass -File "' + ScriptPath + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
  begin
    DeleteFile(SettingsPath);
    Result := 'Could not start PowerShell to stop the existing Call Popup process.';
    Exit;
  end;
  if ResultCode <> 0 then
  begin
    DeleteFile(SettingsPath);
    Result := 'Call Popup could not be stopped. Close it and run the installer again.';
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  SettingsPath: String;
  PowerShellPath: String;
  HelperPath: String;
  ResultCode: Integer;
begin
  if CurStep <> ssPostInstall then Exit;

  SettingsPath := ExpandConstant('{tmp}\CallPopup-Setup.ini');

  PowerShellPath := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  HelperPath := ExpandConstant('{app}\installer\Install-CallPopup-Service.ps1');
  if not Exec(PowerShellPath,
    '-NoProfile -ExecutionPolicy Bypass -File "' + HelperPath + '" -SettingsFile "' + SettingsPath + '"',
    ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated, ResultCode) then
  begin
    DeleteFile(SettingsPath);
    RaiseException('Could not start the Call Popup service installer.');
  end;
  DeleteFile(SettingsPath);
  if ResultCode <> 0 then
    RaiseException('Call Popup service installation failed. See %ProgramData%\Farzin\CallPopup\installer.log and run setup again.');
end;
