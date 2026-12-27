#requires -version 5
# لانشر تعريب موروويند لـ OpenMW
# نافذة وحدة: كشف تلقائي، تثبيت / إصلاح، إزالة، فحص الحالة، تشغيل اللعبة.
# ما يلمس ملفات اللعبة: ملفات التعريب تنحط في Documents\My Games\OpenMW\Arabic والتعديل بس على ملفات إعدادات OpenMW.
# للتجربة بدون واجهة: launcher.ps1 -NoGui -Action install|uninstall|status
param([string]$Action = '', [switch]$NoGui)

$ErrorActionPreference = 'Stop'
$Version = '3.6'
$Title = 'تعريب موروويند'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$inv = [Globalization.CultureInfo]::InvariantCulture
$Gui = -not $NoGui

$PkgRoot = Split-Path -Parent $PSScriptRoot
$Src = Join-Path $PkgRoot 'files'
$Docs = if ($env:ARABIC_TEST_HOME) { $env:ARABIC_TEST_HOME } else { [Environment]::GetFolderPath('MyDocuments') }
$CfgDir = Join-Path $Docs 'My Games\OpenMW'
$OpenmwCfg = Join-Path $CfgDir 'openmw.cfg'
$SettingsCfg = Join-Path $CfgDir 'settings.cfg'
$LauncherCfg = Join-Path $CfgDir 'launcher.cfg'
$ModDir = Join-Path $CfgDir 'Arabic'
$BackupDir = Join-Path $ModDir 'backup'
$StateFile = Join-Path $BackupDir 'original.txt'
$OurContent = @('Morrowind_Arabic.esp', 'Morrowind_Arabic_UI.esp', 'LangSwap.omwscripts')
$OldContent = @('ArabicLang.omwscripts')
$Masters = @('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')

if ($Gui) {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()
}

# ---------------------------------------------------------------- رسائل وسجل
$script:LogBox = $null
$script:Bar = $null
function Log($m) {
    if ($script:LogBox) { $script:LogBox.AppendText($m + [Environment]::NewLine); [System.Windows.Forms.Application]::DoEvents() }
    else { Write-Host $m }
}
function Progress($p) {
    if ($script:Bar) { $script:Bar.Value = [math]::Max(0, [math]::Min(100, [int]$p)); [System.Windows.Forms.Application]::DoEvents() }
}
function Msg($text, $icon = 'Information') {
    if ($Gui) {
        [void][System.Windows.Forms.MessageBox]::Show($text, $Title, 'OK', $icon, 'Button1',
            ([System.Windows.Forms.MessageBoxOptions]::RightAlign -bor [System.Windows.Forms.MessageBoxOptions]::RtlReading))
    } else { Write-Host "MSG[$icon]: $text" }
}
function Ask($text) {
    if (-not $Gui) { Write-Host "ASK: $text"; return $true }
    $r = [System.Windows.Forms.MessageBox]::Show($text, $Title, 'YesNo', 'Question', 'Button2',
        ([System.Windows.Forms.MessageBoxOptions]::RightAlign -bor [System.Windows.Forms.MessageBoxOptions]::RtlReading))
    return $r -eq 'Yes'
}

