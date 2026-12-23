<#
.SYNOPSIS
  Installe et configure Max Payne 1 (version Steam) : Widescreen Fix, textures HD,
  francais, executable 4 Go, difficulte, reglages.

.DESCRIPTION
  Le script peut etre relance autant de fois que voulu :
    - ce qui est deja installe est repere et saute ;
    - la configuration est comparee aux reglages voulus, et les differences sont corrigees
      apres confirmation.

  Securite :
    - aucune modification sans confirmation (sauf avec -Oui) ;
    - -Simulation : n'ecrit rien dans le dossier du jeu et ne telecharge rien ;
    - sauvegarde avant chaque modification (les fichiers d'origine remplaces vont dans _Backup_Originaux) ;
    - seuls le Widescreen Fix et Steamless sont telecharges, depuis GitHub (HTTPS), empreinte SHA-256 verifiee ;
    - les archives .zip sont extraites avec une verification des chemins ;
    - aucun programme telecharge n'est lance, sauf Steamless (avec confirmation) ;
    - aucun droit administrateur, aucune modification du registre.

.PARAMETER DossierJeu
  Dossier de Max Payne (celui qui contient maxpayne.exe). Detecte automatiquement via Steam.

.PARAMETER DossierTravail
  Dossier ou se trouvent (ou iront) les fichiers telecharges.

.PARAMETER Simulation
  Montre ce qui serait fait, sans rien modifier dans le jeu.

.PARAMETER Oui
  Repond "oui" a toutes les confirmations.

.PARAMETER Voix
  Francaises : textes et voix en francais. Anglaises : voix d'origine, textes et sous-titres en francais.
  Sans ce parametre, la variante deja installee est gardee ; a la premiere installation, le script demande.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Installer-MaxPayne1.ps1 -Simulation
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Installer-MaxPayne1.ps1 -Voix Anglaises
#>
[CmdletBinding()]
param(
    [string]$DossierJeu,
    [string]$DossierTravail,
    [switch]$Simulation,
    [switch]$Oui,
    [ValidateSet('Francaises', 'Anglaises')]
    [string]$Voix
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # la barre de progression ralentit beaucoup Invoke-WebRequest sous PowerShell 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

# Traduction francaise (Nexus Mods, mod 24) : nom des deux variantes, dans l'archive en .mpm et installees en .ras.
$Variantes = [ordered]@{
    Francaises = 'MP1_Full_fr-FR'       # textes et voix en francais
    Anglaises  = 'MP1_TextOnly_fr-FR'   # voix d'origine, textes et sous-titres en francais
}

# Niveaux sains de la version Steam (SHA-1). Certaines copies Steam francaises ont des niveaux corrompus
# ("Invalid Data Read from R_memory File", voir PCGamingWiki). x_level1 : meme empreinte que celle de MulderLoad ;
# x_level2 et x_level3 : releves sur une installation ou le jeu a ete termine.
$NiveauxSains = [ordered]@{
    'x_level1.ras' = 'd7dc20d91930b67c84dad0fb18a5c712bd324330'
    'x_level2.ras' = 'e2b6733f0edb48f84200112da4faec14fa073525'
    'x_level3.ras' = '9d634245a75ce31e1e78147c0bb43060303db379'
}

# Steamless : version figee, empreinte relevee sur l'archive publiee (GitHub ne fournit pas d'empreinte pour elle).
$SteamlessUrl    = 'https://github.com/atom0s/Steamless/releases/download/v3.1.0.5/Steamless.v3.1.0.5.-.by.atom0s.zip'
$SteamlessSha256 = 'e3e2d22e098ff3fb359b2876aa2bed9596f0501e6ff588cbffae90a76d2dc4f5'

# ---------------------------------------------------------------------------
# Reglages voulus (modifie ici si tu changes d'avis)
# ---------------------------------------------------------------------------

# scripts\MaxPayne.WidescreenFix.ini
$IniWidescreen = [ordered]@{
    HudAspectRatioConstraint = 'Auto'
    FOVFactor                = '1.0'
    CutsceneBorders          = '3'
    SMAA                     = '0'
    VSync                    = '1'
    WriteSettingsToFile      = '1'
}

# scripts\dxwrapper.ini
$IniDxwrapper = [ordered]@{
    D3d8to9          = '1'
    LimitPerFrameFPS = '60'
}

# Documents\Max Payne Savegames\settings.ini (cree par le jeu apres le premier lancement)
$IniJeu = [ordered]@{
    'Antialiasing'         = '8'
    'Filtering Mode'       = '2'
    'Level Texture Detail' = '2'   # 2 = eleve ; revenir a 1 (moyen) en cas de plantage E_OUTOFMEMORY
}

# data\difficulty.txt : difficulte "Fugitive" uniquement (avant la section [nightmare])
$Difficulte = [ordered]@{
    HealthGainedFromPainkiller  = '50%'
    EnemyHealthMultiplier       = '0.8'
    AmmoFoundMultiplier         = '1.2'
    PlayerHealthMultiplier      = '1.5'
    HealthRegenerateMultiplier  = '3%'
    HealthGainedImmediately     = '4%'
}

$Bilan = New-Object System.Collections.Generic.List[string]
$JournalDemarre = $false

# ---------------------------------------------------------------------------
# Petites fonctions d'affichage et de confirmation
# ---------------------------------------------------------------------------

function Titre([string]$texte) {
    Write-Host ''
    Write-Host "=== $texte ===" -ForegroundColor Cyan
}

function Info([string]$texte)   { Write-Host $texte }
function Reussi([string]$texte) { Write-Host $texte -ForegroundColor Green }
function Avert([string]$texte)  { Write-Host $texte -ForegroundColor Yellow }

function Confirmer([string]$question) {
    if ($Oui) { return $true }
    $reponse = Read-Host "$question [o/N]"
    return ($reponse -match '^(o|oui|y|yes)$')
}

# ---------------------------------------------------------------------------
# Trouver le jeu
# ---------------------------------------------------------------------------

function Jeu-Valide([string]$dossier) {
    if (-not $dossier) { return $false }
    return (Test-Path -LiteralPath (Join-Path $dossier 'maxpayne.exe')) -and
           (Test-Path -LiteralPath (Join-Path $dossier 'x_data.ras'))
}

# Noms des fichiers de niveau absents ou dont l'empreinte differe de $NiveauxSains.
function Trouver-NiveauxAbimes([string]$dossier) {
    return @($NiveauxSains.Keys | Where-Object {
        $chemin = Join-Path $dossier $_
        -not (Test-Path -LiteralPath $chemin) -or
            (Get-FileHash -LiteralPath $chemin -Algorithm SHA1).Hash.ToLower() -ne $NiveauxSains[$_]
    })
}

function Trouver-JeuSteam {
    $racines = @()
    $cle = Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue
    if ($cle -and $cle.PSObject.Properties['SteamPath']) {
        $steam = $cle.SteamPath
        $racines += $steam
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($ligne in Get-Content -LiteralPath $vdf) {
                if ($ligne -match '"path"\s+"([^"]+)"') {
                    $racines += ($Matches[1] -replace '\\\\', '\')
                }
            }
        }
    }
    foreach ($racine in ($racines | Select-Object -Unique)) {
        $candidat = Join-Path $racine 'steamapps\common\Max Payne'
        if (Jeu-Valide $candidat) { return $candidat }
    }
    return $null
}

# ---------------------------------------------------------------------------
# Lecture et modification de l'executable (format PE)
# ---------------------------------------------------------------------------

function Lire-Pe([string]$chemin) {
    $flux = [IO.File]::Open($chemin, 'Open', 'Read', 'ReadWrite')
    try {
        $b = New-Object byte[] 4096
        [void]$flux.Read($b, 0, 4096)
    } finally { $flux.Dispose() }

    $pe = [BitConverter]::ToInt32($b, 0x3C)
    if ($pe -lt 64 -or $pe -gt 3000 -or [BitConverter]::ToUInt32($b, $pe) -ne 0x00004550) {
        throw "Ce n'est pas un executable Windows valide : $chemin"
    }
    $nbSections = [BitConverter]::ToUInt16($b, $pe + 6)
    $debut = $pe + 24 + [BitConverter]::ToUInt16($b, $pe + 20)
    if ($nbSections -gt 40 -or ($debut + 40 * $nbSections) -gt 4096) {
        throw "En-tete d'executable inattendu : $chemin"
    }
    $noms = @()
    for ($i = 0; $i -lt $nbSections; $i++) {
        $noms += [Text.Encoding]::ASCII.GetString($b, $debut + 40 * $i, 8).TrimEnd([char]0)
    }
    $caracteristiques = [BitConverter]::ToUInt16($b, $pe + 22)
    return [pscustomobject]@{
        Offset = $pe
        Laa    = (($caracteristiques -band 0x20) -ne 0)
        Bind   = ($noms -contains '.bind')
    }
}

function Activer-Laa([string]$chemin) {
    $info = Lire-Pe $chemin
    $flux = [IO.File]::Open($chemin, 'Open', 'ReadWrite', 'None')
    try {
        $flux.Position = $info.Offset + 22
        $octets = New-Object byte[] 2
        [void]$flux.Read($octets, 0, 2)
        $valeur = [uint16]([BitConverter]::ToUInt16($octets, 0) -bor 0x20)
        $flux.Position = $info.Offset + 22
        $flux.Write([BitConverter]::GetBytes($valeur), 0, 2)
    } finally { $flux.Dispose() }
}

# ---------------------------------------------------------------------------
# Fichiers : sauvegarde, extraction, telechargement
# ---------------------------------------------------------------------------

# Copie le fichier a cote de lui, une seule fois (ne remplace jamais une sauvegarde existante).
function Sauvegarder([string]$chemin, [string]$suffixe = '.bak_avant_script') {
    $copie = $chemin + $suffixe
    if ((Test-Path -LiteralPath $chemin) -and -not (Test-Path -LiteralPath $copie)) {
        Copy-Item -LiteralPath $chemin -Destination $copie
        Info "  Sauvegarde : $copie"
    }
}

# Extraction d'un .zip, en refusant tout chemin qui sortirait du dossier de destination.
# Avec $sauvegardes : chaque fichier existant qui va etre remplace y est d'abord copie (une seule fois).
function Extraire-Zip([string]$zip, [string]$destination, [string]$sauvegardes) {
    $base = [IO.Path]::GetFullPath($destination).TrimEnd('\') + '\'
    $archive = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $entrees = @($archive.Entries)
        foreach ($entree in $entrees) {
            $cible = [IO.Path]::GetFullPath((Join-Path $base $entree.FullName))
            if (-not $cible.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) {
                throw "Chemin suspect dans l'archive : $($entree.FullName)"
            }
        }
        foreach ($entree in $entrees) {
            $cible = [IO.Path]::GetFullPath((Join-Path $base $entree.FullName))
            if ($entree.FullName.EndsWith('/')) {
                New-Item -ItemType Directory -Force -Path $cible | Out-Null
                continue
            }
            if ($sauvegardes -and (Test-Path -LiteralPath $cible)) {
                $copie = Join-Path $sauvegardes $cible.Substring($base.Length)
                if (-not (Test-Path -LiteralPath $copie)) {
                    New-Item -ItemType Directory -Force -Path (Split-Path $copie) | Out-Null
                    Copy-Item -LiteralPath $cible -Destination $copie
                    Info "  Sauvegarde : $copie"
                }
            }
            New-Item -ItemType Directory -Force -Path (Split-Path $cible) | Out-Null
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entree, $cible, $true)
        }
    } finally { $archive.Dispose() }
}

function Trouver-7zip {
    $commande = Get-Command '7z.exe' -ErrorAction SilentlyContinue
    if ($commande) { return $commande.Source }
    foreach ($dossier in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($dossier) {
            $chemin = Join-Path $dossier '7-Zip\7z.exe'
            if (Test-Path -LiteralPath $chemin) { return $chemin }
        }
    }
    return $null
}

# Extrait un seul fichier (cherche dans tous les sous-dossiers de l'archive) vers le dossier de travail.
function Extraire-Fichier([string]$sevenZip, [string]$archive, [string]$nom) {
    $temp = Join-Path $DossierTravail 'extraction_tmp'
    Remove-Item -LiteralPath (Join-Path $temp $nom) -Force -ErrorAction SilentlyContinue
    & $sevenZip e $archive "-o$temp" $nom -r -y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "7-Zip a echoue sur $archive (code $LASTEXITCODE)." }
    $chemin = Join-Path $temp $nom
    if (-not (Test-Path -LiteralPath $chemin)) { throw "$nom est absent de l'archive $archive." }
    return $chemin
}

