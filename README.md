# Max Payne 1 en français, écran large et textures HD (version Steam)

![Max Payne, version Steam, guide en français](images/banniere.png)

Un guide et un script pour remettre à neuf Max Payne (2001) sur un PC récent : écran large, textures HD, son 3D, français, et sans plantage. J'ai terminé le jeu en entier avec cette installation (Windows 11, RTX 3080).

## Sommaire

- [Les mods](#les-mods)
- [Installer avec le script](#installer-avec-le-script)
- [Installer à la main](#installer-à-la-main)
- [Mes réglages](#mes-réglages)
- [La difficulté « Fugitive »](#la-difficulté--fugitive-)
- [Les problèmes que j'ai eus](#les-problèmes-que-jai-eus)
- [Revenir en arrière](#revenir-en-arrière)
- [Voir aussi](#voir-aussi)
- [À savoir](#à-savoir)

## Les mods

| Mod | À quoi il sert | Où le trouver |
|---|---|---|
| Widescreen Fix (ThirteenAG) | Écran large, champ de vision correct, 60 images/s, Direct3D 9, son 3D restauré (DSOAL) | [GitHub](https://github.com/ThirteenAG/WidescreenFixesPack/releases/tag/mp1), fichier `MaxPayne.WidescreenFix.zip` |
| MP25 Anniversary Remaster (andrew22) | Textures HD, environ 4,3 Go une fois extraites | [Nexus Mods, mod 45](https://www.nexusmods.com/maxpayne/mods/45) |
| French Localization (traductions officielles, reconditionnées pour Steam) | Textes, et voix si on le souhaite | [Nexus Mods, mod 24](https://www.nexusmods.com/maxpayne/mods/24) |
| Steamless (atom0s) | Retire la protection Steam de l'exécutable, pour pouvoir lui donner 4 Go de mémoire | [GitHub](https://github.com/atom0s/Steamless/releases), version 3.1.0.5 |
| Adaptive Difficulty Remover | Retire la difficulté adaptative | [ModDB](https://www.moddb.com/downloads/mpadaptivedifficultyremover) |

Il faut aussi [7-Zip](https://www.7-zip.org) pour extraire les textures. Nexus Mods demande un compte gratuit : clique sur **Manual**, puis sur **Slow download** (gratuit, juste plus lent).

## Installer avec le script

![Les étapes, dans l'ordre](images/etapes.png)

[`Installer-MaxPayne1.ps1`](Installer-MaxPayne1.ps1) fait toute l'installation et vérifie les réglages. On peut le relancer autant qu'on veut : il saute ce qui est déjà fait, et demande avant chaque modification.

1. Installe le jeu avec Steam, lance-le une fois jusqu'au menu, puis quitte.
2. Télécharge ce dépôt : bouton vert **Code** → **Download ZIP**, puis extrais-le où tu veux.
3. Télécharge les textures, la traduction et le mod de difficulté (liens ci-dessus) dans `Téléchargements\MaxPayne1-Mods`. Le script les y cherche.
4. Ouvre le dossier du dépôt extrait, fais un clic droit dans un espace vide → **Ouvrir dans le Terminal**.
5. D'abord un essai à blanc, qui montre ce que le script ferait sans rien toucher :

```powershell
powershell -ExecutionPolicy Bypass -File .\Installer-MaxPayne1.ps1 -Simulation
```

6. Puis l'installation, qui demande avant chaque étape :

```powershell
powershell -ExecutionPolicy Bypass -File .\Installer-MaxPayne1.ps1
```

Une commande à la fois : colle-la, appuie sur Entrée, et attends la fin avant la suivante.

Ce que fait le script :

- Il trouve le jeu tout seul et télécharge le Widescreen Fix et Steamless sur GitHub, en vérifiant leur empreinte.
- Il vérifie que les fichiers de niveau ne sont pas abîmés : certaines copies Steam françaises le sont, et le jeu plante alors avec « Invalid Data Read from R_memory File ». Il prévient seulement, sans rien remplacer.
- Les fichiers du jeu qu'il remplace sont copiés dans `_Backup_Originaux`, et chaque réglage modifié garde une copie `.bak_avant_script`.
- **Voix** : la première fois, il te demande si tu veux les voix françaises ou anglaises. Les textes et sous-titres sont en français dans les deux cas. Pour changer plus tard, relance-le avec `-Voix Francaises` ou `-Voix Anglaises`.
- `settings.ini` n'existe qu'après le premier lancement du jeu : lance-le une fois, ferme-le, puis relance le script.

`-ExecutionPolicy Bypass` ne vaut que pour cette commande, ton réglage Windows ne change pas. Taper juste `Installer-MaxPayne1.ps1` ne marche pas : PowerShell veut `.\` devant un script du dossier courant.

Les tests du script sont dans [`tests/essai-fonctions.ps1`](tests/essai-fonctions.ps1). Ils ne touchent pas au jeu, mais ont besoin des archives du Widescreen Fix et de Steamless dans `Téléchargements\MaxPayne1-Mods` (le script les y met) et d'un accès à GitHub.

## Installer à la main

1. Installe le jeu avec Steam, lance-le une fois, puis copie `maxpayne.exe` et les `.dll` dans un dossier `_Backup_Originaux`.
2. **Widescreen Fix** : extrais l'archive dans le dossier du jeu. Elle remplace `MSVCP60.DLL` ; Steam le restaure avec « Vérifier l'intégrité des fichiers ».
3. **Textures** : extrais l'archive (3,4 Go) **dans le dossier du jeu**, pas dans `data` : elle contient déjà le dossier `data`. Le jeu préfère les fichiers de `data` à ceux de ses archives `.ras`.
4. **Français** : l'archive contient deux fichiers `.mpm`. Copie `MP1_Full_fr-FR.mpm` (tout en français) ou `MP1_TextOnly_fr-FR.mpm` (voix anglaises) dans le dossier du jeu, en remplaçant `.mpm` par `.ras`. Comme ça, le jeu le charge toujours, sans passer par le choix de mod du lanceur. Un seul des deux, jamais les deux.
5. **Exécutable 4 Go** : passe `maxpayne.exe` dans Steamless (réglages par défaut), puis active le drapeau Large Address Aware : un seul octet dans l'en-tête, de 0x10f à 0x12f. Remplace `maxpayne.exe` par le résultat. Sans cette étape, les textures HD font planter le jeu. Elle retire la protection Steam : ne le fais que sur ta propre copie, et garde l'original.
6. **Réglages** : dans le lanceur du jeu, choisis 1920×1080 et l'anticrénelage (voir plus bas).
7. **Difficulté** (facultatif) : copie `difficulty.txt` dans `data`, puis règle-le (voir plus bas).

![Le dossier du jeu après l'installation](images/dossier.png)

## Mes réglages

- Dans le jeu (`Documents\Max Payne Savegames\settings.ini`) : anticrénelage 8, filtrage anisotrope, couleurs 32 bits, tous les détails en élevé, 1920×1080.
- `scripts\MaxPayne.WidescreenFix.ini` : `WriteSettingsToFile=1`, pour que le jeu range ses réglages dans `settings.ini` plutôt que dans le registre. SMAA reste à 0, il ne marche pas avec l'anticrénelage du jeu.
- `scripts\dxwrapper.ini` : Direct3D 9 activé et 60 images/s maximum, les valeurs par défaut.

Le Widescreen Fix a aussi des options que je n'ai pas changées, dans `scripts\MaxPayne.WidescreenFix.ini` : `ConsoleGamma = 1` donne une image plus contrastée, aux couleurs plus profondes, et F2 affiche les planches de BD en plein écran (`GraphicNovelMode`).

Je n'ai pas réussi à dépasser 1920×1080 : le lanceur s'arrête là, et si on écrit 2560×1440 dans `settings.ini`, le jeu le remplace par 1920×1080.

J'ai fini le jeu avec « Textures des niveaux » en moyen. Le script les met maintenant en élevé. Si le jeu plante avec « E_OUTOFMEMORY » au chargement d'un niveau, remets `1` à la ligne `Level Texture Detail` du script, puis relance-le.

## La difficulté « Fugitive »

Le Widescreen Fix corrige déjà le défaut de la difficulté adaptative : elle redescend de nouveau au lieu de rester bloquée au plus dur. Le mod, lui, la retire complètement, pour une difficulté fixe. Mais ses valeurs rendaient le jeu trop facile, alors je les ai durcies. Je n'ai touché qu'à « Fugitive », dans les trois blocs de `data\difficulty.txt` (minimum, défaut, maximum) :

| Valeur | Mod | Mon réglage |
|---|---|---|
| Vie des ennemis (`EnemyHealthMultiplier`) | ×0,3 | ×0,8 |
| Vie du joueur (`PlayerHealthMultiplier`) | ×2,9 | ×1,5 |
| Munitions trouvées (`AmmoFoundMultiplier`) | ×1,5 | ×1,2 |
| Soin des antalgiques (`HealthGainedFromPainkiller`) | 100 % | 50 % |
| Régénération (`HealthRegenerateMultiplier`) | 6 % par seconde | 3 % par seconde |
| Soin immédiat (`HealthGainedImmediately`) | 8 % | 4 % |

La visée assistée, le bullet time, Hard-Boiled et Dead on Arrival ne changent pas. Pour ajuster, ce sont la régénération et les antalgiques qui comptent le plus ; les valeurs sont aussi en haut du script. Les valeurs du mod restent dans `difficulty.txt.bak_mod_original`, que le jeu ignore.

## Les problèmes que j'ai eus

- **« Application load error 3:0000065432 » au lancement** : le patch 4 Go appliqué sans retirer la protection Steam. L'exécutable Steam refuse d'être modifié tant qu'elle est là. Il faut passer par Steamless d'abord (étape 5).
- **« E_OUTOFMEMORY » au chargement d'un niveau** : le jeu est un programme 32 bits limité à 2 Go, et les textures HD des niveaux pèsent environ 3,9 Go. Baisser l'anticrénelage et les textures n'a pas suffi ; l'exécutable 4 Go a tout réglé.
- **Menus et écrans de chargement en 4:3** : seul le jeu passe en écran large. C'est normal.

## Revenir en arrière

- Exécutable et DLL : recopie le contenu de `_Backup_Originaux` dans le dossier du jeu, ou fais « Vérifier l'intégrité des fichiers » dans Steam.
- Difficulté d'origine : supprime `data\difficulty.txt`.

## Voir aussi

[Mulderland](https://www.mulderland.com/fr/games/max-payne) propose un installateur Max Payne qui va dans le même sens : écran large, son, textures HD, exécutable 4 Go, difficulté adaptative retirée. Il télécharge tout lui-même et se règle avec une fenêtre. En revanche, il ne propose le français qu'avec les voix anglaises, ne règle pas l'image du jeu et utilise un exécutable 4 Go déjà modifié par un tiers. Ce guide fabrique le sien à partir de ta propre copie.

## À savoir

- Ce dépôt ne contient aucun fichier du jeu ni des mods : seulement des liens vers les pages de leurs auteurs. Merci à eux.
- Je ne suis lié ni à Remedy, ni à Rockstar, ni aux auteurs des mods. Tout se fait sur ta propre copie, à tes risques.
- Guide et script écrits avec l'aide d'une IA (Claude), puis testés en vrai sur le jeu.
- Licence : [CC0 1.0](LICENSE), fais-en ce que tu veux. Les illustrations sont dessinées par un script du dépôt, sans image du jeu ([crédits](images/CREDITS.md)).