# ---------------------------------------------------------------- ملفات الإعدادات
function ReadLines($p) {
    $l = New-Object 'System.Collections.Generic.List[string]'
    if (Test-Path -LiteralPath $p) { foreach ($x in [IO.File]::ReadAllLines($p, $utf8)) { $l.Add($x) } }
    return , $l
}
function WriteLines($p, $lines) { [IO.File]::WriteAllLines($p, [string[]]$lines, $utf8) }
function Unquote($v) {
    $v = $v.Trim()
    if ($v.StartsWith('"') -and $v.EndsWith('"') -and $v.Length -ge 2) { $v = $v.Substring(1, $v.Length - 2).Replace('&"', '"').Replace('&&', '&') }
    return $v
}
function SamePath($a, $b) { return ($a.TrimEnd('\', '/') -ieq $b.TrimEnd('\', '/')) }
function DataDirs($cfg) {
    $d = @()
    foreach ($l in $cfg) { if ($l -match '^\s*data\s*=\s*(.+)$') { $d += (Unquote $matches[1]) } }
    return $d
}
function CfgValue($cfg, $key) {
    $v = $null
    foreach ($l in $cfg) { if ($l -match ('^\s*' + [regex]::Escape($key) + '\s*=\s*(.*)$')) { $v = $matches[1].Trim() } }
    return $v
}
function IniGet($lines, $sec, $key) {
    $cur = ''
    foreach ($l in $lines) {
        if ($l -match '^\s*\[(.+)\]\s*$') { $cur = $matches[1]; continue }
        if ($cur -eq $sec -and $l -match ('^\s*' + [regex]::Escape($key) + '\s*=\s*(.*)$')) { return $matches[1].Trim() }
    }
    return $null
}
function IniSet($lines, $sec, $key, $val) {
    $cur = ''; $secIdx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        if ($l -match '^\s*\[(.+)\]\s*$') { $cur = $matches[1]; if ($cur -eq $sec) { $secIdx = $i }; continue }
        if ($cur -eq $sec -and $l -match ('^\s*' + [regex]::Escape($key) + '\s*=')) { $lines[$i] = "$key = $val"; return }
    }
    if ($secIdx -lt 0) { $lines.Add(''); $lines.Add("[$sec]"); $lines.Add("$key = $val") }
    else { $lines.Insert($secIdx + 1, "$key = $val") }
}
function Num($s, $def) { $d = 0.0; if ($s -and [double]::TryParse($s, [Globalization.NumberStyles]::Float, $inv, [ref]$d)) { return $d } else { return $def } }

# ---------------------------------------------------------------- كشف اللعبة
function GameRunning {
    return [bool](Get-Process -Name 'openmw-launcher', 'openmw', 'openmw-cs' -ErrorAction SilentlyContinue)
}
function SteamMorrowind {
    # Steam: مكان Steam من الريجستري، وبعدين كل المكتبات في libraryfolders.vdf، ونبحث عن appmanifest_22320.acf
    $roots = @()
    foreach ($k in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') {
        try { $p = Get-ItemProperty -Path $k -ErrorAction Stop; foreach ($n in 'SteamPath', 'InstallPath') { if ($p.$n) { $roots += ($p.$n -replace '/', '\') } } } catch { }
    }
    $libs = @()
    foreach ($r in ($roots | Select-Object -Unique)) {
        $libs += $r
        $vdf = Join-Path $r 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) { $libs += ($m.Groups[1].Value -replace '\\\\', '\') }
        }
    }
    foreach ($lib in ($libs | Select-Object -Unique)) {
        if (Test-Path -LiteralPath (Join-Path $lib 'steamapps\appmanifest_22320.acf')) {
            $d = Join-Path $lib 'steamapps\common\Morrowind\Data Files'
            if (Test-Path -LiteralPath (Join-Path $d 'Morrowind.esm')) { return $d }
        }
    }
    return $null
}
function GogMorrowind {
    foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games', 'HKLM:\SOFTWARE\GOG.com\Games') {
        try {
            foreach ($g in Get-ChildItem -Path $k -ErrorAction Stop) {
                $p = Get-ItemProperty -Path $g.PSPath
                if ($p.gameName -like '*Morrowind*' -and $p.path) {
                    $d = Join-Path $p.path 'Data Files'
                    if (Test-Path -LiteralPath (Join-Path $d 'Morrowind.esm')) { return $d }
                }
            }
        } catch { }
    }
    return $null
}
function FindOpenMW {
    # مكان تثبيت OpenMW: من قائمة البرامج المثبتة، وبعدين Program Files
    $c = @()
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') {
        try { foreach ($p in Get-ItemProperty -Path $k -ErrorAction Stop) { if ($p.DisplayName -like 'OpenMW*' -and $p.InstallLocation) { $c += $p.InstallLocation } } } catch { }
    }
    foreach ($pf in $env:ProgramFiles, ${env:ProgramFiles(x86)}) {
        if ($pf) { try { $c += (Get-ChildItem -LiteralPath $pf -Directory -Filter 'OpenMW*' -ErrorAction Stop | Sort-Object Name -Descending | ForEach-Object { $_.FullName }) } catch { } }
    }
    foreach ($d in $c) { if ($d -and (Test-Path -LiteralPath (Join-Path $d 'openmw.exe'))) { return $d } }
    return $null
}

# ---------------------------------------------------------------- ملفات التعريب (بصمات sha256)
function Manifest {
    $m = Join-Path $Src 'manifest.json'
    if (-not (Test-Path -LiteralPath $m)) { throw 'ملف manifest.json ناقص من الحزمة. حمّل الحزمة من جديد.' }
    $list = (ConvertFrom-Json ([IO.File]::ReadAllText($m, $utf8))).files
    $sep = [IO.Path]::DirectorySeparatorChar
    foreach ($f in $list) { $f.path = ($f.path -replace '[\\/]', $sep) }
    return $list
}
function Hash($p) { return (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToUpperInvariant() }
function CheckPayload($files) {
    $bad = @()
    $i = 0
    foreach ($f in $files) {
        $i++; Progress (5 + 25 * $i / $files.Count)
        $p = Join-Path $Src $f.path
        if (-not (Test-Path -LiteralPath $p)) { $bad += $f.path; continue }
        if ((Get-Item -LiteralPath $p).Length -ne [int64]$f.size -or (Hash $p) -ne $f.sha256) { $bad += $f.path }
    }
    return $bad
}

# ---------------------------------------------------------------- الحالة
function GetStatus {
    $s = [ordered]@{ cfg = $false; masters = @(); mwDir = $null; conflict = $null; installed = $false; filesOk = 0; filesBad = @(); filesTotal = 0
        encoding = $false; font = $false; content = $false; language = $false; locales = $false; openmw = $null; steam = $null }
    $s.openmw = FindOpenMW
    if (-not (Test-Path -LiteralPath $OpenmwCfg)) { $s.steam = SteamMorrowind; if (-not $s.steam) { $s.steam = GogMorrowind }; return $s }
    $s.cfg = $true
    $cfg = ReadLines $OpenmwCfg
    $joined = ($cfg -join "`n")
    foreach ($m in $Masters) { if ($joined -notmatch ('(?im)^\s*content\s*=\s*' + [regex]::Escape($m) + '\s*$')) { $s.masters += $m } }
    foreach ($d in (DataDirs $cfg)) {
        if (-not $s.mwDir -and (Test-Path -LiteralPath (Join-Path $d 'Morrowind.esm'))) { $s.mwDir = $d }
        if (-not (SamePath $d $ModDir) -and (Test-Path -LiteralPath (Join-Path $d 'Morrowind_Arabic.esp'))) { $s.conflict = $d }
    }
    if (-not $s.mwDir) { $s.steam = SteamMorrowind; if (-not $s.steam) { $s.steam = GogMorrowind } }
    $s.installed = (Test-Path -LiteralPath $ModDir) -and (Test-Path -LiteralPath $StateFile)
    try {
        $files = Manifest; $s.filesTotal = $files.Count
        if ($s.installed) {
            foreach ($f in $files) {
                $p = Join-Path $ModDir $f.path
                if ((Test-Path -LiteralPath $p) -and (Get-Item -LiteralPath $p).Length -eq [int64]$f.size -and (Hash $p) -eq $f.sha256) { $s.filesOk++ } else { $s.filesBad += $f.path }
            }
        }
    } catch { }
    $s.encoding = ((CfgValue $cfg 'encoding') -eq 'win1251')
    $s.font = ($joined -match '(?im)^\s*fallback\s*=\s*Fonts_Font_0\s*,\s*ArabicMW\s*$')
    $s.content = $true
    foreach ($c in $OurContent) { if ($joined -notmatch ('(?im)^\s*content\s*=\s*' + [regex]::Escape($c) + '\s*$')) { $s.content = $false } }
    $lc = ReadLines $LauncherCfg
    $s.language = ((CfgValue $lc 'language') -eq 'Russian')
    $st = ReadLines $SettingsCfg
    $s.locales = ((IniGet $st 'General' 'preferred locales') -match '^ar')
    return $s
}
function StatusText($s) {
    $ok = [char]0x2714; $no = [char]0x2716
    $t = New-Object System.Collections.Generic.List[string]
    if (-not $s.cfg) {
        $t.Add("$no ما لقيت إعدادات OpenMW. شغّل OpenMW Launcher مرة وكمّل إعداد اللعبة.")
        if ($s.steam) { $t.Add("$ok لقيت موروويند في: $($s.steam)") }
        return ($t -join [Environment]::NewLine)
    }
    if ($s.masters.Count -eq 0) { $t.Add("$ok موروويند وTribunal وBloodmoon مفعّلة") } else { $t.Add("$no ناقص في اللانشر: " + ($s.masters -join '، ')) }
    if ($s.mwDir) { $t.Add("$ok ملفات اللعبة: $($s.mwDir)") }
    if ($s.openmw) { $t.Add("$ok OpenMW: $($s.openmw)") } else { $t.Add("$no ما لقيت مكان تثبيت OpenMW (زر التشغيل ما راح يشتغل)") }
    if ($s.conflict) { $t.Add("$no التعريب مركّب بطريقة ثانية في: $($s.conflict)") }
    if ($s.installed) {
        if ($s.filesBad.Count -eq 0) { $t.Add("$ok ملفات التعريب سليمة ($($s.filesOk) ملف)") }
        else { $t.Add("$no ملفات تعريب ناقصة أو متغيرة: $($s.filesBad.Count). اضغط تثبيت / إصلاح") }
        $set = @(); if (-not $s.encoding) { $set += 'الترميز' }; if (-not $s.font) { $set += 'الخط' }; if (-not $s.content) { $set += 'ملفات التعريب في القائمة' }
        if (-not $s.language) { $set += 'لغة اللانشر' }; if (-not $s.locales) { $set += 'لغة القوائم' }
        if ($set.Count -eq 0) { $t.Add("$ok إعدادات التعريب كاملة") } else { $t.Add("$no إعدادات ناقصة: " + ($set -join '، ') + '. اضغط تثبيت / إصلاح') }
    } elseif (-not $s.conflict) { $t.Add("$no التعريب مو مركّب") }
    return ($t -join [Environment]::NewLine)
}

# ---------------------------------------------------------------- تثبيت / إصلاح
function ApplyConfigs {
    $cfg = ReadLines $OpenmwCfg
    $dataLine = 'data="' + $ModDir.Replace('&', '&&') + '"'
    $out = New-Object 'System.Collections.Generic.List[string]'
    $fontDone = $false
    foreach ($l in $cfg) {
        if ($l -match '^\s*encoding\s*=') { continue }
        $skip = $false
        foreach ($c in ($OurContent + $OldContent)) { if ($l -match ('^\s*content\s*=\s*' + [regex]::Escape($c) + '\s*$')) { $skip = $true } }
        if ($skip) { continue }
        if ($l.Trim() -eq $dataLine) { continue }
        if ($l -match '^\s*fallback\s*=\s*Fonts_Font_0\s*,') { $out.Add('fallback=Fonts_Font_0,ArabicMW'); $fontDone = $true; continue }
        $out.Add($l)
    }
    if (-not $fontDone) { $out.Add('fallback=Fonts_Font_0,ArabicMW') }
    $lastData = -1; for ($i = 0; $i -lt $out.Count; $i++) { if ($out[$i] -match '^\s*data\s*=') { $lastData = $i } }
    if ($lastData -ge 0) { $out.Insert($lastData + 1, $dataLine) } else { $out.Add($dataLine) }
    foreach ($c in $OurContent) { $out.Add("content=$c") }
    $out.Add('encoding=win1251')
    WriteLines $OpenmwCfg $out

    $set = ReadLines $SettingsCfg
    IniSet $set 'GUI' 'font size' '18'
    IniSet $set 'GUI' 'subtitles' 'true'
    IniSet $set 'General' 'preferred locales' 'ar,en'
    # نافذة الحوار لازم تكون عريضة كفاية للأسطر العربية (تقريبا 1250 وحدة)
    $resX = Num (IniGet $set 'Video' 'resolution x') 0
    if ($resX -le 0) { if ($Gui) { $resX = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width } else { $resX = 1920 } }
    $scale = Num (IniGet $set 'GUI' 'scaling factor') 1.0
    $need = 1250.0
    $w = Num (IniGet $set 'Windows' 'dialogue w') 0.7
    if (($resX / $scale) * $w -lt $need) {
        if (($resX / $scale) * 0.95 -ge $need) { $w = $need / ($resX / $scale) }
        else { $scale = [math]::Floor(($resX * 0.95 / $need) * 100) / 100; $w = 0.95; IniSet $set 'GUI' 'scaling factor' $scale.ToString($inv) }
        IniSet $set 'Windows' 'dialogue w' ([math]::Round($w, 4).ToString($inv))
        IniSet $set 'Windows' 'dialogue x' ([math]::Round((1 - $w) / 2, 4).ToString($inv))
    }
    WriteLines $SettingsCfg $set

    if (Test-Path -LiteralPath $LauncherCfg) {
        $lc = ReadLines $LauncherCfg
        $prof = CfgValue $lc 'currentprofile'
        $lo = New-Object 'System.Collections.Generic.List[string]'
        $langDone = $false
        foreach ($l in $lc) {
            if ($l -match '^\s*language\s*=') { $lo.Add('language=Russian'); $langDone = $true; continue }
            if ($prof) {
                $skip = $false
                foreach ($c in ($OurContent + $OldContent)) { if ($l -eq "$prof/content=$c") { $skip = $true } }
                if ($l -eq "$prof/data=$ModDir") { $skip = $true }
                if ($skip) { continue }
            }
            $lo.Add($l)
        }
        if (-not $langDone) {
            $si = $lo.IndexOf('[Settings]')
            if ($si -ge 0) { $lo.Insert($si + 1, 'language=Russian') } else { $lo.Insert(0, ''); $lo.Insert(0, 'language=Russian'); $lo.Insert(0, '[Settings]') }
        }
        if ($prof) {
            $lastD = -1; $lastC = -1
            for ($i = 0; $i -lt $lo.Count; $i++) {
                if ($lo[$i].StartsWith("$prof/data=")) { $lastD = $i }
                if ($lo[$i].StartsWith("$prof/")) { $lastC = $i }
            }
            if ($lastC -ge 0) {
                for ($k = $OurContent.Count - 1; $k -ge 0; $k--) { $lo.Insert($lastC + 1, "$prof/content=$($OurContent[$k])") }
                if ($lastD -ge 0) { $lo.Insert($lastD + 1, "$prof/data=$ModDir") }
            }
        }
        WriteLines $LauncherCfg $lo
    }
}

function DoInstall {
    Progress 0
    Log '— بدء التثبيت / الإصلاح —'
    if (-not (Test-Path -LiteralPath $OpenmwCfg)) { Msg "ما لقيت إعدادات OpenMW في:`n$CfgDir`n`nشغّل OpenMW Launcher مرة وحدة وكمّل إعداد اللعبة، وبعدها ارجع هنا." 'Error'; return $false }
    if (GameRunning) { Msg 'اللعبة أو اللانشر حق OpenMW مفتوح. سكّرهم وجرّب مرة ثانية.' 'Warning'; return $false }
    $s = GetStatus
    if ($s.masters.Count -gt 0) { Msg ("التعريب يحتاج موروويند الكاملة مفعّلة في اللانشر.`nالناقص: " + ($s.masters -join ', ')) 'Error'; return $false }
    if ($s.conflict) { Msg "التعريب مركّب أصلا على هذا الجهاز في:`n$($s.conflict)`n`nما راح أكمّل عشان ما يتخرب الموجود." 'Warning'; return $false }

    Log 'فحص ملفات الحزمة...'
    $files = Manifest
    $bad = CheckPayload $files
    if ($bad.Count -gt 0) { Msg ("ملفات في الحزمة ناقصة أو خربانة، حمّل الحزمة من جديد:`n" + (($bad | Select-Object -First 5) -join "`n")) 'Error'; return $false }
    Log "الحزمة سليمة ($($files.Count) ملف)"

    # مساحة: نحتاج حجم الملفات مرتين تقريبا (نسخ مؤقتة)
    $need = 0; foreach ($f in $files) { $need += [int64]$f.size }
    try {
        $drive = [IO.Path]::GetPathRoot($CfgDir)
        if ($drive) { $free = (New-Object IO.DriveInfo($drive)).AvailableFreeSpace; if ($free -lt 2 * $need) { Msg ("المساحة ما تكفي. تحتاج تقريبا " + [math]::Ceiling(2 * $need / 1MB) + ' ميجا.') 'Error'; return $false } }
    } catch { }

    # نسخة احتياطية من الإعدادات الأصلية (أول مرة بس) + نسخة لهذي العملية عشان نرجّع لو صار خطأ
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    foreach ($f in $OpenmwCfg, $SettingsCfg, $LauncherCfg) {
        if ((Test-Path -LiteralPath $f) -and -not (Test-Path -LiteralPath (Join-Path $BackupDir (Split-Path -Leaf $f)))) { Copy-Item -LiteralPath $f -Destination $BackupDir }
    }
    if (-not (Test-Path -LiteralPath $StateFile)) {
        $cfg = ReadLines $OpenmwCfg
        $enc = CfgValue $cfg 'encoding'; if (-not $enc -or $enc -eq 'win1251') { $enc = 'win1252' }
        $font = ($cfg | Where-Object { $_ -match '^\s*fallback\s*=\s*Fonts_Font_0\s*,' } | Select-Object -First 1)
        if (-not $font -or $font -match 'ArabicMW') { $font = 'fallback=Fonts_Font_0,magic_cards_regular' }
        $lang = CfgValue (ReadLines $LauncherCfg) 'language'; if (-not $lang -or $lang -eq 'Russian') { $lang = 'English' }
        $loc = IniGet (ReadLines $SettingsCfg) 'General' 'preferred locales'; if (-not $loc -or $loc -match '^ar') { $loc = 'en' }
        $st = @(); $st += "encoding=$enc"; $st += "font=$font"; $st += "language=$lang"; $st += "locales=$loc"
        WriteLines $StateFile $st
    }
    $undo = Join-Path $env:TEMP ('arabic_mw_' + [guid]::NewGuid().ToString('N'))
    if (-not $env:TEMP) { $undo = Join-Path $BackupDir ('undo_' + [guid]::NewGuid().ToString('N')) }
    New-Item -ItemType Directory -Force -Path $undo | Out-Null
    foreach ($f in $OpenmwCfg, $SettingsCfg, $LauncherCfg) { if (Test-Path -LiteralPath $f) { Copy-Item -LiteralPath $f -Destination $undo } }

    try {
        # الملفات: ننسخ بس اللي ناقص أو متغيّر، كل ملف لملف مؤقت أول وبعدين يستبدل القديم
        $i = 0; $copied = 0
        foreach ($f in $files) {
            $i++; Progress (30 + 55 * $i / $files.Count)
            $dst = Join-Path $ModDir $f.path
            if ((Test-Path -LiteralPath $dst) -and (Get-Item -LiteralPath $dst).Length -eq [int64]$f.size -and (Hash $dst) -eq $f.sha256) { continue }
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
            $tmp = "$dst.tmp_$PID"
            Copy-Item -LiteralPath (Join-Path $Src $f.path) -Destination $tmp -Force
            if ((Hash $tmp) -ne $f.sha256) { Remove-Item -LiteralPath $tmp -Force; throw "فشل نسخ $($f.path)" }
            if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Force }
            Move-Item -LiteralPath $tmp -Destination $dst
            $copied++
        }
        Log "نسخت $copied ملف (والباقي كان سليم)"
        # ملفات قديمة من نسخ سابقة ما لها داعي
        $keep = @{}; foreach ($f in $files) { $keep[(Join-Path $ModDir $f.path).ToLowerInvariant()] = $true }
        foreach ($old in Get-ChildItem -LiteralPath $ModDir -Recurse -File) {
            if ($old.FullName.StartsWith($BackupDir, [StringComparison]::OrdinalIgnoreCase)) { continue }
            if (-not $keep.ContainsKey($old.FullName.ToLowerInvariant())) { Remove-Item -LiteralPath $old.FullName -Force; Log "شلت ملف قديم: $($old.Name)" }
        }
        foreach ($dir in (Get-ChildItem -LiteralPath $ModDir -Recurse -Directory | Sort-Object { $_.FullName.Length } -Descending)) {
            if (-not $dir.FullName.StartsWith($BackupDir, [StringComparison]::OrdinalIgnoreCase) -and -not (Get-ChildItem -LiteralPath $dir.FullName -Force)) { Remove-Item -LiteralPath $dir.FullName -Force }
        }
        Progress 88
        ApplyConfigs
        Log 'تعدّلت إعدادات OpenMW'
        Progress 95
        $s = GetStatus
        if ($s.filesBad.Count -gt 0 -or -not ($s.encoding -and $s.font -and $s.content -and $s.locales)) { throw 'الفحص بعد التثبيت ما نجح' }
        Progress 100
        Log '— تم التثبيت —'
        return $true
    } catch {
        Log ("خطأ: " + $_.Exception.Message + ' — أرجّع الإعدادات مثل ما كانت')
        foreach ($f in Get-ChildItem -LiteralPath $undo -File) { Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $CfgDir $f.Name) -Force }
        Msg ("صار خطأ أثناء التثبيت، ورجّعت إعداداتك مثل ما كانت:`n" + $_.Exception.Message) 'Error'
        return $false
    } finally {
        Remove-Item -LiteralPath $undo -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ---------------------------------------------------------------- إزالة
function DoUninstall {
    if (-not ((Test-Path -LiteralPath $ModDir) -and (Test-Path -LiteralPath $StateFile))) { Msg 'التعريب مو مركّب بهذا اللانشر، فما راح أغيّر شي.'; return $false }
    if (GameRunning) { Msg 'اللعبة أو اللانشر حق OpenMW مفتوح. سكّرهم وجرّب مرة ثانية.' 'Warning'; return $false }
    if (-not (Ask 'متأكد تبي تشيل التعريب وترجّع اللعبة إنجليزي؟')) { return $false }
    $enc = 'win1252'; $font = 'fallback=Fonts_Font_0,magic_cards_regular'; $lang = 'English'; $loc = 'en'
    foreach ($l in (ReadLines $StateFile)) {
        # النسخ القديمة من المثبت كانت تكتب كل شي في سطر واحد، فناخذ أول كلمة بس
        if ($l -match '^encoding=(\S+)') { $enc = $matches[1] }
        if ($l -match '(?:^|\s)font=(fallback=\S+)') { $font = $matches[1] }
        if ($l -match '(?:^|\s)language=(\S+)') { $lang = $matches[1] }
        if ($l -match '^locales=(\S+)') { $loc = $matches[1] }
    }
    $dataLine = 'data="' + $ModDir.Replace('&', '&&') + '"'
    $out = New-Object 'System.Collections.Generic.List[string]'
    foreach ($l in (ReadLines $OpenmwCfg)) {
        if ($l -match '^\s*encoding\s*=') { continue }
        $skip = $false
        foreach ($c in ($OurContent + $OldContent)) { if ($l -match ('^\s*content\s*=\s*' + [regex]::Escape($c) + '\s*$')) { $skip = $true } }
        if ($skip -or $l.Trim() -eq $dataLine) { continue }
        if ($l -match '^\s*fallback\s*=\s*Fonts_Font_0\s*,') { $out.Add($font); continue }
        $out.Add($l)
    }
    $out.Add("encoding=$enc")
    WriteLines $OpenmwCfg $out
    $set = ReadLines $SettingsCfg
    for ($i = 0; $i -lt $set.Count; $i++) { if ($set[$i] -match '^\s*preferred locales\s*=') { $set[$i] = "preferred locales = $loc" } }
    WriteLines $SettingsCfg $set
    if (Test-Path -LiteralPath $LauncherCfg) {
        $lo = New-Object 'System.Collections.Generic.List[string]'
        foreach ($l in (ReadLines $LauncherCfg)) {
            if ($l -match '^\s*language\s*=') { $lo.Add("language=$lang"); continue }
            $skip = $false
            foreach ($c in ($OurContent + $OldContent)) { if ($l -match ('/content=' + [regex]::Escape($c) + '$')) { $skip = $true } }
            if ($skip -or $l.EndsWith("/data=$ModDir")) { continue }
            $lo.Add($l)
        }
        WriteLines $LauncherCfg $lo
    }
    Remove-Item -LiteralPath $ModDir -Recurse -Force
    Log '— تمت الإزالة، واللعبة رجعت إنجليزي —'
    return $true
}

function LaunchGame {
    if (GameRunning) { Msg 'اللعبة مفتوحة أصلا.'; return }
    $d = FindOpenMW
    if (-not $d) { Msg 'ما لقيت OpenMW على الجهاز. شغّل اللعبة من OpenMW Launcher زي العادة.' 'Warning'; return }
    Start-Process -FilePath (Join-Path $d 'openmw.exe') -WorkingDirectory $d
    Log "شغّلت اللعبة من: $d"
}

# ---------------------------------------------------------------- بدون واجهة (للتجربة)
if (-not $Gui) {
    switch ($Action) {
        'install' { if (DoInstall) { Write-Host 'RESULT: installed' } else { Write-Host 'RESULT: not installed' } }
        'uninstall' { if (DoUninstall) { Write-Host 'RESULT: removed' } else { Write-Host 'RESULT: unchanged' } }
        default { Write-Host (StatusText (GetStatus)) }
    }
    return
}

# ---------------------------------------------------------------- صورة اللعبة فوق النافذة
# الصورة تنقرى من نسخة اللعبة اللي عند اللاعب نفسه (Data Files\Splash)، ما نوزّع صور اللعبة مع الحزمة.
function LoadTga($path) {
    $b = [IO.File]::ReadAllBytes($path)
    if ($b.Length -lt 18 -or $b[1] -ne 0 -or $b[2] -ne 2) { return $null }      # بس الصور غير المضغوطة
    $w = [BitConverter]::ToUInt16($b, 12); $h = [BitConverter]::ToUInt16($b, 14); $bpp = $b[16]
    if ($bpp -ne 24 -and $bpp -ne 32) { return $null }
    $fmt = if ($bpp -eq 24) { [System.Drawing.Imaging.PixelFormat]::Format24bppRgb } else { [System.Drawing.Imaging.PixelFormat]::Format32bppArgb }
    $row = [int]($w * $bpp / 8); $off = 18 + $b[0]
    if ($b.Length -lt $off + $row * $h) { return $null }
    $bmp = New-Object System.Drawing.Bitmap($w, $h, $fmt)
    $data = $bmp.LockBits((New-Object System.Drawing.Rectangle(0, 0, $w, $h)), [System.Drawing.Imaging.ImageLockMode]::WriteOnly, $fmt)
    $topDown = ($b[17] -band 0x20) -ne 0
    for ($y = 0; $y -lt $h; $y++) {
        $src = if ($topDown) { $y } else { $h - 1 - $y }
        [Runtime.InteropServices.Marshal]::Copy($b, $off + $src * $row, [IntPtr]($data.Scan0.ToInt64() + [int64]$y * $data.Stride), $row)
    }
    $bmp.UnlockBits($data)
    return $bmp
}
function SplashDirs {
    $d = @()
    if (Test-Path -LiteralPath $OpenmwCfg) { foreach ($x in (DataDirs (ReadLines $OpenmwCfg))) { $d += (Join-Path $x 'Splash') } }
    $st = SteamMorrowind; if ($st) { $d += (Join-Path $st 'Splash') }
    $gg = GogMorrowind; if ($gg) { $d += (Join-Path $gg 'Splash') }
    return $d
}
function BuildHeader {
    $W = 860; $H = 240
    $bgc = [System.Drawing.Color]::FromArgb(24, 17, 13)
    $splash = $null
    foreach ($dir in (SplashDirs)) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        $files = @(Get-ChildItem -LiteralPath $dir -Filter 'Splash_*.tga' -File -ErrorAction SilentlyContinue)
        if ($files.Count -eq 0) { continue }
        foreach ($f in ($files | Get-Random -Count $files.Count)) { $splash = LoadTga $f.FullName; if ($splash) { break } }
        if ($splash) { break }
    }
    if (-not $splash) { return $null }
    $bmp = New-Object System.Drawing.Bitmap($W, $H)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear($bgc)
    # النص العلوي من الصورة (فيه شعار اللعبة وراس المخلوق) على اليسار
    $srcH = [int]($splash.Width / 2)
    $g.DrawImage($splash, (New-Object System.Drawing.Rectangle(0, 0, 480, $H)), (New-Object System.Drawing.Rectangle(0, 0, $splash.Width, $srcH)), [System.Drawing.GraphicsUnit]::Pixel)
    $splash.Dispose()
    # تلاشي الصورة في اللون الغامق ناحية اليمين
    $fade = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point(300, 0)), (New-Object System.Drawing.Point(481, 0)), [System.Drawing.Color]::FromArgb(0, 24, 17, 13), $bgc)
    $g.FillRectangle($fade, 300, 0, 181, $H)
    $fade.Dispose()
    # العنوان
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::DirectionRightToLeft
    $fmt.Alignment = [System.Drawing.StringAlignment]::Near
    $tf = New-Object System.Drawing.Font('Segoe UI', 40, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $sf = New-Object System.Drawing.Font('Segoe UI', 18, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $shadow = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Black)
    $goldB = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(236, 206, 140))
    $subB = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(220, 200, 170))
    $r1 = New-Object System.Drawing.RectangleF(500, 56, 324, 60)
    $r1s = New-Object System.Drawing.RectangleF(502, 58, 324, 60)
    $g.DrawString($Title, $tf, $shadow, $r1s, $fmt)
    $g.DrawString($Title, $tf, $goldB, $r1, $fmt)
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(160, 110, 60), 2)
    $g.DrawLine($pen, 570, 136, 824, 136)
    $r2 = New-Object System.Drawing.RectangleF(500, 146, 324, 30)
    $g.DrawString('للعبة على OpenMW 0.51', $sf, $subB, $r2, $fmt)
    foreach ($o in $pen, $shadow, $goldB, $subB, $tf, $sf, $fmt, $g) { $o.Dispose() }
    return $bmp
}

