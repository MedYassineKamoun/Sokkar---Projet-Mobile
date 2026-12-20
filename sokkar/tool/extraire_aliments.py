"""Extrait les produits vendus en Tunisie depuis Open Food Facts et les fige
dans un fichier JSON embarque dans l'application.

Reprend un fichier existant et fusionne : on peut relancer sans rien perdre.

Source : Open Food Facts, licence ODbL. L'attribution doit rester dans le
fichier produit et dans l'application.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

API = ('https://world.openfoodfacts.org/api/v2/search'
       '?countries_tags_en=tunisia'
       '&fields=code,product_name,brands,nutriments,nutriscore_grade,quantity'
       '&page_size=100&page={page}{filtre}')

UA = 'Sokkar/0.1 (projet etudiant INDP2A)'
PAUSE_S = 15.0         # Large marge sous la limite de 10 recherches/minute.
ESSAIS = 3

# Open Food Facts arrete la pagination anonyme a 1000 resultats : la page 11
# ne renvoie pas une erreur mais une page HTML, « accessible to users with an
# Open Food Facts account ». Les 4100 produits vendus en Tunisie ne tiennent
# donc pas dans une seule recherche, et la premiere extraction s'etait
# arretee a ce mur sans que personne ne le voie.
#
# On decoupe la recherche en tranches qui restent chacune sous la limite.
# Le Nutri-Score est un bon axe : il est present sur la fiche, ses valeurs
# sont peu nombreuses et connues d'avance, et elles partagent le catalogue
# en morceaux de taille comparable.
MAX_PAGES = 10
TRANCHES = [
    ('a', '&nutrition_grades_tags=a'),
    ('b', '&nutrition_grades_tags=b'),
    ('c', '&nutrition_grades_tags=c'),
    ('d', '&nutrition_grades_tags=d'),
    ('e', '&nutrition_grades_tags=e'),
    ('sans Nutri-Score', '&nutrition_grades_tags=unknown'),
    ('non applicable', '&nutrition_grades_tags=not-applicable'),
]

# Quand une tranche touche quand meme le mur, on la recoupe par groupe NOVA.
SOUS_TRANCHES = ['1', '2', '3', '4', 'unknown']


def fetch(page: int, filtre: str = '') -> dict | None:
    """Une page, avec reprise exponentielle sur 503 et erreurs reseau."""
    attente = 20.0
    for essai in range(1, ESSAIS + 1):
        req = urllib.request.Request(API.format(page=page, filtre=filtre),
                                     headers={'User-Agent': UA})
        try:
            with urllib.request.urlopen(req, timeout=90) as resp:
                return json.loads(resp.read().decode('utf8'))
        except urllib.error.HTTPError as err:
            raison = f'HTTP {err.code}'
        except (urllib.error.URLError, TimeoutError, OSError) as err:
            raison = str(err)
        print(f'  page {page} essai {essai}/{ESSAIS} : {raison}', flush=True)
        if essai < ESSAIS:
            time.sleep(attente)
            attente *= 2
    return None


def number(nutriments: dict, *keys):
    for key in keys:
        value = nutriments.get(key)
        if isinstance(value, (int, float)):
            return round(float(value), 2)
    return None


def charge_existant(path: str) -> dict:
    if not os.path.exists(path):
        return {}
    try:
        with open(path, encoding='utf8') as f:
            doc = json.load(f)
        return {p['code']: p for p in doc.get('produits', [])}
    except (json.JSONDecodeError, KeyError, TypeError):
        return {}


def ecrit(path: str, produits: dict) -> int:
    liste = sorted(produits.values(), key=lambda x: x['nom'].lower())
    document = {
        'source': 'Open Food Facts',
        'licence': 'ODbL 1.0 (opendatacommons.org/licenses/odbl/1-0/)',
        'url': 'https://world.openfoodfacts.org',
        'filtre': 'produits vendus en Tunisie, avec une valeur de glucides',
        'extraitLe': time.strftime('%Y-%m-%d'),
        'nombre': len(liste),
        'produits': liste,
    }
    with open(path, 'w', encoding='utf8', newline='\n') as f:
        json.dump(document, f, ensure_ascii=False, indent=1)
    return len(liste)


def retiens(lot: list, produits: dict) -> int:
    """Range les produits exploitables du lot. Rend le nombre d'ajouts."""
    avant = len(produits)
    for p in lot:
        code = (p.get('code') or '').strip()
        nom = (p.get('product_name') or '').strip()
        if not code or not nom:
            continue
        n = p.get('nutriments') or {}
        glucides = number(n, 'carbohydrates_100g', 'carbohydrates')
        if glucides is None:
            # Sans glucides, la fiche n'aide pas un patient diabetique.
            continue
        produits[code] = {
            'code': code,
            'nom': nom,
            'marque': (p.get('brands') or '').strip() or None,
            'quantite': (p.get('quantity') or '').strip() or None,
            'glucides100g': glucides,
            'sucres100g': number(n, 'sugars_100g', 'sugars'),
            'fibres100g': number(n, 'fiber_100g', 'fiber'),
            'proteines100g': number(n, 'proteins_100g', 'proteins'),
            'lipides100g': number(n, 'fat_100g', 'fat'),
            'sel100g': number(n, 'salt_100g', 'salt'),
            'energieKcal100g': number(n, 'energy-kcal_100g'),
            'nutriscore': (p.get('nutriscore_grade') or '').strip().lower()
            or None,
        }
    return len(produits) - avant