# Premier fichier du dossier de travail dont le nom correspond, hors telechargements en cours.
function Chercher-Fichier([string]$motif) {
    return Get-ChildItem -LiteralPath $DossierTravail -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like $motif -and $_.Extension -notin '.part', '.crdownload', '.tmp' } |
        Select-Object -First 1
}

$EntetesWeb = @{ 'User-Agent' = 'installateur-maxpayne1' }

# Telecharge une adresse GitHub et refuse le fichier si son SHA-256 differe de celui attendu.
function Telecharger([string]$url, [string]$destination, [string]$sha256) {
    if (-not $url.StartsWith('https://github.com/')) { throw "Adresse de telechargement inattendue : $url" }
    $partiel = $destination + '.part'
    Info "  Telechargement : $url"
    Invoke-WebRequest -Uri $url -Headers $EntetesWeb -OutFile $partiel -UseBasicParsing
    $empreinte = (Get-FileHash -LiteralPath $partiel -Algorithm SHA256).Hash.ToLower()
    if ($empreinte -ne $sha256) {
        Remove-Item -LiteralPath $partiel -Force
        throw "Empreinte SHA-256 inattendue ($empreinte au lieu de $sha256) : telechargement refuse."
    }
    Reussi "  Empreinte SHA-256 conforme : $empreinte"
    Move-Item -LiteralPath $partiel -Destination $destination -Force
}

