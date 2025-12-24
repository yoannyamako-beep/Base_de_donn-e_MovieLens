# Analyse et recommandations de films – Base de données MovieLens (SQL)

##  Objectif du projet
Concevoir, modéliser et implémenter une **base de données relationnelle en SQL** à partir du jeu de données **MovieLens**, afin de :
- gérer les films, genres et tags,
- analyser la popularité des films,
- mesurer des similarités simples entre films,
- générer des **recommandations basées sur les genres et les tags**.

Le projet met l’accent sur la **modélisation des données**, la **qualité du schéma relationnel** et la **documentation rigoureuse des choix de conception**.

---

##  Jeu de données
- **MovieLens Dataset**
- Contenu :
  - films
  - genres
  - tags
  - associations films–tags

---

##   Technologies utilisées
- SQL (MySQL / PostgreSQL)
- Modélisation conceptuelle (Merise)
- Scripts SQL structurés
- Données CSV

---

##  Modélisation
Le travail comprend :
- **Modèle Conceptuel de Données (MCD)**
- **Modèle Logique de Données (MLD)**
- **Schéma relationnel normalisé** (3e forme normale)

Les choix de conception sont justifiés afin d’assurer :
- l’intégrité des données,
- la performance des requêtes,
- la facilité d’analyse.

---

## ️ Fonctionnalités principales
- Importation et structuration des données MovieLens
- Gestion des relations films / genres / tags
- Analyses de popularité (films les plus tagués, genres dominants)
- Calcul de similarité simple entre films (tags et genres communs)
- Recommandations basées sur :
  - genres similaires
  - tags les plus fréquents

---

##  Exemples d’analyses
- Films les plus populaires selon le nombre de tags
- Genres les plus représentés
- Films similaires partageant des tags communs
- Suggestions de films proches d’un film donné

---

##  Structure du dépôt
