Méthode commune : `../methode/METHODE.md`. Ce fichier ne contient que les divergences et ce qui est propre au projet.

Type : guide d'installation de mods (documentation) et script PowerShell, dépôt public. Aucun fichier de type ne s'applique. Statut : POC.

- Quoi : le guide Max Payne 1 (version Steam) en français : `README.md` (GitHub) et `guide-steam.txt` (le même guide
  au format des guides Steam, à coller section par section). Les deux décrivent le même état vérifié : une
  correction se reporte dans les deux.
- Public : des joueurs qui arrivent de Steam, débutants en PowerShell. Pas de jargon sans explication.
- Script : PowerShell 5.1, car c'est la cible (Windows, jeu Steam), pas le Bash de la méthode. Fichier en ASCII (sans
  accents), pour que PowerShell 5.1 le lise bien sans BOM. Noms de fonctions en français : on ignore l'avertissement
  « verbe non approuvé ». Mode `-Simulation` obligatoire.
- Tests : `tests/essai-fonctions.ps1`, dans le dépôt (choix du propriétaire). Ils demandent les archives du
  Widescreen Fix et de Steamless dans `Téléchargements\MaxPayne1-Mods`, et un accès à GitHub.
- Aucun fichier de mod ni du jeu dans le dépôt : seulement des liens vers les pages des auteurs. Un téléchargement
  automatique vient de GitHub, avec une empreinte SHA-256 vérifiée.
- Images : `images/` est dessiné par `images/fabriquer.py` (Python + Edge sans fenêtre), sans image du jeu ; crédits
  dans `images/CREDITS.md`. Les captures officielles pour le guide Steam vont dans `images-steam/`, ignoré par Git.
- Origine : ce guide vient du dépôt privé `jeux-pc-remaster-fr`, qui ne garde qu'un lien vers celui-ci.
