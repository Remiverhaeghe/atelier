# Envoi des garanties à Jalon

Jalon suit les échéances et les garanties. Pour ne pas les ressaisir, l'écran « Garanties » d'un chantier partage un fichier JSON, `atelier-garanties.json`, que Jalon relit (« Ajouter l'entretien d'un fichier Home ou Atelier » dans son écran Sauvegarde). Rien ne passe par Internet.

## Format `jalon-echeances`, version 1

```json
{
  "format": "jalon-echeances",
  "version": 1,
  "source": "atelier",
  "exportedAt": "2026-12-14",
  "items": [
    {"id": "atelier:c", "family": "warranty", "name": "Chaudière", "purchased": "2025-01-10", "warrantyMonths": 24}
  ]
}
```

- `id` : `atelier:` suivi de l'identifiant de la garantie, stable, donc relire le fichier ne crée pas de doublon.
- `purchased` : jour d'achat ou de réception des travaux ; `warrantyMonths` : durée (24 pour la conformité ou la biennale, 12 pour le parfait achèvement, 120 pour la décennale, ou la durée choisie).
- Une garantie sans date lisible, sans durée ou sans nom est écartée.
- Le format est décrit côté Jalon dans `docs/echange-jalon.md`.

## Lecture d'un fichier de Jalon

« Ajouter les garanties d'un fichier Jalon » (écran des garanties) relit un fichier `jalon-echeances` dont la source n'est pas `atelier` : chaque élément `warranty` avec un nom, un jour d'achat et une durée devient une garantie du chantier (durée choisie à la main). Une garantie du même nom et du même jour d'achat n'est pas doublée ; les éléments `upkeep` sont laissés à Jalon.
