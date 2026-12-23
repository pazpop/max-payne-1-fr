"""Dessine les illustrations du guide (en SVG, en memoire), puis les enregistre en PNG avec Microsoft Edge sans fenetre.

Lancer depuis la racine du depot :  python images/fabriquer.py
Aucune image du jeu : tout est dessine ici (formes et texte), voir images/CREDITS.md.
"""
import pathlib
import random
import subprocess
import tempfile

DOSSIER = pathlib.Path(__file__).resolve().parent
EDGE = pathlib.Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe")

NUIT = "#0b1220"
BLEU = "#1c2b45"
GLACE = "#cfe0f5"
ROUGE = "#c8102e"
GRIS = "#8a9bb3"
TITRE = "Georgia, 'Times New Roman', serif"
TEXTE = "'Segoe UI', Arial, sans-serif"
CHIFFRES = "Bahnschrift, 'Segoe UI', Arial, sans-serif"   # Georgia a des chiffres bas de casse


def fond(largeur, hauteur, graine, flocons=140, ville=True):
    """Ciel de nuit en degrade, silhouettes d'immeubles et neige (positions fixes grace a la graine)."""
    alea = random.Random(graine)
    morceaux = [
        f'<defs><linearGradient id="ciel" x1="0" y1="0" x2="0" y2="1">'
        f'<stop offset="0" stop-color="{NUIT}"/><stop offset="1" stop-color="{BLEU}"/></linearGradient></defs>',
        f'<rect width="{largeur}" height="{hauteur}" fill="url(#ciel)"/>',
    ]
    if ville:
        x = 0
        while x < largeur:
            l = alea.randint(40, 110)
            h = alea.randint(int(hauteur * 0.15), int(hauteur * 0.45))
            morceaux.append(f'<rect x="{x}" y="{hauteur - h}" width="{l}" height="{h}" fill="#070c16"/>')
            for _ in range(alea.randint(0, 4)):
                fx = x + alea.randint(6, max(7, l - 12))
                fy = hauteur - h + alea.randint(8, max(9, h - 14))
                morceaux.append(f'<rect x="{fx}" y="{fy}" width="5" height="7" fill="#d9a441" opacity="0.55"/>')
            x += l + alea.randint(2, 10)
    for _ in range(flocons):
        cx, cy = alea.uniform(0, largeur), alea.uniform(0, hauteur)
        r = alea.choice([0.8, 1.2, 1.6, 2.2])
        morceaux.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r}" fill="#ffffff" opacity="{alea.uniform(0.25, 0.8):.2f}"/>')
    return "".join(morceaux)


def svg(largeur, hauteur, contenu):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{largeur}" height="{hauteur}" '
            f'viewBox="0 0 {largeur} {hauteur}">{contenu}</svg>')


def banniere():
    l, h = 1280, 420
    pastilles = ["Écran large", "Textures HD", "Son 3D", "Français", "Sans plantage"]
    x, items = 0, []
    for mot in pastilles:
        largeur = 26 + 11 * len(mot)
        items.append((x, largeur, mot))
        x += largeur + 14
    depart = (l - (x - 14)) / 2
    p = "".join(
        f'<rect x="{depart + px}" y="300" width="{pl}" height="40" rx="20" fill="none" stroke="{GLACE}" stroke-opacity="0.6"/>'
        f'<text x="{depart + px + pl / 2}" y="326" font-family="{TEXTE}" font-size="18" fill="{GLACE}" text-anchor="middle">{mot}</text>'
        for px, pl, mot in items)
    contenu = (fond(l, h, 1)
               + f'<rect x="{l / 2 - 60}" y="92" width="120" height="4" fill="{ROUGE}"/>'
               + f'<text x="{l / 2}" y="200" font-family="{TITRE}" font-weight="bold" font-size="104" letter-spacing="14" '
                 f'fill="#ffffff" text-anchor="middle">MAX PAYNE</text>'
               + f'<text x="{l / 2}" y="252" font-family="{TEXTE}" font-size="26" letter-spacing="6" fill="{GLACE}" '
                 f'text-anchor="middle">VERSION STEAM · GUIDE EN FRANÇAIS</text>'
               + p)
    return "banniere", l, h, svg(l, h, contenu)


def vignette():
    """Vignette carree du guide Steam (Steam la veut carree, plus de 195 px de cote)."""
    l = h = 512
    contenu = (fond(l, h, 4, flocons=70)
               + f'<rect x="{l / 2 - 40}" y="150" width="80" height="4" fill="{ROUGE}"/>'
               + f'<text x="{l / 2}" y="230" font-family="{TITRE}" font-weight="bold" font-size="64" letter-spacing="6" '
                 f'fill="#ffffff" text-anchor="middle">MAX</text>'
               + f'<text x="{l / 2}" y="300" font-family="{TITRE}" font-weight="bold" font-size="64" letter-spacing="6" '
                 f'fill="#ffffff" text-anchor="middle">PAYNE</text>'
               + f'<text x="{l / 2}" y="350" font-family="{TEXTE}" font-size="22" letter-spacing="4" fill="{GLACE}" '
                 f'text-anchor="middle">GUIDE EN FRANÇAIS</text>')
    return "vignette", l, h, svg(l, h, contenu)


