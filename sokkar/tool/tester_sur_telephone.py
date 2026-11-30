"""Sert la version web de Sokkar au telephone, sur le reseau local.

A lancer depuis le dossier `sokkar` :

    python tool/tester_sur_telephone.py

Le script affiche l'adresse a ouvrir dans le navigateur du telephone. Elle
change quand on change de reseau : c'est pour ca qu'il la cherche au lieu
de la laisser ecrite quelque part.

Avant de lancer, construire au moins une fois :

    flutter build web --release --dart-define-from-file=dart_define.json

Limite connue : la camera ne s'ouvre qu'en contexte securise (HTTPS ou
localhost). Sur une adresse http://192.168.x.x elle reste fermee, quelle
que soit l'autorisation accordee. Le reste de l'application fonctionne.

Attention : si le build a ete fait avec `--dart-define-from-file`, la cle
Gemini est en clair dedans. A ne servir que sur un reseau de confiance.
"""

import functools
import http.server
import os
import socket
import socketserver
import sys

PORT = 8080
RACINE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                      "build", "web")


def adresse_locale():
    """L'adresse du PC sur le reseau local.

    On ouvre une socket vers une adresse exterieure sans rien envoyer :
    le systeme choisit alors la carte reseau qui sert vraiment, ce que
    `gethostbyname` ne donne pas de facon fiable quand il y a plusieurs
    cartes (Wi-Fi, Ethernet, machines virtuelles).
    """
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


def main():
    if not os.path.isdir(RACINE):
        print("Le dossier build/web n'existe pas encore.")
        print("Construisez d'abord :")
        print("  flutter build web --release "
              "--dart-define-from-file=dart_define.json")
        return 1

    ip = adresse_locale()
    print()
    print("  Sokkar est servi. Sur le telephone, meme Wi-Fi, ouvrez :")
    print()
    print(f"      http://{ip}:{PORT}")
    print()
    print("  Puis Partager > Sur l'ecran d'accueil pour l'avoir en plein")
    print("  ecran avec son icone.")
    print()
    print("  Ctrl+C pour arreter.")
    print()

    handler = functools.partial(http.server.SimpleHTTPRequestHandler,
                                directory=RACINE)
    # `allow_reuse_address` evite « adresse deja utilisee » quand on relance
    # tout de suite apres un Ctrl+C.
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer(("0.0.0.0", PORT), handler) as httpd:
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\n  Arrete.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
