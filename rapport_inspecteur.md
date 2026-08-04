# Rapport — Inspecteur expert (Prolog)

## Sujet

L'inspecteur tient un individu pour **suspect** dès que :

- il était présent dans un lieu, un jour où un vol a été commis, **et**
- il a pu voler la victime.

Un individu a pu voler **soit** s'il était sans argent, **soit** par jalousie.

Faits connus :

| Type | Faits |
|---|---|
| Vols | Tsiry Elias volé **lundi** à **l'EMIT** ; Vonjy Herizo volé **mardi** au **bar** ; Larissa volée **jeudi** au **stade d'Ampasambazaha** |
| Mobiles | **Clairio** est sans argent ; **Angelo** est très jaloux de **Tsiry Elias** |
| Présences | Clairio au bar **mercredi** ; Vonjy Herizo au bar **mardi** ; Angelo à l'EMIT **lundi** |

On ne prend pas en compte la présence des victimes comme possibilité qu'elles aient été aussi voleurs ce jour-là.

---

## 1. Le programme Prolog

### 1.1 Version mono-fichier (complète)

```prolog
% ========== FAITS ==========
vol(tsiry_elias, lundi,  emit).
vol(vonjy_herizo, mardi, bar).
vol(larissa,      jeudi, stade_ampasambazaha).

present(clairio,      bar,  mercredi).
present(vonjy_herizo, bar,  mardi).
present(angelo,       emit, lundi).

sans_argent(clairio).
jaloux(angelo, tsiry_elias).

% ========== REGLES ==========
a_pu_voler(X, _Victime) :- sans_argent(X).     % mobile 1 : sans argent
a_pu_voler(X, Victime)  :- jaloux(X, Victime). % mobile 2 : jalousie

suspect(X) :-
    vol(Victime, Jour, Lieu),   % un vol a eu lieu
    present(X, Lieu, Jour),     % X était sur les lieux ce jour-là
    a_pu_voler(X, Victime),     % X avait un mobile contre la victime
    X \= Victime.               % la victime n'est jamais comptée
```

### 1.2 Toutes les réponses possibles

Question : `?- suspect(X).`

| Étape | Réponse |
|---|---|
| 1re solution | `X = angelo` |
| Backtracking (`;`) | aucune autre solution → `false` |
| `findall(X, suspect(X), L)` | `L = [angelo]` |

**Résultat : le seul suspect est Angelo.**

Justification :

- **Angelo** : présent à l'EMIT lundi (jour et lieu du vol de Tsiry Elias) et jaloux de Tsiry Elias → mobile valide → **suspect**.
- **Vonjy Herizo** : présent au bar mardi, mais il est la victime (exclu par `X \= Victime`), et il n'a aucun mobile (ni sans argent, ni jaloux) → écarté.
- **Clairio** : sans argent, mais présent au bar mercredi, or le vol du bar a eu lieu mardi → pas d'opportunité → écarté.
- Personne n'était au stade d'Ampasambazaha jeudi → aucun suspect pour le vol de Larissa.

---

## 2. Arbre de recherche

Exploration en profondeur d'abord (DFS), ordre des clauses de haut en bas.

```
suspect(X)
│
├─ vol(V,L,J) → (tsiry_elias, lundi, emit)
│   └─ present(X, emit, lundi) → X = angelo
│       ├─ a_pu_voler(angelo, tsiry_elias)
│       │    ├─ sans_argent(angelo)          → ÉCHEC  (mobile 1)
│       │    └─ jaloux(angelo, tsiry_elias)  → SUCCÈS (mobile 2)
│       ├─ angelo \= tsiry_elias             → SUCCÈS
│       └─ ★ SOLUTION n°1 : X = angelo
│
├─ vol(V,L,J) → (vonjy_herizo, mardi, bar)          [backtrack]
│   └─ present(X, bar, mardi) → X = vonjy_herizo
│       └─ a_pu_voler(vonjy_herizo, vonjy_herizo)
│            ├─ sans_argent(vonjy_herizo)     → ÉCHEC
│            └─ jaloux(vonjy_herizo, vonjy_herizo) → ÉCHEC
│            → ÉCHEC (et X = victime, exclu de toute façon)
│
├─ vol(V,L,J) → (larissa, jeudi, stade_ampasambazaha) [backtrack]
│   └─ present(X, stade_ampasambazaha, jeudi) → ÉCHEC (personne présente)
│
└─ ÉCHEC global → recherche terminée : une seule solution (angelo)
```

---

## 3. Trace du raisonnement

Trace réelle obtenue sous SWI-Prolog (`trace` activé sur la requête `suspect(X)`).

```
Call:  suspect(_X)
Call:  vol(V,L,J)                      → Exit: vol(tsiry_elias, lundi, emit)
Call:  present(_X, emit, lundi)        → Exit: present(angelo, emit, lundi)
Call:  a_pu_voler(angelo, tsiry_elias)
  Call:  sans_argent(angelo)           → Fail        ← mobile 1 refusé
  Redo:  a_pu_voler(angelo, tsiry_elias)
  Call:  jaloux(angelo, tsiry_elias)   → Exit        ← mobile 2 accepté
Exit:  a_pu_voler(angelo, tsiry_elias)
Call:  angelo \= tsiry_elias           → Exit        ← pas la victime
Exit:  suspect(angelo)                 ★ X = angelo
Redo:  vol(V,L,J)                      → Exit: vol(vonjy_herizo, mardi, bar)
Call:  present(_X, bar, mardi)         → Exit: present(vonjy_herizo, bar, mardi)
Call:  a_pu_voler(vonjy_herizo, vonjy_herizo)
  Call:  sans_argent(vonjy_herizo)     → Fail
  Redo:  jaloux(vonjy_herizo, vonjy_herizo) → Fail  ← aucun mobile
Fail:  a_pu_voler(vonjy_herizo, vonjy_herizo) → backtrack
Redo:  vol(V,L,J)                      → Exit: vol(larissa, jeudi, stade_ampasambazaha)
Call:  present(_X, stade_ampasambazaha, jeudi) → Fail  ← personne présente
Fail:  suspect(_X)                     → fin de la recherche
```

### Conclusion de la trace

- Le but `suspect(angelo)` réussit après avoir écarté le premier mobile (`sans_argent`) puis validé le second (`jaloux`).
- Les deux autres vols sont ensuite explorés par backtracking et échouent (pas d'opportunité pour Vonjy Herizo, victime ; aucune présence au stade jeudi).
- **Résultat final : `suspect(X)` → `X = angelo` uniquement.**
