# Sculta (Sculpta) — binaires locaux

Moteur de modélisation 3D headless en Rust conçu pour les agents IA, installé ici
pour toutes les générations 3D du projet (voir `sculpta/README.md` à la racine).

- Dépôt : https://github.com/wrong-nebula/sculta (nom d'origine « Forma », renommé
  « Sculta » ; l'utilisateur l'appelle « Sculpta »).
- Version installée : **0.4.7** (release Windows x86_64, 14/12/2026).
- Fichiers : `sculta.exe` (CLI), `sculta-mcp.exe` (serveur MCP stdio, 4 outils),
  `LICENSE` (GPL-3.0-or-later, à conserver avec les binaires),
  `sculta-windows-x86_64.sha256` (empreintes SHA-256 de la release).
- Vérification : SHA-256 de `sculta-windows-x86_64.zip` =
  `e3219806d314595138a8cba5ab9cbee6c8dc3f2d212ceaa5bbff75808eb30eea`, conforme
  au fichier `.sha256` de la release avant extraction.

Mise à jour manuelle :

```bash
cd tools/sculpta
curl -fsSL -O https://github.com/wrong-nebula/sculta/releases/latest/download/sculta-windows-x86_64.zip
curl -fsSL -O https://github.com/wrong-nebula/sculta/releases/latest/download/sculta-windows-x86_64.sha256
sha256sum sculta-windows-x86_64.zip   # comparer à la ligne sculta-windows-x86_64.zip
unzip -o sculta-windows-x86_64.zip && rm sculta-windows-x86_64.zip
./sculta.exe --version
```

La skill agent officielle est copiée dans `.agents/skills/sculta/SKILL.md` ;
`sculta.exe spec` affiche la référence courte du langage Sculta-Pipe.