# Le Widescreen Fix est publie sous le tag "mp1" ; GitHub fournit son empreinte (champ digest).
function Telecharger-Widescreen([string]$destination) {
    $publication = Invoke-RestMethod -Uri 'https://api.github.com/repos/ThirteenAG/WidescreenFixesPack/releases/tags/mp1' -Headers $EntetesWeb
    $fichier = @($publication.assets | Where-Object { $_.name -eq 'MaxPayne.WidescreenFix.zip' }) | Select-Object -First 1
    if (-not $fichier) { throw 'MaxPayne.WidescreenFix.zip est introuvable dans la publication GitHub "mp1".' }
    if (-not ($fichier.PSObject.Properties['digest'] -and $fichier.digest -like 'sha256:*')) {
        throw 'GitHub ne publie pas d''empreinte pour le Widescreen Fix : telechargement refuse.'
    }
    Telecharger $fichier.browser_download_url $destination $fichier.digest.Substring(7)
}

# ---------------------------------------------------------------------------
# Fichiers de reglages (.ini et difficulty.txt)
# ---------------------------------------------------------------------------

$Latin1 = [Text.Encoding]::GetEncoding(28591)   # conserve les octets tels quels

function Motif-Ini([string]$cle) {
    return '(?m)^([ \t]*' + [regex]::Escape($cle) + '[ \t]*=[ \t]*)([^\r\n/;]*?)([ \t]*(?://|;)[^\r\n]*)?(?=\r?$)'
}

function Motif-Difficulte([string]$cle) {
    return '(?m)^([ \t]*' + [regex]::Escape($cle) + '[ \t]*=[ \t]*)([^;\r\n]+)(;[^\r\n]*)(?=\r?$)'
}

