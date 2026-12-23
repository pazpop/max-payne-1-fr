Méthode commune : `../methode/METHODE.md`. Ce fichier ne contient que les divergences et ce qui est propre au projet.

Type : guide d'installation de mods et script PowerShell, dépôt public. Aucun fichier de type ne s'applique. Statut : POC.

- Quoi : le guide Max Payne 1 (Steam) en français, deux fois : `README.md` pour GitHub, `guide-steam.txt` pour Steam
  (à coller section par section). Une correction se reporte dans les deux.
- Public : des joueurs venus de Steam, débutants en PowerShell. Pas de jargon sans explication.
- Script : PowerShell 5.1 (la cible est Windows), en ASCII pour être lu sans BOM. Noms de fonctions en français,
  on ignore l'avertissement « verbe non approuvé ». Mode `-Simulation` obligatoire.
- Tests : `tests/essai-fonctions.ps1`. Il leur faut les archives du Widescreen Fix et de Steamless dans
  `Téléchargements\MaxPayne1-Mods`, et un accès à GitHub.
- Aucun fichier du jeu ni des mods : des liens vers les pages des auteurs. Ce que le script télécharge vient de GitHub,
  avec une empreinte SHA-256 vérifiée.
- Images : `images/` est dessiné par `images/fabriquer.py`, sans image du jeu (crédits : `images/CREDITS.md`).
  Les captures officielles pour Steam vont dans `images-steam/`, ignoré par Git.
