# Hello Menu

Affiche **Hello World** dans le menu principal de *The Long Drive*, sous le titre
« The Long Drive » (en haut à droite), avec le même style orange (taille 30, contour sombre).

- Mod **GDScript pur** (aucun PCK) pour **TLD Vibe-Loader** : `mod.json` + `main.gd`.
- Le script s'accroche à l'autoload `Menu` du jeu (`opened`, `closed`, `page_changed`)
  et ajoute un simple `Label` dans le Control `Menu.layout` quand le menu principal est affiché.
- Le label est masqué dans les sous-pages (Réglages, etc.), en jeu, et quand le menu est fermé.
- Aucun fichier du jeu n'est modifié.