function Lire-Valeurs([string]$texte, [string]$motif) {
    $resultat = @()
    foreach ($m in [regex]::Matches($texte, $motif)) { $resultat += $m.Groups[2].Value.Trim() }
    return $resultat
}

function Remplacer-Valeur([string]$texte, [string]$motif, [string]$valeur, [bool]$toutes) {
    $bloc = { param($m) $m.Groups[1].Value + $valeur + $m.Groups[3].Value }.GetNewClosure()
    $evaluateur = [Text.RegularExpressions.MatchEvaluator]$bloc
    $regex = New-Object Text.RegularExpressions.Regex($motif)
    if ($toutes) { return $regex.Replace($texte, $evaluateur) }
    return $regex.Replace($texte, $evaluateur, 1)
}

# Compare un fichier .ini aux valeurs voulues. Retourne la liste des differences.
function Comparer-Ini([string]$chemin, $voulu) {
    $texte = [IO.File]::ReadAllText($chemin, $Latin1)
    $diffs = @()
    foreach ($cle in $voulu.Keys) {
        $actuelles = @(Lire-Valeurs $texte (Motif-Ini $cle))
        if ($actuelles.Count -eq 0) {
            Avert "  Reglage absent du fichier (ignore) : $cle"
        } elseif ($actuelles[0] -ne $voulu[$cle]) {
            $diffs += [pscustomobject]@{ Reglage = $cle; Actuel = $actuelles[0]; Voulu = $voulu[$cle] }
        }
    }
    return $diffs
}

function Appliquer-Ini([string]$chemin, $diffs) {
    Sauvegarder $chemin
    $texte = [IO.File]::ReadAllText($chemin, $Latin1)
    foreach ($d in $diffs) {
        $texte = Remplacer-Valeur $texte (Motif-Ini $d.Reglage) $d.Voulu $false
    }
    [IO.File]::WriteAllText($chemin, $texte, $Latin1)
}

# Compare la difficulte "Fugitive" (partie du fichier avant [nightmare]).
function Comparer-Difficulte([string]$chemin) {
    $texte = [IO.File]::ReadAllText($chemin, $Latin1)
    $limite = $texte.IndexOf('[nightmare]')
    if ($limite -lt 0) { throw 'difficulty.txt : section [nightmare] introuvable, fichier inattendu.' }
    $fugitive = $texte.Substring(0, $limite)
    $diffs = @()
    foreach ($cle in $Difficulte.Keys) {
        $actuelles = @(Lire-Valeurs $fugitive (Motif-Difficulte $cle))
        if ($actuelles.Count -eq 0) { throw "difficulty.txt : reglage introuvable ($cle)." }
        $differentes = @($actuelles | Where-Object { $_ -ne $Difficulte[$cle] })
        if ($differentes.Count -gt 0) {
            $diffs += [pscustomobject]@{ Reglage = $cle; Actuel = ($actuelles | Select-Object -Unique) -join ' / '; Voulu = $Difficulte[$cle] }
        }
    }
    return $diffs
}

function Appliquer-Difficulte([string]$chemin, $diffs) {
    Sauvegarder $chemin
    $texte = [IO.File]::ReadAllText($chemin, $Latin1)
    $limite = $texte.IndexOf('[nightmare]')
    $fugitive = $texte.Substring(0, $limite)
    $reste = $texte.Substring($limite)
    foreach ($d in $diffs) {
        $fugitive = Remplacer-Valeur $fugitive (Motif-Difficulte $d.Reglage) $d.Voulu $true
    }
    [IO.File]::WriteAllText($chemin, $fugitive + $reste, $Latin1)
}

# Affiche les differences, demande confirmation, applique.
function Verifier-Reglages([string]$nom, [string]$chemin, [scriptblock]$comparer, [scriptblock]$appliquer) {
    if (-not (Test-Path -LiteralPath $chemin)) {
        Avert "  $nom : fichier absent ($chemin)."
        $Bilan.Add("A FAIRE : $nom absent")
        return
    }
    $diffs = @(& $comparer $chemin)
    if ($diffs.Count -eq 0) {
        Reussi "  $nom : conforme."
        $Bilan.Add("OK : $nom conforme")
        return
    }
    Avert "  $nom : $($diffs.Count) difference(s)"
    $diffs | Format-Table Reglage, Actuel, Voulu -AutoSize | Out-String | Write-Host
    if ($Simulation) { Info '  [simulation] rien n''est modifie.'; $Bilan.Add("SIMULATION : $nom a corriger"); return }
    if (Confirmer "  Appliquer tes reglages dans $nom ?") {
        & $appliquer $chemin $diffs
        Reussi "  $nom : corrige."
        $Bilan.Add("OK : $nom corrige")
    } else {
        $Bilan.Add("IGNORE : $nom (differences laissees)")
    }
}

# ---------------------------------------------------------------------------
# Programme principal
# ---------------------------------------------------------------------------

