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
       '&page_size=100&page={page}')

UA = 'Sokkar/0.1 (projet etudiant INDP2A)'
PAUSE_S = 15.0         # Large marge sous la limite de 10 recherches/minute.
MAX_PAGES = 45
ESSAIS = 3


def fetch(page: int) -> dict | None:
    """Une page, avec reprise exponentielle sur 503 et erreurs reseau."""
    attente = 20.0
    for essai in range(1, ESSAIS + 1):
        req = urllib.request.Request(API.format(page=page),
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


def main() -> int:
    out_path = sys.argv[1]
    produits = charge_existant(out_path)
    depart = len(produits)
    print(f'{depart} produits deja presents', flush=True)

    pages_ok = 0
    for page in range(1, MAX_PAGES + 1):
        data = fetch(page)
        if data is None:
            print(f'page {page} : abandonnee', flush=True)
            time.sleep(PAUSE_S)
            continue

        lot = data.get('products', [])
        if not lot:
            print(f'page {page} : vide, arret', flush=True)
            break

        pages_ok += 1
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

        total = ecrit(out_path, produits)   # Sauvegarde a chaque page.
        print(f'page {page} : {len(lot)} recus, {total} retenus au total',
              flush=True)
        if len(lot) < 100:
            break
        time.sleep(PAUSE_S)

    total = ecrit(out_path, produits)
    avec_fibres = sum(1 for p in produits.values()
                      if p['fibres100g'] is not None)
    avec_nutriscore = sum(1 for p in produits.values() if p['nutriscore'])
    print()
    print(f'{pages_ok} pages recuperees')
    print(f'{total} produits dans {out_path} (+{total - depart})')
    print(f'  dont Nutri-Score : {avec_nutriscore}')
    print(f'  dont fibres      : {avec_fibres}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
