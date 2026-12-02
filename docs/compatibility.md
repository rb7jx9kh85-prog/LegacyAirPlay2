# Compatibilité expérimentale

| Matériel | Découverte | Authentification | Transport et écoute | Volume | Reconnexion | Multiroom |
| --- | --- | --- | --- | --- | --- | --- |
| Sonos One, émetteur Mac arm64 | Testée via Bonjour | HAP transitoire avec vérification SRP | ALAC temps réel chiffré, signal audible confirmé | NON TESTÉ | NON TESTÉ | NON IMPLÉMENTÉ |
| Sonos One, iPhone 4S iOS 6.1.3 | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON IMPLÉMENTÉ |
| Sonos Era, Five | Annonces Bonjour visibles depuis le Mac | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON IMPLÉMENTÉ |
| HomePod et HomePod mini | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON IMPLÉMENTÉ |
| Apple TV HD et 4K | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON IMPLÉMENTÉ |
| Téléviseurs et autres récepteurs | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON TESTÉ | NON IMPLÉMENTÉ |

**iPhone 4S (iPhone4,1), iOS 6.1.3 (10B329).** Le binaire est ARMv7 et la cible minimale du Mach-O est iOS 6.0. Les IPA de test ont été installées par USB. L’alpha.2 se ferme avant l’affichage de l’interface. Le paquet apparaissait dans Cydia. L’installation via Cydia et la transmission audio depuis l’iPhone restent à vérifier.