def parcours(nom: str, filtre: str, produits: dict, out_path: str) -> bool:
    """Vide une tranche page par page.

    Rend True si elle a ete parcourue jusqu'au bout, False si elle a bute
    sur la limite des 1000 resultats : il faut alors la recouper.
    """
    print(f'-- tranche {nom}', flush=True)
    # Taille annoncee par la derniere page qui a repondu. Elle sert a
    # decider, a la fin, si la tranche depasse le mur des 1000. Elle reste
    # a None quand aucune page n'a repondu : on ne sait alors rien, et
    # recouper une tranche pour rien coute moins cher que de la perdre.
    annonce = None
    pages_perdues = 0

    for page in range(1, MAX_PAGES + 1):
        data = fetch(page, filtre)
        if data is None:
            pages_perdues += 1
            print(f'   page {page} : abandonnee', flush=True)
            time.sleep(PAUSE_S)
            continue

        lot = data.get('products', [])
        if not lot:
            return True

        annonce = data.get('count')
        ajouts = retiens(lot, produits)
        total = ecrit(out_path, produits)   # Sauvegarde a chaque page.
        print(f'   page {page} : {len(lot)} recus, +{ajouts}, '
              f'{total} au total (tranche : {annonce})', flush=True)

        if len(lot) < 100:
            return True
        time.sleep(PAUSE_S)

    # Dix pages pleines : la tranche depasse peut-etre le mur. Sans reponse
    # du tout, on recoupe aussi — c'est le cas ou l'on en sait le moins.
    if annonce is None:
        print(f'   tranche {nom} : {pages_perdues} pages perdues, '
              f'a recouper par precaution', flush=True)
        return False

    reste = annonce > MAX_PAGES * 100
    if reste:
        print(f'   tranche {nom} trop grande, a recouper', flush=True)
    return not reste


def main() -> int:
    out_path = sys.argv[1]
    # Second argument facultatif : la tranche par laquelle reprendre, quand
    # une coupure reseau a interrompu une extraction a moitie faite. Les
    # tranches deja passees ne rapporteraient rien de plus, et chaque page
    # inutile est une requete de plus sur une API qui repond mal.
    depuis = sys.argv[2] if len(sys.argv) > 2 else None

    produits = charge_existant(out_path)
    depart = len(produits)
    print(f'{depart} produits deja presents', flush=True)

    tranches = TRANCHES
    if depuis is not None:
        noms = [n for n, _ in TRANCHES]
        if depuis not in noms:
            print(f'tranche inconnue : {depuis!r}', flush=True)
            print(f'tranches : {", ".join(repr(n) for n in noms)}',
                  flush=True)
            return 2
        tranches = TRANCHES[noms.index(depuis):]
        print(f'reprise a la tranche {depuis!r}', flush=True)

    for nom, filtre in tranches:
        complet = parcours(nom, filtre, produits, out_path)
        time.sleep(PAUSE_S)
        if complet:
            continue
        # La tranche butait sur la limite : on la recoupe par groupe NOVA,
        # qui est independant du Nutri-Score et decoupe donc pour de bon.
        for nova in SOUS_TRANCHES:
            parcours(f'{nom} / NOVA {nova}',
                     f'{filtre}&nova_groups_tags={nova}',
                     produits, out_path)
            time.sleep(PAUSE_S)

    total = ecrit(out_path, produits)
    avec_fibres = sum(1 for p in produits.values()
                      if p['fibres100g'] is not None)
    avec_nutriscore = sum(1 for p in produits.values() if p['nutriscore'])
    print()
    print(f'{total} produits dans {out_path} (+{total - depart})')
    print(f'  dont Nutri-Score : {avec_nutriscore}')
    print(f'  dont fibres      : {avec_fibres}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
