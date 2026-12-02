# LegacyAirPlay 2

Application de diagnostic AirPlay 2 expérimentale pour iPhone 4S jailbreaké. Elle découvre les annonces Bonjour, puis envoie un signal ou un fichier audio local vers une enceinte choisie, directement sur le Wi-Fi. Le signal AirPlay 2 a été entendu sur une Sonos One depuis macOS. L’alpha.2 publiée se ferme au lancement sous iOS 6.1.3 et une nouvelle compilation a été préparée pour le 4S.

- [Page du paquet](https://rb7jx9kh85-prog.github.io/LegacyAirPlay2/)
- [Versions téléchargeables](https://github.com/rb7jx9kh85-prog/LegacyAirPlay2/releases)
- [Installation et désinstallation](docs/installation.md)
- [Résultats matériels](docs/compatibility.md)
- [Revue des sources et choix du protocole](docs/protocol.md)
- [Architecture](docs/architecture.md) et [tests](docs/testing.md)
- [Audit de l’environnement](docs/audit.md)

L’alpha est une application UIKit autonome. L’intégration à Musique, aux contrôles multimédias et au sélecteur AirPlay système reste à développer.

## Compilation

Sur le Mac, installez CMake, puis lancez `make test`. Mbed TLS est récupéré à un commit épinglé avec `make deps`.

Pour le paquet ARMv7, renseignez `IOS_SDK` avec le chemin d’un SDK iPhoneOS ARMv7 déjà accessible localement et, si nécessaire, `IOS_LD` avec celui de `ld-classic`. `DEVELOPER_DIR` permet de sélectionner une toolchain par commande. Lancez `make package`. L’archive apt est générée avec `./scripts/generate-repo.sh`. Un dossier `GNUPGHOME` local et `APT_SIGNING_KEY` permettent de signer l’index.

La première compilation utilisait Apple Clang 17, ld-classic 955.13, les en-têtes libc++ des CLT et les stubs iPhoneOS 9.3 déjà présents sur le Mac, avec une cible de déploiement 6.0. Le SDK propriétaire reste local. Le fichier [.gitignore](.gitignore) écarte aussi les clés de signature et les journaux de test.
