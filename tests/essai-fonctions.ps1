# Tests des fonctions de Installer-MaxPayne1.ps1, sans toucher au jeu. Lance :
#   powershell -ExecutionPolicy Bypass -File .\tests\essai-fonctions.ps1
# Il faut MaxPayne.WidescreenFix.zip et Steamless.v3.1.0.5.zip dans le dossier de travail (le script les y met),
# et un acces a GitHub (les telechargements sont testes en vrai).
param(
    [string]$Script = (Join-Path $PSScriptRoot '..\Installer-MaxPayne1.ps1'),
    [string]$Dl = (Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads\MaxPayne1-Mods')
)
# Charge les fonctions et reglages du script, sans lancer le programme principal.
$source = [IO.File]::ReadAllText($Script)
$source = $source.Substring(0, $source.IndexOf('$CodeSortie = 0'))
$source = $source -replace '(?s)^.*?\[CmdletBinding\(\)\]\s*param\(.*?\)\r?\n', ''
$Simulation = $false; $Oui = $true
. ([scriptblock]::Create($source))
$ErrorActionPreference = 'Stop'

$ok = 0; $ko = 0
function Verifie([string]$nom, [bool]$condition) {
    if ($condition) { $script:ok++; Write-Host "OK  $nom" } else { $script:ko++; Write-Host "KO  $nom" -ForegroundColor Red }
}

$tmp = Join-Path $env:TEMP ('essai-mp1-' + [guid]::NewGuid())
New-Item -ItemType Directory $tmp | Out-Null
try {
    $wsf = Join-Path $tmp 'wsf'
    Extraire-Zip "$Dl\MaxPayne.WidescreenFix.zip" $wsf

    # 1. ini du Widescreen Fix : WriteSettingsToFile vaut 0 a l'origine, le reste est deja conforme
    $ini = Join-Path $tmp 'wsf.ini'
    Copy-Item "$wsf\scripts\MaxPayne.WidescreenFix.ini" $ini
    $diffs = @(Comparer-Ini $ini $IniWidescreen)
    Verifie 'ini WSF : seule difference = WriteSettingsToFile' ($diffs.Count -eq 1 -and $diffs[0].Reglage -eq 'WriteSettingsToFile' -and $diffs[0].Actuel -eq '0')
    Appliquer-Ini $ini $diffs
    Verifie 'ini WSF : conforme apres correction' (@(Comparer-Ini $ini $IniWidescreen).Count -eq 0)
    $ligne = (Get-Content $ini | Where-Object { $_ -like 'WriteSettingsToFile*' })
    Verifie 'ini WSF : commentaire garde' ($ligne -match '^WriteSettingsToFile = 1\s+// Keeps')
    Verifie 'ini WSF : sauvegarde creee' (Test-Path "$ini.bak_avant_script")

    # 2. dxwrapper.ini : deja conforme
    Verifie 'dxwrapper.ini conforme' (@(Comparer-Ini "$wsf\scripts\dxwrapper.ini" $IniDxwrapper).Count -eq 0)

    # 3. settings.ini du jeu
    $s = Join-Path $tmp 'settings.ini'
    [IO.File]::WriteAllText($s, "[Advanced Settings]`r`nLevel Texture Detail=1`r`nFiltering Mode=2`r`nAntialiasing=4`r`n")
    $diffs = @(Comparer-Ini $s $IniJeu)
    Verifie 'settings.ini : 2 differences' ($diffs.Count -eq 2)
    Appliquer-Ini $s $diffs
    Verifie 'settings.ini : corrige' ([IO.File]::ReadAllText($s) -eq "[Advanced Settings]`r`nLevel Texture Detail=2`r`nFiltering Mode=2`r`nAntialiasing=8`r`n")

    # 4. difficulty.txt : seul le bloc avant [nightmare] change
    $bloc = "`t`t{`r`n`t`t`tHealthGainedFromPainkiller = 100%; // c`r`n`t`t`tEnemyHealthMultiplier = 0.3;`r`n`t`t`tAmmoFoundMultiplier = 1.5;`r`n`t`t`tPlayerHealthMultiplier = 2.9;`r`n`t`t`tHealthRegenerateMultiplier = 6%;`r`n`t`t`tHealthGainedImmediately = 8%;`r`n`t`t}`r`n"
    $texte = "[difficulty]`r`n{`r`n`t[normal]`r`n`t{`r`n`t`t[minimum]`r`n$bloc`t`t[default]`r`n$bloc`t}`r`n`t[nightmare]`r`n`t{`r`n`t`t[default]`r`n$bloc`t}`r`n}`r`n"
    $d = Join-Path $tmp 'difficulty.txt'
    [IO.File]::WriteAllText($d, $texte)
    $diffs = @(Comparer-Difficulte $d)
    Verifie 'difficulte : 6 differences' ($diffs.Count -eq 6)
    Appliquer-Difficulte $d $diffs
    Verifie 'difficulte : conforme apres correction' (@(Comparer-Difficulte $d).Count -eq 0)
    $apres = [IO.File]::ReadAllText($d)
    $cauchemar = $apres.Substring($apres.IndexOf('[nightmare]'))
    Verifie 'difficulte : [nightmare] intact' ($cauchemar -eq $texte.Substring($texte.IndexOf('[nightmare]')))
    Verifie 'difficulte : point-virgule et commentaire gardes' ($apres -match 'HealthGainedFromPainkiller = 50%; // c')

    # 5. Extraction du WSF avec sauvegarde de ce qui est remplace
    $jeu = Join-Path $tmp 'jeu'; New-Item -ItemType Directory $jeu | Out-Null
    [IO.File]::WriteAllText("$jeu\MSVCP60.dll", 'original')
    Extraire-Zip "$Dl\MaxPayne.WidescreenFix.zip" $jeu (Join-Path $jeu '_Backup_Originaux')
    Verifie 'zip : original sauvegarde' ([IO.File]::ReadAllText("$jeu\_Backup_Originaux\MSVCP60.dll") -eq 'original')
    Verifie 'zip : fichier remplace' ((Get-Item "$jeu\MSVCP60.dll").Length -eq 1682664)
    Verifie 'zip : seul le fichier remplace est sauvegarde' (@(Get-ChildItem "$jeu\_Backup_Originaux" -Recurse -File).Count -eq 1)
    Verifie 'zip : asi present' (Test-Path "$jeu\scripts\MaxPayne.WidescreenFix.asi")

    # 6. Zip malveillant : refuse avant toute ecriture
    $mal = Join-Path $tmp 'mal.zip'
    $z = [IO.Compression.ZipFile]::Open($mal, 'Create')
    [void]$z.CreateEntry('bon.txt'); [void]$z.CreateEntry('../evade.txt'); $z.Dispose()
    $dest = Join-Path $tmp 'dest'; New-Item -ItemType Directory $dest | Out-Null
    $refuse = $false; try { Extraire-Zip $mal $dest } catch { $refuse = $true }
    Verifie 'zip malveillant refuse, rien ecrit' ($refuse -and -not (Test-Path "$dest\bon.txt") -and -not (Test-Path "$tmp\evade.txt"))

    # 7. En-tete PE : LAA active sur une copie d'un exe 32 bits sans .bind
    $exe = Join-Path $tmp 'test.exe'
    $sl = Join-Path $tmp 'sl'; Extraire-Zip "$Dl\Steamless.v3.1.0.5.zip" $sl
    Copy-Item "$sl\Steamless.CLI.exe" $exe
    $avant = Lire-Pe $exe
    Activer-Laa $exe
    $apresPe = Lire-Pe $exe
    $o = [IO.File]::ReadAllBytes("$sl\Steamless.CLI.exe"); $n = [IO.File]::ReadAllBytes($exe)
    $nbDiff = 0; for ($i = 0; $i -lt $o.Length; $i++) { if ($o[$i] -ne $n[$i]) { $nbDiff++ } }
    Verifie 'PE : LAA absent avant, present apres, sans .bind' ((-not $avant.Laa) -and $apresPe.Laa -and -not $apresPe.Bind)
    Verifie 'PE : un seul octet modifie' ($nbDiff -eq 1)

    # 8. Niveaux abimes : un fichier modifie ou absent est signale, des fichiers sains ne le sont pas
    $niveaux = Join-Path $tmp 'niveaux'; New-Item -ItemType Directory $niveaux | Out-Null
    [IO.File]::WriteAllText("$niveaux\x_level1.ras", 'abime')
    Verifie 'niveaux : abime et absents signales' ((@(Trouver-NiveauxAbimes $niveaux) -join ',') -eq 'x_level1.ras,x_level2.ras,x_level3.ras')
    $script:NiveauxSains = [ordered]@{ 'x_level1.ras' = (Get-FileHash "$niveaux\x_level1.ras" -Algorithm SHA1).Hash.ToLower() }
    Verifie 'niveaux : fichier sain non signale' (@(Trouver-NiveauxAbimes $niveaux).Count -eq 0)

    # 9. Telechargements reels (GitHub) avec empreinte
    Telecharger-Widescreen (Join-Path $tmp 'wsf.zip')
    Verifie 'GitHub : Widescreen Fix telecharge via le tag mp1' (Test-Path (Join-Path $tmp 'wsf.zip'))
    Telecharger $SteamlessUrl (Join-Path $tmp 'steamless.zip') $SteamlessSha256
    Verifie 'GitHub : Steamless telecharge, empreinte conforme' (Test-Path (Join-Path $tmp 'steamless.zip'))
    $refuse = $false; try { Telecharger $SteamlessUrl (Join-Path $tmp 'faux.zip') ('0' * 64) } catch { $refuse = $true }
    Verifie 'GitHub : mauvaise empreinte refusee, rien garde' ($refuse -and -not (Test-Path (Join-Path $tmp 'faux.zip')) -and -not (Test-Path (Join-Path $tmp 'faux.zip.part')))
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force
}
if ($ko -eq 0) { Write-Host "OK : $ok verifications reussies" } else { Write-Host "ECHEC : $ko sur $($ok + $ko)"; exit 1 }