function Principal {
    Write-Host ''
    Write-Host '  Max Payne 1 : installation et configuration' -ForegroundColor White
    if ($Simulation) { Avert '  MODE SIMULATION : rien ne sera modifie dans le jeu, rien ne sera telecharge.' }

    # --- Etape 1 : le jeu ---------------------------------------------------
    Titre 'Etape 1 : le jeu'
    $script:DossierJeu = $DossierJeu
    if (-not $script:DossierJeu) { $script:DossierJeu = Trouver-JeuSteam }
    if ($script:DossierJeu) {
        Reussi "Jeu trouve : $($script:DossierJeu)"
        if (-not (Confirmer 'Utiliser ce dossier ?')) { $script:DossierJeu = $null }
    }
    while (-not (Jeu-Valide $script:DossierJeu)) {
        $saisie = (Read-Host 'Chemin du dossier de Max Payne (celui qui contient maxpayne.exe), ou q pour quitter').Trim('"', ' ')
        if ($saisie -eq 'q') { throw 'Arret demande.' }
        $script:DossierJeu = $saisie
    }
    $jeu = $script:DossierJeu
    if (Get-Process -Name 'maxpayne' -ErrorAction SilentlyContinue) {
        throw 'Max Payne est en cours d''execution : ferme-le et relance le script.'
    }

    # --- Etape 2 : dossier de travail ---------------------------------------
    Titre 'Etape 2 : dossier de travail'
    if (-not $script:DossierTravail) {
        $defaut = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads\MaxPayne1-Mods'
        $saisie = ''
        if (-not $Oui) { $saisie = Read-Host "Dossier de travail pour les fichiers telecharges [$defaut]" }
        if ($saisie) { $script:DossierTravail = $saisie.Trim('"', ' ') } else { $script:DossierTravail = $defaut }
    }
    New-Item -ItemType Directory -Force -Path $script:DossierTravail | Out-Null
    $script:DossierTravail = (Resolve-Path -LiteralPath $script:DossierTravail).Path
    Info "Dossier de travail : $($script:DossierTravail)"
    try {
        Start-Transcript -Path (Join-Path $script:DossierTravail 'journal.txt') -Append | Out-Null
        $script:JournalDemarre = $true
    } catch { Avert 'Journal impossible a creer (ce n''est pas grave).' }

    # --- Etat actuel --------------------------------------------------------
    $exe = Join-Path $jeu 'maxpayne.exe'
    $data = Join-Path $jeu 'data'
    $pe = Lire-Pe $exe

    # Francais : une seule variante doit etre chargee. Sans -Voix, on garde celle qui est installee.
    $installees = @($Variantes.Keys | Where-Object { Test-Path -LiteralPath (Join-Path $jeu ($Variantes[$_] + '.ras')) })
    if (-not $script:Voix) {
        if ($installees.Count -eq 1) { $script:Voix = $installees[0] }
        elseif ($Oui) { $script:Voix = 'Francaises' }
        else {
            $reponse = Read-Host 'Voix : 1 = francaises, 2 = anglaises avec textes et sous-titres en francais [1]'
            if ($reponse -eq '2') { $script:Voix = 'Anglaises' } else { $script:Voix = 'Francaises' }
        }
    }
    Info "Voix : $($script:Voix)"

    $etat = [ordered]@{
        Widescreen = Test-Path -LiteralPath (Join-Path $jeu 'scripts\MaxPayne.WidescreenFix.asi')
        Textures   = Test-Path -LiteralPath (Join-Path $data 'database\levels')
        Francais   = ($installees.Count -eq 1 -and $installees[0] -eq $script:Voix)
        Executable = ($pe.Laa -and -not $pe.Bind)
        Difficulte = Test-Path -LiteralPath (Join-Path $data 'difficulty.txt')
    }
    Titre 'Etat actuel'
    foreach ($nom in $etat.Keys) {
        if ($etat[$nom]) { Reussi "  [deja fait] $nom" } else { Avert "  [a faire]   $nom" }
    }

    # Niveaux corrompus : on previent seulement, le script ne les remplace pas.
    $corrompus = @(Trouver-NiveauxAbimes $jeu)
    if ($corrompus.Count -eq 0) {
        Reussi '  [verifie]   Niveaux du jeu intacts'
    } else {
        Avert "  ATTENTION : fichiers de niveau abimes ou modifies : $($corrompus -join ', ')."
        Avert '  Le jeu risque de planter ("Invalid Data Read from R_memory File"). Essaie "Verifier l''integrite'
        Avert '  des fichiers" dans Steam, sinon vois https://www.pcgamingwiki.com/wiki/Max_Payne#Issues_fixed'
        $Bilan.Add("ATTENTION : fichiers de niveau abimes ou modifies ($($corrompus -join ', '))")
    }

    # --- Etape 3 : telechargements automatiques -----------------------------
    Titre 'Etape 3 : telechargements automatiques'
    $zipWidescreen = Join-Path $script:DossierTravail 'MaxPayne.WidescreenFix.zip'
    if ($etat.Widescreen) {
        Info '  Widescreen Fix : deja installe.'
    } elseif (Test-Path -LiteralPath $zipWidescreen) {
        Info '  Widescreen Fix : archive deja presente dans le dossier de travail.'
    } elseif ($Simulation) {
        Info '  [simulation] telechargement du Widescreen Fix (ThirteenAG, GitHub).'
    } elseif (Confirmer '  Telecharger le Widescreen Fix depuis GitHub (ThirteenAG) ?') {
        Telecharger-Widescreen $zipWidescreen
    }
    $zipSteamless = Join-Path $script:DossierTravail 'Steamless.v3.1.0.5.zip'
    $steamless = Join-Path $script:DossierTravail 'Steamless\Steamless.CLI.exe'
    if ($etat.Executable -or -not $pe.Bind) {
        Info '  Steamless : inutile (executable deja sans protection Steam).'
    } elseif (Test-Path -LiteralPath $steamless) {
        Info '  Steamless : deja present dans le dossier de travail.'
    } elseif ($Simulation) {
        Info '  [simulation] telechargement de Steamless 3.1.0.5 (atom0s, GitHub).'
    } elseif (Confirmer '  Telecharger Steamless 3.1.0.5 depuis GitHub (atom0s), pour l''executable 4 Go ?') {
        if (-not (Test-Path -LiteralPath $zipSteamless)) { Telecharger $SteamlessUrl $zipSteamless $SteamlessSha256 }
        Extraire-Zip $zipSteamless (Join-Path $script:DossierTravail 'Steamless')
    }

    # --- Etape 4 : fichiers a telecharger soi-meme --------------------------
    Titre 'Etape 4 : fichiers a telecharger toi-meme'
    $manuels = @()
    if (-not $etat.Textures) {
        $manuels += [pscustomobject]@{ Nom = 'Textures HD MP25 (archive)'; Motif = '*MP25*'; Lien = 'https://www.nexusmods.com/maxpayne/mods/45'; Fichier = $null }
    }
    if (-not $etat.Francais) {
        $manuels += [pscustomobject]@{ Nom = 'Traduction francaise (archive)'; Motif = '*French Localization*'; Lien = 'https://www.nexusmods.com/maxpayne/mods/24'; Fichier = $null }
    }
    if (-not $etat.Difficulte) {
        $manuels += [pscustomobject]@{ Nom = 'Mod de difficulte (archive)'; Motif = 'MPAdaptiveDifficultyRemover*'; Lien = 'https://www.moddb.com/downloads/mpadaptivedifficultyremover'; Fichier = $null }
    }
    if ($manuels.Count -eq 0) {
        Reussi '  Rien a telecharger.'
    }
    while ($manuels.Count -gt 0) {
        foreach ($m in $manuels) { $m.Fichier = Chercher-Fichier $m.Motif }
        $manquants = @($manuels | Where-Object { -not $_.Fichier })
        if ($manquants.Count -eq 0) { Reussi '  Tous les fichiers sont presents.'; break }
        Avert "  Mets ces fichiers dans : $($script:DossierTravail)"
        foreach ($m in $manquants) { Info "   - $($m.Nom) : $($m.Lien)" }
        Info '  (Nexus Mods demande un compte gratuit ; pour les gros fichiers, choisis "Standard download".)'
        if ($Oui) { break }
        $reponse = Read-Host '  Entree = verifier de nouveau, q = continuer sans ces fichiers'
        if ($reponse -eq 'q') { break }
    }
    function Fichier-Manuel([string]$motif) {
        $m = $manuels | Where-Object { $_.Motif -eq $motif } | Select-Object -First 1
        if ($m) { return $m.Fichier }
        return $null
    }

    # --- Etape 5 : verification des fichiers requis -------------------------
    Titre 'Etape 5 : verification des fichiers'
    if (-not $etat.Widescreen -and -not (Test-Path -LiteralPath $zipWidescreen)) {
        Avert '  Widescreen Fix : archive absente, cette etape sera sautee.'
    }
    foreach ($m in $manuels) {
        if ($m.Fichier) { Reussi "  Trouve : $($m.Fichier.FullName)" } else { Avert "  Manquant : $($m.Nom)" }
    }
    if ($Simulation) { Info '  [simulation] les installations ci-dessous sont seulement decrites.' }

    # --- Etape 6 : installations --------------------------------------------
    Titre 'Etape 6 : installation des mods'
    $sevenZip = Trouver-7zip
    $sauvegardes = Join-Path $jeu '_Backup_Originaux'

    # Widescreen Fix
    if ($etat.Widescreen) {
        $Bilan.Add('OK : Widescreen Fix deja installe')
    } elseif (Test-Path -LiteralPath $zipWidescreen) {
        if ($Simulation) { Info '  [simulation] extraction du Widescreen Fix dans le dossier du jeu.'; $Bilan.Add('SIMULATION : Widescreen Fix') }
        elseif (Confirmer '  Installer le Widescreen Fix dans le dossier du jeu ?') {
            Extraire-Zip $zipWidescreen $jeu $sauvegardes
            Reussi '  Widescreen Fix installe.'
            $Bilan.Add('OK : Widescreen Fix installe')
        } else { $Bilan.Add('IGNORE : Widescreen Fix') }
    } else { $Bilan.Add('A FAIRE : Widescreen Fix (archive absente)') }

    # Textures
    $archiveTextures = Fichier-Manuel '*MP25*'
    if ($etat.Textures) {
        $Bilan.Add('OK : textures HD deja installees')
    } elseif (-not $archiveTextures) {
        $Bilan.Add('A FAIRE : textures HD (archive absente)')
    } elseif (-not $sevenZip) {
        Avert '  Textures : 7-Zip est introuvable. Installe-le (https://www.7-zip.org) puis relance le script.'
        $Bilan.Add('A FAIRE : textures HD (7-Zip manquant)')
    } elseif ($Simulation) {
        Info '  [simulation] extraction des textures HD (dossier data de l''archive) dans le dossier du jeu (environ 4,5 Go).'
        $Bilan.Add('SIMULATION : textures HD')
    } elseif (Confirmer '  Extraire les textures HD dans le dossier du jeu (environ 4,5 Go) ?') {
        # L'archive commence par un dossier data\ : elle s'extrait dans le dossier du jeu.
        # Start-Process laisse 7-Zip ecrire directement dans la console : -bsp1 y affiche le pourcentage
        # d'avancement, -bso0 tait la liste des fichiers. Les guillemets protegent les espaces des chemins.
        Info '  Extraction en cours (quelques minutes) :'
        $arguments = @('x', "`"$($archiveTextures.FullName)`"", "`"-o$jeu`"", '-y', '-bso0', '-bsp1')
        $processus = Start-Process -FilePath $sevenZip -ArgumentList $arguments -NoNewWindow -Wait -PassThru
        if ($processus.ExitCode -ne 0) { throw "7-Zip a echoue (code $($processus.ExitCode))." }
        if (-not (Test-Path -LiteralPath (Join-Path $data 'database\levels'))) {
            throw "Textures extraites, mais data\database\levels est absent : regarde l'arborescence de l'archive dans $jeu."
        }
        Reussi '  Textures HD installees.'
        $Bilan.Add('OK : textures HD installees')
    } else { $Bilan.Add('IGNORE : textures HD') }

    # Francais : la variante choisie (.mpm dans l'archive) est installee sous le nom .ras pour que le jeu la
    # charge toujours, sans passer par le choix de mod du lanceur. L'autre variante est retiree ensuite :
    # l'archive en garde la copie.
    $archiveFrancais = Fichier-Manuel '*French Localization*'
    $nomFrancais = $Variantes[$script:Voix]
    if ($etat.Francais) {
        $Bilan.Add("OK : francais deja installe (voix $($script:Voix.ToLower()))")
    } elseif (-not $archiveFrancais) {
        $Bilan.Add('A FAIRE : francais (archive absente)')
    } elseif (-not $sevenZip) {
        Avert '  Francais : 7-Zip est introuvable. Installe-le (https://www.7-zip.org) puis relance le script.'
        $Bilan.Add('A FAIRE : francais (7-Zip manquant)')
    } elseif ($Simulation) {
        Info "  [simulation] installation de $nomFrancais.mpm sous le nom $nomFrancais.ras, retrait de l'autre variante."
        $Bilan.Add('SIMULATION : francais')
    } elseif (Confirmer "  Installer la traduction ($nomFrancais.ras, voix $($script:Voix.ToLower())) dans le dossier du jeu ?") {
        $source = Extraire-Fichier $sevenZip $archiveFrancais.FullName "$nomFrancais.mpm"
        Copy-Item -LiteralPath $source -Destination (Join-Path $jeu "$nomFrancais.ras") -Force
        foreach ($autre in $Variantes.Values | Where-Object { $_ -ne $nomFrancais }) {
            $chemin = Join-Path $jeu "$autre.ras"
            if (Test-Path -LiteralPath $chemin) { Remove-Item -LiteralPath $chemin; Info "  Retire : $autre.ras" }
        }
        Reussi '  Francais installe.'
        $Bilan.Add("OK : francais installe (voix $($script:Voix.ToLower()))")
    } else { $Bilan.Add('IGNORE : francais') }

    # Executable 4 Go : indispensable avec les textures HD (sinon plantage E_OUTOFMEMORY au chargement des niveaux)
    if ($etat.Executable) {
        $Bilan.Add('OK : executable sans protection Steam, patch 4 Go actif')
    } elseif ($pe.Bind -and -not (Test-Path -LiteralPath $steamless)) {
        Avert '  Executable : Steamless absent, etape sautee. Sans elle, les textures HD font planter le jeu.'
        $Bilan.Add('A FAIRE : executable 4 Go (Steamless absent)')
    } elseif ($Simulation) {
        Info '  [simulation] retrait de SteamStub sur une copie de maxpayne.exe (si present), puis patch 4 Go.'
        $Bilan.Add('SIMULATION : executable 4 Go')
    } else {
        if ($pe.Bind) {
            Avert '  Cette etape retire la protection Steam de TON exemplaire de maxpayne.exe (l''original est sauvegarde).'
            Avert '  Elle lance Steamless, un programme tiers (archive officielle, empreinte verifiee).'
        }
        if (Confirmer '  Installer l''executable 4 Go ?') {
            if ($pe.Bind) {
                New-Item -ItemType Directory -Force -Path $sauvegardes | Out-Null
                $copieOriginale = Join-Path $sauvegardes 'maxpayne.exe'
                if (-not (Test-Path -LiteralPath $copieOriginale)) { Copy-Item -LiteralPath $exe -Destination $copieOriginale }
            }
            $atelier = Join-Path $script:DossierTravail 'exe_a_deproteger'
            New-Item -ItemType Directory -Force -Path $atelier | Out-Null
            $resultat = Join-Path $atelier 'maxpayne.exe.unpacked.exe'
            Remove-Item -LiteralPath $resultat -Force -ErrorAction SilentlyContinue
            if ($pe.Bind) {
                $copie = Join-Path $atelier 'maxpayne.exe'
                Copy-Item -LiteralPath $exe -Destination $copie -Force
                $sortie = & $steamless $copie 2>&1 | Out-String
                if (-not (Test-Path -LiteralPath $resultat)) {
                    Write-Host $sortie
                    throw 'Steamless n''a pas produit de fichier : executable du jeu inchange.'
                }
                if ((Lire-Pe $resultat).Bind) { throw 'La protection est toujours presente apres Steamless : executable du jeu inchange.' }
            } else {
                Copy-Item -LiteralPath $exe -Destination $resultat -Force
            }
            Activer-Laa $resultat
            $verif = Lire-Pe $resultat
            if (-not $verif.Laa -or $verif.Bind) { throw 'Verification du nouvel executable echouee : executable du jeu inchange.' }
            Copy-Item -LiteralPath $resultat -Destination $exe -Force
            Reussi '  Executable installe (sans protection Steam, patch 4 Go actif).'
            $Bilan.Add('OK : executable 4 Go installe')
        } else { $Bilan.Add('IGNORE : executable 4 Go') }
    }

    # Difficulte (installation du fichier du mod ; les valeurs sont reglees a l'etape 7)
    $archiveDifficulte = Fichier-Manuel 'MPAdaptiveDifficultyRemover*'
    if ($etat.Difficulte) {
        $Bilan.Add('OK : fichier de difficulte deja present')
    } elseif (-not $archiveDifficulte) {
        $Bilan.Add('A FAIRE : difficulte (archive absente)')
    } elseif (-not $sevenZip) {
        Avert '  Difficulte : 7-Zip est introuvable. Installe-le (https://www.7-zip.org) puis relance le script.'
        $Bilan.Add('A FAIRE : difficulte (7-Zip manquant)')
    } elseif ($Simulation) {
        Info '  [simulation] installation de difficulty.txt dans le dossier data.'
        $Bilan.Add('SIMULATION : difficulte')
    } elseif (Confirmer '  Installer difficulty.txt (mod de difficulte) dans le dossier data ?') {
        $source = Extraire-Fichier $sevenZip $archiveDifficulte.FullName 'difficulty.txt'
        $contenu = [IO.File]::ReadAllText($source, $Latin1)
        if ((Get-Item -LiteralPath $source).Length -gt 200KB -or $contenu -notmatch '\[difficulty\]') {
            throw 'difficulty.txt a un contenu inattendu : installation refusee.'
        }
        New-Item -ItemType Directory -Force -Path $data | Out-Null
        Copy-Item -LiteralPath $source -Destination (Join-Path $data 'difficulty.txt')
        Copy-Item -LiteralPath $source -Destination (Join-Path $data 'difficulty.txt.bak_mod_original')
        Reussi '  Difficulte installee.'
        $Bilan.Add('OK : difficulte installee')
    } else { $Bilan.Add('IGNORE : difficulte') }

    # --- Etape 7 : configuration --------------------------------------------
    Titre 'Etape 7 : configuration (verification et correction)'
    $documents = [Environment]::GetFolderPath('MyDocuments')
    $reglagesJeu = Join-Path $documents 'Max Payne Savegames\settings.ini'

    Verifier-Reglages 'MaxPayne.WidescreenFix.ini' (Join-Path $jeu 'scripts\MaxPayne.WidescreenFix.ini') `
        { param($c) Comparer-Ini $c $IniWidescreen } { param($c, $d) Appliquer-Ini $c $d }
    Verifier-Reglages 'dxwrapper.ini' (Join-Path $jeu 'scripts\dxwrapper.ini') `
        { param($c) Comparer-Ini $c $IniDxwrapper } { param($c, $d) Appliquer-Ini $c $d }
    Verifier-Reglages 'difficulty.txt (Fugitive)' (Join-Path $data 'difficulty.txt') `
        { param($c) Comparer-Difficulte $c } { param($c, $d) Appliquer-Difficulte $c $d }
    if (Test-Path -LiteralPath $reglagesJeu) {
        Verifier-Reglages 'settings.ini du jeu' $reglagesJeu `
            { param($c) Comparer-Ini $c $IniJeu } { param($c, $d) Appliquer-Ini $c $d }
    } else {
        Avert '  settings.ini du jeu : pas encore cree. Lance le jeu une fois, ferme-le, puis relance ce script.'
        $Bilan.Add('A FAIRE : settings.ini (lancer le jeu une fois)')
    }
    Info '  Resolution : le lanceur du jeu plafonne a 1920x1080 (le 2K n''est pas accepte).'
}

# ---------------------------------------------------------------------------
# Lancement, bilan, attente avant fermeture
# ---------------------------------------------------------------------------

$CodeSortie = 0
try {
    $script:DossierTravail = $DossierTravail
    Principal
    Titre 'Termine'
    foreach ($ligne in $Bilan) {
        if ($ligne -like 'OK*') { Reussi "  $ligne" } else { Avert "  $ligne" }
    }
    Write-Host ''
    Info 'Tu peux relancer ce script a tout moment pour verifier la configuration.'
} catch {
    Write-Host ''
    Write-Host "ERREUR : $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Rien d''autre n''a ete modifie apres cette erreur. Les sauvegardes sont a cote des fichiers modifies, ou dans _Backup_Originaux.'
    $CodeSortie = 1
} finally {
    if ($script:JournalDemarre) { try { Stop-Transcript | Out-Null } catch { } }
    Write-Host ''
    if (-not $Oui) { [void](Read-Host 'Appuie sur Entree pour fermer') }
}
exit $CodeSortie