def etapes():
    l, h = 1280, 300
    noms = [("Sauvegarde", ""), ("Widescreen", "Fix"), ("Textures", "HD"), ("Traduction", "française"),
            ("Exécutable", "4 Go"), ("Réglages", ""), ("Difficulté", "(option)")]
    pas = l / len(noms)
    contenu = fond(l, h, 2, flocons=70, ville=False)
    contenu += (f'<text x="{l / 2}" y="54" font-family="{TITRE}" font-weight="bold" font-size="30" fill="#ffffff" '
                f'text-anchor="middle" letter-spacing="3">LES ÉTAPES, DANS L\'ORDRE</text>')
    for i, (a, b) in enumerate(noms):
        cx = pas * i + pas / 2
        if i < len(noms) - 1:
            contenu += (f'<line x1="{cx + 46}" y1="140" x2="{cx + pas - 46}" y2="140" stroke="{GRIS}" stroke-width="2" '
                        f'stroke-dasharray="6 6"/>')
        couleur = ROUGE if a == "Exécutable" else GLACE
        contenu += (f'<circle cx="{cx}" cy="140" r="38" fill="{NUIT}" stroke="{couleur}" stroke-width="3"/>'
                    f'<text x="{cx}" y="152" font-family="{CHIFFRES}" font-weight="bold" font-size="34" fill="#ffffff" '
                    f'text-anchor="middle">{i + 1}</text>'
                    f'<text x="{cx}" y="218" font-family="{TEXTE}" font-size="21" fill="#ffffff" text-anchor="middle">{a}</text>'
                    f'<text x="{cx}" y="246" font-family="{TEXTE}" font-size="19" fill="{GRIS}" text-anchor="middle">{b}</text>')
    return "etapes", l, h, svg(l, h, contenu)


def dossier():
    l, h = 1280, 560
    lignes = [
        (0, "Max Payne\\", "le dossier du jeu", GLACE),
        (1, "maxpayne.exe", "sans protection Steam, 4 Go de mémoire", ROUGE),
        (1, "MP1_Full_fr-FR.ras", "la traduction (ou MP1_TextOnly_fr-FR.ras)", GLACE),
        (1, "scripts\\", "Widescreen Fix et ses réglages (.ini)", GLACE),
        (1, "data\\", "textures HD, et difficulty.txt", GLACE),
        (1, "dsound.dll, dsoal-aldrv.dll", "le son 3D (DSOAL)", GLACE),
        (1, "_Backup_Originaux\\", "tes fichiers d'origine, pour revenir en arrière", GRIS),
    ]
    contenu = fond(l, h, 3, flocons=60, ville=False)
    contenu += (f'<text x="80" y="80" font-family="{TITRE}" font-weight="bold" font-size="32" fill="#ffffff" '
                f'letter-spacing="3">APRÈS L\'INSTALLATION</text>'
                f'<rect x="80" y="98" width="90" height="4" fill="{ROUGE}"/>')
    y = 170
    for niveau, nom, note, couleur in lignes:
        x = 100 + niveau * 50
        if niveau:
            contenu += (f'<path d="M {x - 30} {y - 38} V {y - 8} H {x - 10}" fill="none" stroke="{GRIS}" stroke-width="2"/>')
        contenu += (f'<rect x="{x}" y="{y - 22}" width="14" height="16" rx="2" fill="{couleur}" opacity="0.9"/>'
                    f'<text x="{x + 26}" y="{y - 8}" font-family="Consolas, monospace" font-size="24" fill="#ffffff">{nom}</text>'
                    f'<text x="{x + 26 + 14 * len(nom) + 30}" y="{y - 8}" font-family="{TEXTE}" font-size="20" '
                    f'fill="{GRIS}">{note}</text>')
        y += 54
    return "dossier", l, h, svg(l, h, contenu)


def entetes():
    """Un en-tete par section du guide Steam (meme ordre que guide-steam.txt)."""
    titres = ["Introduction", "Préparation", "Méthode rapide : le script", "La sauvegarde", "L'écran large",
              "Les textures HD", "Le jeu en français", "L'exécutable 4 Go", "Réglages et difficulté",
              "Dépannage", "Liens et crédits"]
    l, h = 1280, 200
    resultat = []
    for i, titre in enumerate(titres, start=1):
        # Pas de numero : les sections du guide et ses etapes ne se numerotent pas pareil.
        contenu = (fond(l, h, 10 + i, flocons=80)
                   + f'<rect x="70" y="70" width="6" height="70" fill="{ROUGE}"/>'
                   + f'<text x="100" y="124" font-family="{TITRE}" font-weight="bold" font-size="48" fill="#ffffff" '
                     f'letter-spacing="2">{titre.upper().replace("4 GO", '<tspan font-family="' + CHIFFRES + '">4</tspan> GO')}</text>')
        resultat.append((f"section-{i:02d}", l, h, svg(l, h, contenu)))
    return resultat


def convertir(nom, largeur, hauteur, code_svg):
    page = f'<html><head><meta charset="utf-8"></head><body style="margin:0;background:{NUIT}">{code_svg}</body></html>'
    with tempfile.TemporaryDirectory() as temp:
        html = pathlib.Path(temp) / "page.html"
        html.write_text(page, encoding="utf-8")
        png = DOSSIER / f"{nom}.png"
        subprocess.run([str(EDGE), "--headless", "--disable-gpu", "--hide-scrollbars",
                        f"--user-data-dir={temp}\\profil", f"--window-size={largeur},{hauteur}",
                        f"--screenshot={png}", html.as_uri()], check=True, capture_output=True, timeout=60)
    print(f"OK {nom}.png")


if __name__ == "__main__":
    for image in [banniere(), vignette(), etapes(), dossier(), *entetes()]:
        convertir(*image)