# ---------------------------------------------------------------- الواجهة
try {
    $bg = [System.Drawing.Color]::FromArgb(24, 17, 13)
    $panel = [System.Drawing.Color]::FromArgb(36, 26, 20)
    $gold = [System.Drawing.Color]::FromArgb(222, 190, 128)
    $text = [System.Drawing.Color]::FromArgb(232, 222, 205)
    $font = New-Object System.Drawing.Font('Segoe UI', 10)

    $form = New-Object System.Windows.Forms.Form
    $form.Text = "$Title — لانشر التعريب v$Version"
    $form.ClientSize = New-Object System.Drawing.Size(860, 680)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedSingle'
    $form.MaximizeBox = $false
    $form.BackColor = $bg
    $form.ForeColor = $text
    $form.Font = $font
    $form.RightToLeft = 'Yes'

    $pic = New-Object System.Windows.Forms.PictureBox
    $pic.Location = New-Object System.Drawing.Point(0, 0)
    $pic.Size = New-Object System.Drawing.Size(860, 240)
    $pic.SizeMode = 'Normal'
    $hdr = $null
    try { $hdr = BuildHeader } catch { $hdr = $null }
    if ($hdr) { $pic.Image = $hdr }
    else {
        $bannerPath = Join-Path $PSScriptRoot 'banner.png'
        if (Test-Path -LiteralPath $bannerPath) { $pic.SizeMode = 'StretchImage'; $pic.Image = [System.Drawing.Image]::FromFile($bannerPath) }
    }
    $form.Controls.Add($pic)

    $status = New-Object System.Windows.Forms.Label
    $status.Location = New-Object System.Drawing.Point(20, 254)
    $status.Size = New-Object System.Drawing.Size(820, 150)
    $status.BackColor = $panel
    $status.Padding = New-Object System.Windows.Forms.Padding(10)
    $status.Text = 'جارٍ الفحص...'
    $form.Controls.Add($status)

    function NewButton($label, $x, $w, $primary) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = $label
        $b.Location = New-Object System.Drawing.Point($x, 418)
        $b.Size = New-Object System.Drawing.Size($w, 40)
        $b.FlatStyle = 'Flat'
        $b.FlatAppearance.BorderColor = $gold
        if ($primary) { $b.BackColor = [System.Drawing.Color]::FromArgb(120, 72, 30); $b.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold) }
        else { $b.BackColor = $panel }
        $b.ForeColor = $text
        $form.Controls.Add($b)
        return $b
    }
    $bInstall = NewButton 'تثبيت / إصلاح التعريب' 640 200 $true
    $bPlay = NewButton 'تشغيل اللعبة' 490 140 $false
    $bCheck = NewButton 'فحص الحالة' 340 140 $false
    $bFolder = NewButton 'فتح مجلد الإعدادات' 170 160 $false
    $bRemove = NewButton 'إزالة التعريب' 20 140 $false

    $script:Bar = New-Object System.Windows.Forms.ProgressBar
    $script:Bar.Location = New-Object System.Drawing.Point(20, 470)
    $script:Bar.Size = New-Object System.Drawing.Size(820, 14)
    $form.Controls.Add($script:Bar)

    $script:LogBox = New-Object System.Windows.Forms.TextBox
    $script:LogBox.Location = New-Object System.Drawing.Point(20, 494)
    $script:LogBox.Size = New-Object System.Drawing.Size(820, 140)
    $script:LogBox.Multiline = $true
    $script:LogBox.ReadOnly = $true
    $script:LogBox.ScrollBars = 'Vertical'
    $script:LogBox.BackColor = [System.Drawing.Color]::FromArgb(16, 12, 10)
    $script:LogBox.ForeColor = $text
    $form.Controls.Add($script:LogBox)

    $foot = New-Object System.Windows.Forms.Label
    $foot.Location = New-Object System.Drawing.Point(20, 644)
    $foot.Size = New-Object System.Drawing.Size(820, 26)
    $foot.ForeColor = $gold
    $foot.Text = "داخل اللعبة:  U يبدّل لغة الحوار   |   L النص الإنجليزي   |   , و . تقليب الصفحات        v$Version"
    $form.Controls.Add($foot)

    $all = @($bInstall, $bPlay, $bCheck, $bFolder, $bRemove)
    function Busy($on) { foreach ($b in $all) { $b.Enabled = -not $on }; $form.UseWaitCursor = $on; [System.Windows.Forms.Application]::DoEvents() }
    function Refresh-Status {
        $s = GetStatus
        $status.Text = StatusText $s
        $bRemove.Enabled = $s.installed
        $bPlay.Enabled = [bool]$s.openmw
    }

    $bInstall.Add_Click({
        Busy $true
        try { if (DoInstall) { Msg "تم تثبيت التعريب!`n`nشغّل اللعبة من هنا أو من OpenMW Launcher، وابدأ لعبة جديدة.`nلا تغيّر خيار اللغة في اللانشر، لازم يبقى Russian." } }
        catch { Msg ("صار خطأ:`n" + $_.Exception.Message) 'Error' }
        finally { Busy $false; Refresh-Status }
    })
    $bRemove.Add_Click({
        Busy $true
        try { if (DoUninstall) { Msg 'تمت إزالة التعريب، واللعبة رجعت إنجليزي.' } }
        catch { Msg ("صار خطأ:`n" + $_.Exception.Message) 'Error' }
        finally { Busy $false; Refresh-Status }
    })
    $bCheck.Add_Click({ Busy $true; try { Refresh-Status; Log 'تم الفحص' } finally { Busy $false } })
    $bFolder.Add_Click({ if (Test-Path -LiteralPath $CfgDir) { Start-Process explorer.exe -ArgumentList "`"$CfgDir`"" } })
    $bPlay.Add_Click({ try { LaunchGame } catch { Msg ("ما قدرت أشغّل اللعبة:`n" + $_.Exception.Message) 'Error' } })

    $form.Add_Shown({ Busy $true; try { Refresh-Status; Log "مجلد الإعدادات: $CfgDir" } finally { Busy $false } })
    [void]$form.ShowDialog()
} catch {
    Msg ("صار خطأ في اللانشر:`n" + $_.Exception.Message) 'Error'
}
