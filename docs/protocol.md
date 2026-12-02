# Recherche sur les émetteurs AirPlay

Les commits ci-dessous sont ceux inspectés pour cette alpha. Les essais mentionnés par les projets d’origine appartiennent à leurs auteurs.

| Projet | Commit et activité observée | Rôle, modes et dépendances |
| --- | --- | --- |
| [airplay2-sender-cpp](https://github.com/akustikrausch/airplay2-sender-cpp/tree/e16f8f757b34c19888f47bb9f14673d3ea96fa3b) | 2026-11-29 · `e16f8f7` | Apache-2.0. Émetteur AP1 PCM et AP2 temps réel ALAC. `raop_sender.cpp` contient l’automate sans I/O et `raop_loop.cpp` les sockets. C++20, Mbed TLS, Ed25519 zlib. Audio buffered et multiroom synchronisé hors périmètre de la base retenue. |
| [OwnTone](https://github.com/owntone/owntone-server/tree/a1935cc7) | 2026-12-01 · `a1935cc` | GPL-2.0-or-later pour le code principal. Émetteur AP1 et AP2 et serveur multimédia. Le code `src/outputs/airplay.c` utilise le transport temps réel et la diffusion multiroom. Dépendances serveur dont libevent, SQLite, décodage FFmpeg et découverte selon la plateforme. |
| [pyatv](https://github.com/postlund/pyatv/tree/b277a4c) | 2026-06-19 · `b277a4c` | MIT. Client de pilotage et émetteur audio RAOP. La pile `pyatv/protocols/raop` comprend des protocoles AP1 et AP2 audio et émet des trames RTP, avec des modules séparés pour l’envoi de vidéos. Python et dépendances de chiffrement. Le code RAOP inspecté donne une référence d’interopérabilité pour un appareil à la fois. |
| [airplay2-receiver](https://github.com/openairplay/airplay2-receiver/tree/6c343d3679ddb561c61566985acaaf587d0a3bd3) | 2023-10-03 · `6c343d3` | Récepteur audio Python, modes temps réel et buffered côté réception. Aucun fichier de licence global au commit inspecté. Aucun code importé. |
| [airplay2-rs](https://github.com/noah-gabel/airplay2-rs/tree/04ae8a559fe6c4a303232ca3640ccd773d9c37aa) | 2026-09-29 · `04ae8a5` | GPL-2.0. Émetteur Rust AP1 et AP2. PTP et multiroom testés selon le projet. Le workspace comporte des crates séparées pour l’audio, la crypto et la session réseau. |
| [OpenAir](https://github.com/Antoinenz/OpenAir/tree/f874469faf8228f4620abc3cfd3fecc19907bb0a) | 2026-09-30 · `f874469` | GPL-3.0. Émetteur Rust temps réel ALAC et buffered AAC. Le projet a validé un groupe buffered avec synchronisation entre récepteurs. FDK-AAC pour le buffered. |

La [spécification AirPlay non officielle](https://openairplay.github.io/airplay-spec/) documente la découverte, les bits de capacités, RTSP, RTP et l’association HAP. La référence de portage et de distribution est la [documentation Theos 32 bits](https://theos.dev/docs/32-bit-deployment), la [documentation packaging](https://theos.dev/docs/packaging) et le [test iOS 6 d’OpenRevive](https://openrevive.org/guides/theos-ios6-apple-silicon.html).

## Transport retenu

Le moteur retenu fait l’association HAP, ouvre le contrôle RTSP chiffré, établit le canal événementiel puis négocie un flux RTP ALAC temps réel. Le canal événementiel est traité pendant l’envoi. Le paquet utilise des trames ALAC non compressées, ce qui réduit le travail d’encodage et augmente le débit par rapport à l’ALAC compressé. Le récepteur valide son association via SRP ou via une identité Ed25519 appairée suivant le mode annoncé et le succès de la négociation. L’application exige ces vérifications.

Le buffered utilise une entrée et une horloge côté récepteur avec une latence plus importante. Sur certaines implémentations il utilise AAC sur TCP et PTP pour aligner le temps entre enceintes. Le débit, la latence et les modes d’appairage testés par d’autres émetteurs varient avec le matériel et sont à vérifier pour chaque portage. Le multiroom exige une horloge partagée et des timelines audio cohérentes pour chaque récepteur.

L’app utilise les annonces `_airplay._tcp` pour identifier des capacités AirPlay 2. Une annonce RAOP peut compléter le port et les métadonnées. Les capacités annoncées ne garantissent pas qu’un mode de session précis aboutira. Les enceintes qui ne proposent qu’IPv6 ou qui exigent un mot de passe RTSP ne sont pas sélectionnables dans l’alpha.
