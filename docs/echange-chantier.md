# Échange des dépenses de chantier avec Home

Atelier suit le chantier, Home suit les dépenses par pièce. Pour ne pas saisir deux fois, les deux applis s'échangent un fichier JSON, `atelier-chantier.json` côté Atelier. Rien ne passe par Internet : l'export s'enregistre, l'import ouvre un fichier choisi.

## Format `chantier-depenses`, version 1

```json
{
  "format": "chantier-depenses",
  "version": 1,
  "source": "home",
  "exportedAt": "2026-11-29T21:00:00.000",
  "plannedByRoom": {"Salon": 700},
  "expenses": [
    {"id": "home:1", "date": "2026-11-20", "room": "Salon", "label": "Parquet", "amount": 600, "kind": "materials"}
  ]
}
```

- `source` : `home` ou `atelier`.
- `plannedByRoom` : budget prévu par pièce, écrit par Home seulement. Atelier écrit à la place `planned`, un total, que Home ignore. Atelier ignore `plannedByRoom`.
- `expenses` : `id` stable et non vide, `date` au format `AAAA-MM-JJ`, `label` non vide, `amount` numérique supérieur à zéro. `room` et `kind` sont facultatifs (`materials`, `labour`, `other`).

## Achats par pièce (Atelier vers Home)

Le fichier d'Atelier peut porter `shopping`, la liste de courses de chaque pièce :

```json
"shopping": [
  {"room": "Salon", "lines": [
    {"id": "atelier:Salon:parquetPacks", "label": "Paquets de parquet", "quantity": 7, "unitPrice": 30.5}
  ]}
]
```

- `id` : `atelier:<pièce>:<article>`, identique d'un envoi à l'autre ; Home met la ligne à jour au lieu de la doubler et garde ce qu'il a coché.
- `unitPrice` n'est écrit que si le prix est saisi. Home ne connaît aucun prix de lui-même.
- Une ligne qui n'est plus dans le fichier disparaît de Home sauf si elle est cochée.
- Home n'écrit jamais `shopping` : les achats restent calculés par Atelier.

## Règles

- Une dépense se reconnaît à son `id` : reprendre deux fois le même fichier n'ajoute rien.
- Les `id` de Home commencent par `home:`. Home préfixe par `atelier:` ceux qu'il reçoit d'Atelier, et Atelier garde `home:` sur ce qu'il reçoit de Home.
- Chaque côté n'exporte que ce qu'il a saisi (Atelier saute les `id` qui commencent par `home:`) : une dépense reprise de l'autre côté n'est pas renvoyée, ce qui évite les allers-retours.
- Une dépense d'Atelier sans pièce arrive dans Home sous la pièce « Atelier ». Atelier reprend celles de Home avec le libellé « pièce : libellé ».
- Le budget prévu d'une pièce déjà réglée dans Home n'est jamais remplacé.
- Une ligne invalide est ignorée seule ; un fichier d'un autre format ou d'une autre version est refusé en entier.

## Où dans Atelier

Liste de courses, carte « Dépenses réelles » : Envoyer à Home, Reprendre de Home.
