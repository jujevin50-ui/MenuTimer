# MenuTimer

Un petit minuteur gratuit pour macOS. Le temps restant reste visible dans la barre des menus, en haut à droite.

## Besoin

- macOS 13 Ventura ou plus récent
- Xcode Command Line Tools (`xcode-select --install`)

## Lancer depuis les sources

Dans Terminal, depuis ce dossier :

```sh
swift run
```

L’icône du minuteur apparaît dans la barre des menus. Saisis une durée en minutes, puis démarre le compte à rebours. La fin est signalée par un bip et une notification macOS.

## Créer une application installable

```sh
swift build -c release
mkdir -p MenuTimer.app/Contents/MacOS
cp .build/release/MenuTimer MenuTimer.app/Contents/MacOS/MenuTimer
cat > MenuTimer.app/Contents/Info.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MenuTimer</string>
<key>CFBundleIdentifier</key><string>fr.codex.menutimer</string>
<key>CFBundleName</key><string>MenuTimer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
```

Tu peux ensuite déplacer `MenuTimer.app` dans `/Applications`. Pour une diffusion publique sans avertissement Gatekeeper, il faut signer et notariser l’app avec un compte développeur Apple.

## GitHub

Crée un dépôt GitHub vide, puis depuis ce dossier :

```sh
git init
git add Package.swift Sources README.md .gitignore
git commit -m "Create MenuTimer macOS app"
git branch -M main
git remote add origin https://github.com/TON-NOM/MenuTimer.git
git push -u origin main
```
