# Changelog

## 0.1.0-alpha.3

- Adapte la liaison des symboles C++ lorsque le SDK iPhoneOS 9.3 sert à cibler iOS 6.
- Journalise localement le lancement et l’état du test de tonalité, sans identifiant d’enceinte ni données d’association.
- Démarrage et signal audible validés sur iPhone 4S sous iOS 6.1.3, avec une Sonos One.

## 0.1.0-alpha.2

- Corrige l’import des classes Bonjour. Le chargement échoue ensuite sur un import de libc++abi sous iOS 6.1.3.
- La source GitHub Pages faisait apparaître le paquet dans Cydia sur le 4S de test.

## 0.1.0-alpha.1

- Découverte Bonjour AirPlay et RAOP, corrélation des annonces, sélection de l’enceinte.
- Émetteur AirPlay 2 temps réel et ALAC 44,1 kHz stéréo chiffré.
- Mode transitoire et association HAP par code, avec vérification du récepteur et stockage local au trousseau lorsqu’un code est nécessaire.
- Signal limité à cinq secondes, lecture de fichiers locaux via AudioToolbox, annulation et état de la session.
- Application UIKit ARMv7 autonome pour iOS 6, paquets Debian gzip et index APT.
