; DLSS 5 for SWG Restoration (DX12 client) - Inno Setup 6.7
; Brings the SWG edition of the RenoDX DLSS5 add-on (with its in-game panel), downloads
; ReShade and the matching NVIDIA model from the original sources, verifies SHA256 and
; sets everything up in SWG Restoration\x64\dx12.

#define AppName "DLSS 5 for SWG Restoration"
; The version comes from CHANGELOG-SWG.md: Release-Bauen.ps1 passes /DAppVersion=1.2.3
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define DataDir "{localappdata}\SWG-DLSS5"

[Setup]
AppId={{6F3C2B1E-8D4A-4C7B-9E21-5A0D7C3F9B64}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Prock (SWG Restoration fan)
AppCopyright=Made by Prock, SWG Restoration fan
VersionInfoVersion={#AppVersion}
VersionInfoCompany=Prock
VersionInfoDescription={#AppName} Setup
DefaultDirName={code:GetDefaultDir}
DisableDirPage=no
DirExistsWarning=no
AppendDefaultDirName=no
UsePreviousAppDir=yes
; The reset of the ReShade settings is asked anew each time: remembered, it came back ticked
; and every update replaced the player's settings again (2026-11-07).
UsePreviousTasks=no
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallFilesDir={#DataDir}
UninstallDisplayName={#AppName}
InfoBeforeFile=hinweise.txt
InfoAfterFile=danach.txt
OutputDir=..
OutputBaseFilename=SWG-DLSS5-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern dark includetitlebar hidebevels
DisableWelcomePage=no
WizardImageFile=art\wizard-202.png,art\wizard-336.png,art\wizard-430.png
WizardSmallImageFile=art\small-58.png,art\small-97.png,art\small-159.png
WizardBackImageFile=art\back-596.png,art\back-994.png,art\back-1272.png
SetupIconFile=art\setup.ico
UninstallDisplayIcon={uninstallexe}

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"

[Messages]
en.WelcomeLabel1=DLSS 5 for SWG Restoration {#AppVersion}
en.WelcomeLabel2=This sets up NVIDIA DLSS 5 Neural Rendering for the new DX12 client of SWG Restoration, with its own simple in-game panel: ReShade, the DLSS 5 add-on (SWG edition) and the model for your graphics card.%n%nPowered by ReShade by crosire - thank you!%nMade with love by Prock, a SWG Restoration fan, for the community.%n%nPlease close SWG before you continue.%n%nFan-made and unofficial. Not affiliated with SWG Restoration, Lucasfilm or NVIDIA.
en.FinishedHeadingLabel=May the Force be with you
en.FinishedLabelNoIcons=DLSS 5 is installed.%n%nStart SWG Restoration, set the upscaler to DLSS (DLAA) in the graphics options, then press Home (or Ctrl+Shift+D) in game to open the DLSS 5 panel. F6 turns DLSS 5 on and off.
en.SelectDirDesc=Where is SWG Restoration installed?
en.SelectDirLabel3=This is your main SWG Restoration folder (the one with "SWG Restoration.exe"). The installer puts its files into the "x64\dx12" subfolder by itself, so you don't need to pick it. If the folder below is wrong, choose the right one.
en.SelectDirBrowseLabel=Click Next if the folder is correct.
en.DiskSpaceMBLabel=About 1.5 GB of free disk space is needed (downloads and installed files).
en.ReadyLabel2a=Click Install. ReShade and the NVIDIA model are downloaded from their original sources (about 200 to 250 MB, depending on your graphics card) and verified. When you update, the files you already have are kept and not downloaded again.

[Tasks]
Name: "resetini"; Description: "Replace existing ReShade settings with the recommended ones (old ones are backed up)"; Flags: unchecked

[Files]
Source: "helper.ps1"; DestDir: "{#DataDir}"; Flags: ignoreversion
; Bundled: the SWG edition add-on and its licence notice (MIT); the helper verifies and places them
Source: "payload\renodx-dlss5.addon64"; DestDir: "{tmp}"; Flags: ignoreversion deleteafterinstall
Source: "payload\SWG-DLSS5-LICENSE.txt"; DestDir: "{tmp}"; Flags: ignoreversion deleteafterinstall
; The built-in looks' tile pictures (1.2); the helper places only those a player has not taken himself
Source: "payload\thumbs\*.rgba"; DestDir: "{tmp}\thumbs"; Flags: ignoreversion deleteafterinstall

[UninstallRun]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
  Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{#DataDir}\helper.ps1"" -Action uninstall -DataDir ""{#DataDir}"""; \
  Flags: runhidden waituntilterminated; RunOnceId: "DLSS5Remove"

[UninstallDelete]
Type: filesandordirs; Name: "{#DataDir}\backup"
Type: files; Name: "{#DataDir}\manifest.json"
Type: files; Name: "{#DataDir}\helper.ps1"
Type: files; Name: "{#DataDir}\install.log"
Type: dirifempty; Name: "{#DataDir}"

[Code]
const
  UrlReShade = 'https://reshade.me/downloads/ReShade_Setup_6.8.0_Addon.exe';
  ShaReShade = 'afe4c8f13048306307983b8b3d41d5bf00a86820440b0e57dea10950e1176445';
  { ReShade64.dll inside that setup, installed as dxgi.dll }
  InnerReShade = '0cee63f9c9f13f3ac909c5b4903f4dbb4b719a7ab3b4f13b0deaf83c814b94f7';
  { RTX 40/50 and unknown RTX: 310.9.16 SF build (same file in rhi-repo and thx114; RTX 4090: 4.8 ms vs 6.9 old);
    RTX 20/30: 310.9.16 F5 build made for them (RTX 3080: 9.4 ms vs 17.1 SF, 29.8 old).
    Up to 1.3.2 RTX 50 got NVIDIA's unmodified 310.8.0: helper.ps1 counts it as our own. }
  UrlModelSF    = 'https://github.com/RankFTW/rhi-repo/releases/download/dlssnr-310.9.16/nvngx_dlssnr_310.9.16.zip';
  ShaModelSF    = 'dbeb1f2790b5c621887db99b1a56ac8bd5cb35207e8c074cbb806710f7460cab';
  InnerModelSF  = 'cdfa6c1ec784867182164c7836f324f087b5c9f374d0c9fe46f54999feabf3ed';
  UrlModelF5    = 'https://github.com/thx114/HoYoShadeHub-DLSSNR-Runtimes/releases/download/nr-310.9.16/nvngx_dlssnr_310.9.16-F5-RTX20-30.zip';
  ShaModelF5    = '9c3a20ca0f73d59533563524f960e778d39d909d76151271bb175b68f9564187';
  InnerModelF5  = '30b6b599dbc593e5f9a8a0ddb2edac6f2f15ad0eaa967cd6bb0ab6bb224825c3';
  MinDriver = 61656;

var
  DownloadPage: TDownloadWizardPage;
  { Already in x64\dx12 with the right checksum: kept, not downloaded again }
  KeepReShade, KeepModel: Boolean;
  GpuName: String;
  GpuGen: Integer;
  DriverNum: Integer;

{ --- Finding the SWG folder --- }

function IsSwgDir(const D: String): Boolean;
begin
  Result := (D <> '') and DirExists(AddBackslash(D) + 'x64');
end;

function HasDx12Client(const D: String): Boolean;
begin
  Result := FileExists(AddBackslash(D) + 'x64\dx12\SwgClient_r.exe') or
            FileExists(AddBackslash(D) + 'x64\dx12\SwgClient_TC.exe');
end;

function DirFromUninstallKeys(RootKey: Integer): String;
var
  Names: TArrayOfString;
  I: Integer;
  Base, Key, S, D: String;
begin
  Result := '';
  Base := 'Software\Microsoft\Windows\CurrentVersion\Uninstall';
  if not RegGetSubkeyNames(RootKey, Base, Names) then
    Exit;
  for I := 0 to GetArrayLength(Names) - 1 do
  begin
    Key := Base + '\' + Names[I];
    if RegQueryStringValue(RootKey, Key, 'DisplayName', S) and (Pos('SWG RESTORATION', Uppercase(S)) = 1) then
    begin
      D := '';
      RegQueryStringValue(RootKey, Key, 'InstallLocation', D);
      if (D = '') and RegQueryStringValue(RootKey, Key, 'UninstallString', S) then
      begin
        if Copy(S, 1, 1) = '"' then
        begin
          Delete(S, 1, 1);
          S := Copy(S, 1, Pos('"', S) - 1);
        end;
        D := ExtractFileDir(S);
      end;
      D := RemoveBackslashUnlessRoot(D);
      if IsSwgDir(D) then
      begin
        Result := D;
        Exit;
      end;
    end;
  end;
end;

function GetDefaultDir(Param: String): String;
var
  Candidates: array of String;
  I: Integer;
begin
  if IsWin64 then
    Result := DirFromUninstallKeys(HKLM64);
  if Result = '' then Result := DirFromUninstallKeys(HKLM32);
  if Result = '' then Result := DirFromUninstallKeys(HKCU);
  if Result <> '' then
    Exit;
  SetArrayLength(Candidates, 5);
  Candidates[0] := 'C:\SWG Restoration';
  Candidates[1] := 'D:\SWG Restoration';
  Candidates[2] := ExpandConstant('{commonpf64}\SWG Restoration');
  Candidates[3] := ExpandConstant('{commonpf32}\SWG Restoration');
  Candidates[4] := ExpandConstant('{localappdata}\Programs\SWG Restoration');
  for I := 0 to GetArrayLength(Candidates) - 1 do
    if IsSwgDir(Candidates[I]) then
    begin
      Result := Candidates[I];
      Exit;
    end;
  Result := 'C:\SWG Restoration';
end;

{ --- Graphics card and running game via WMI --- }

function NvDriverNumber(const V: String): Integer;
var
  Digits: String;
  I: Integer;
begin
  { "32.0.16.1656" -> 61656 (= 616.56) }
  Digits := '';
  for I := 1 to Length(V) do
    if (V[I] >= '0') and (V[I] <= '9') then
      Digits := Digits + V[I];
  Result := 0;
  if Length(Digits) >= 5 then
    Result := StrToIntDef(Copy(Digits, Length(Digits) - 4, 5), 0);
end;

procedure DetectGpu;
var
  Locator, Service, Items, Item: Variant;
  I, P: Integer;
  N: String;
begin
  GpuName := '';
  GpuGen := 0;
  DriverNum := 0;
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('.', 'root\CIMV2');
    Items := Service.ExecQuery('SELECT Name, DriverVersion FROM Win32_VideoController');
    for I := 0 to Items.Count - 1 do
    begin
      Item := Items.ItemIndex(I);
      N := Item.Name;
      P := Pos('RTX ', Uppercase(N));
      if (Pos('NVIDIA', Uppercase(N)) > 0) and (P > 0) then
      begin
        GpuName := N;
        DriverNum := NvDriverNumber(Item.DriverVersion);
        case Copy(N, P + 4, 1) of
          '2': GpuGen := 20;
          '3': GpuGen := 30;
          '4': GpuGen := 40;
          '5': GpuGen := 50;
        else
          GpuGen := 1; { RTX without a recognisable series, e.g. workstation cards }
        end;
        if GpuGen >= 40 then
          Exit;
      end;
    end;
  except
    Log('WMI query failed: ' + GetExceptionMessage);
  end;
end;

function SwgRunning: Boolean;
var
  Locator, Service, Items: Variant;
begin
  Result := False;
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('.', 'root\CIMV2');
    Items := Service.ExecQuery('SELECT ProcessId FROM Win32_Process WHERE Name LIKE ''SwgClient%''');
    Result := Items.Count > 0;
  except
    Log('Process query failed: ' + GetExceptionMessage);
  end;
end;

{ --- Setup flow --- }

function InitializeSetup: Boolean;
begin
  Result := True;
  DetectGpu;
  if GpuName = '' then
  begin
    MsgBox('No NVIDIA RTX graphics card was found.' + #13#10#13#10 +
           'DLSS 5 only runs on NVIDIA RTX (RTX 40/50 recommended). Setup will now exit.',
           mbCriticalError, MB_OK);
    Result := False;
    Exit;
  end;
  if (GpuGen = 20) or (GpuGen = 30) then
    Result := MsgBox('Found: ' + GpuName + #13#10#13#10 +
                     'RTX 20/30 cards get a model variant made for them, but DLSS 5 still costs much more performance there than on RTX 40/50. Install anyway?',
                     mbConfirmation, MB_YESNO) = IDYES;
  if Result and (DriverNum > 0) and (DriverNum < MinDriver) then
    Result := MsgBox('Your NVIDIA driver is too old (' + IntToStr(DriverNum div 100) + '.' +
                     Copy(IntToStr(DriverNum), 4, 2) + ').' + #13#10 +
                     'DLSS 5 needs driver 616.56 or newer. Please update your driver first.' + #13#10#13#10 +
                     'Continue anyway?', mbError, MB_YESNO) = IDYES;
end;

{ An update keeps what it has (1.4.1): a file in x64\dx12 with the very checksum is not downloaded
  again - the model alone is 200 to 250 MB, and a small update should not fetch it each time. }
function InstalledAlready(const Name, Sha: String): Boolean;
var
  F: String;
begin
  Result := False;
  F := AddBackslash(RemoveBackslashUnlessRoot(WizardDirValue)) + 'x64\dx12\' + Name;
  if FileExists(F) then
    try
      Result := CompareText(GetSHA256OfFile(F), Sha) = 0;
    except
      Result := False;
    end;
end;

function OnDownloadProgress(const Url, FileName: String; const Progress, ProgressMax: Int64): Boolean;
begin
  Result := True;
end;

procedure InitializeWizard;
begin
  DownloadPage := CreateDownloadPage('Downloading files',
    'ReShade and the NVIDIA model are being downloaded from their original sources and verified.', @OnDownloadProgress);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  D: String;
begin
  Result := True;
  if CurPageID = wpSelectDir then
  begin
    D := RemoveBackslashUnlessRoot(WizardDirValue);
    { Wer x64 oder x64\dx12 auswaehlt, meint den SWG-Hauptordner }
    if CompareText(ExtractFileName(D), 'dx12') = 0 then
      D := ExtractFileDir(D);
    if (CompareText(ExtractFileName(D), 'x64') = 0) and IsSwgDir(ExtractFileDir(D)) then
      D := ExtractFileDir(D);
    if D <> RemoveBackslashUnlessRoot(WizardDirValue) then
      WizardForm.DirEdit.Text := D;
    if not IsSwgDir(D) then
    begin
      MsgBox('This folder does not contain SWG Restoration (the "x64" subfolder is missing).' + #13#10 +
             'Please choose the correct folder.', mbError, MB_OK);
      Result := False;
    end
    else if not HasDx12Client(D) then
    begin
      MsgBox('SWG Restoration was found, but without the new DX12 client (x64\dx12).' + #13#10 +
             'Please update SWG once through the launcher, then run this installer again.',
             mbError, MB_OK);
      Result := False;
    end;
  end
  else if CurPageID = wpReady then
  begin
    while SwgRunning do
      if SuppressibleMsgBox('SWG Restoration is still running. Please close the game, then click OK.',
                            mbInformation, MB_OKCANCEL, IDCANCEL) = IDCANCEL then
      begin
        Result := False;
        Exit;
      end;
    KeepReShade := InstalledAlready('dxgi.dll', InnerReShade);
    if (GpuGen = 20) or (GpuGen = 30) then
      KeepModel := InstalledAlready('nvngx_dlssnr.dll', InnerModelF5)
    else
      KeepModel := InstalledAlready('nvngx_dlssnr.dll', InnerModelSF);
    Log('Already installed: ReShade ' + IntToStr(Ord(KeepReShade)) + ', model ' + IntToStr(Ord(KeepModel)));
    if KeepReShade and KeepModel then
      Exit;
    DownloadPage.Clear;
    if not KeepReShade then
      DownloadPage.Add(UrlReShade, 'ReShade_Setup_6.8.0_Addon.exe', ShaReShade);
    if not KeepModel then
    begin
      if (GpuGen = 20) or (GpuGen = 30) then
        DownloadPage.Add(UrlModelF5, 'dlssnr.zip', ShaModelF5)
      else
        DownloadPage.Add(UrlModelSF, 'dlssnr.zip', ShaModelSF);
    end;
    DownloadPage.Show;
    try
      try
        DownloadPage.Download;
      except
        if DownloadPage.AbortedByUser then
          Log('Download cancelled by the user.')
        else
          SuppressibleMsgBox('Download failed: ' + AddPeriod(GetExceptionMessage) + #13#10#13#10 +
                             'Please check your internet connection and try again.', mbCriticalError, MB_OK, IDOK);
        Result := False;
      end;
    finally
      DownloadPage.Hide;
    end;
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Params, ModelSha, DataDir: String;
  RC: Integer;
begin
  if CurStep <> ssPostInstall then
    Exit;
  DataDir := ExpandConstant('{#DataDir}');
  if (GpuGen = 20) or (GpuGen = 30) then ModelSha := InnerModelF5
  else ModelSha := InnerModelSF;
  Params := '-NoProfile -ExecutionPolicy Bypass -File "' + DataDir + '\helper.ps1" -Action install' +
            ' -Swg "' + RemoveBackslashUnlessRoot(WizardDirValue) + '"' +
            ' -Tmp "' + ExpandConstant('{tmp}') + '"' +
            ' -DataDir "' + DataDir + '"' +
            ' -ModelSha ' + ModelSha +
            ' -ReShadeSha ' + InnerReShade +
            ' -Version {#AppVersion}';
  if KeepReShade then
    Params := Params + ' -KeepReShade';
  if KeepModel then
    Params := Params + ' -KeepModel';
  if WizardIsTaskSelected('resetini') then
    Params := Params + ' -ResetIni';
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), Params, '', SW_HIDE,
              ewWaitUntilTerminated, RC) or (RC <> 0) then
    MsgBox('Something went wrong while setting things up (code ' + IntToStr(RC) + ').' + #13#10 +
           'Details are in ' + DataDir + '\install.log', mbError, MB_OK);
end;

function InitializeUninstall: Boolean;
begin
  Result := True;
  while SwgRunning do
    if SuppressibleMsgBox('SWG Restoration is still running. Please close the game, then click OK.',
                          mbInformation, MB_OKCANCEL, IDCANCEL) = IDCANCEL then
    begin
      Result := False;
      Exit;
    end;
end;
