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
en.DiskSpaceMBLabel=About 300 MB of free disk space is needed (downloads and installed files).
en.ReadyLabel2a=Click Install. The files are first downloaded from the original sources (about 120 MB) and verified.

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
  { RTX 50: NVIDIA's unmodified model; RTX 20/30/40: ShortFuse build with Ada/Turing paths }
  UrlModel50    = 'https://github.com/RankFTW/rhi-repo/releases/download/dlssnr-310.8.0/nvngx_dlssnr_310.8.0.zip';
  ShaModel50    = '388c0a7912e15ec911b9c9e11a692142b11fe387ddf2b637d8c358138fffb3ac';
  InnerModel50  = 'e16bcf15e16e13f527491cdf7845b2fe6521a738d8f7c9c721866a8496e1fc8e';
  UrlModelSF    = 'https://github.com/RankFTW/rhi-repo/releases/download/dlssnr-310.8.SF-v2/nvngx_dlssnr_310.8.SF-v2.zip';
  ShaModelSF    = '1da35941894994eb087e017577829e492454e9bae3a6a9397027069ceb74955c';
  InnerModelSF  = '6eb209e764f39872625debd6abaf45e2bb6322f6f270f781f70c059ae30b3927';
  MinDriver = 61656;

var
  DownloadPage: TDownloadWizardPage;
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
                     'On RTX 20/30 cards DLSS 5 runs very slowly and is barely tested. Install anyway?',
                     mbConfirmation, MB_YESNO) = IDYES;
  if Result and (DriverNum > 0) and (DriverNum < MinDriver) then
    Result := MsgBox('Your NVIDIA driver is too old (' + IntToStr(DriverNum div 100) + '.' +
                     Copy(IntToStr(DriverNum), 4, 2) + ').' + #13#10 +
                     'DLSS 5 needs driver 616.56 or newer. Please update your driver first.' + #13#10#13#10 +
                     'Continue anyway?', mbError, MB_YESNO) = IDYES;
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
    DownloadPage.Clear;
    DownloadPage.Add(UrlReShade, 'ReShade_Setup_6.8.0_Addon.exe', ShaReShade);
    if GpuGen = 50 then
      DownloadPage.Add(UrlModel50, 'dlssnr.zip', ShaModel50)
    else
      DownloadPage.Add(UrlModelSF, 'dlssnr.zip', ShaModelSF);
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
  if GpuGen = 50 then ModelSha := InnerModel50 else ModelSha := InnerModelSF;
  Params := '-NoProfile -ExecutionPolicy Bypass -File "' + DataDir + '\helper.ps1" -Action install' +
            ' -Swg "' + RemoveBackslashUnlessRoot(WizardDirValue) + '"' +
            ' -Tmp "' + ExpandConstant('{tmp}') + '"' +
            ' -DataDir "' + DataDir + '"' +
            ' -ModelSha ' + ModelSha +
            ' -Version {#AppVersion}';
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
