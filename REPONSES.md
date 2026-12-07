# Réponses — Exercice 01 (Containerize Excuses-as-a-Service)

## 1. Couches et cache
* **Instructions qui changent rarement (en cache) :** `FROM node:24-alpine`, `WORKDIR /app`, `COPY package*.json ./`, `RUN npm ci`.
* **Instructions qui changent souvent :** `COPY . .`, `RUN npm run build`, ainsi que les `ARG`/`ENV` liés au `GIT_SHA`.
* **Pourquoi `COPY package*.json` avant `COPY . .` ?** Docker invalide le cache d'une couche dès qu'un fichier copié est modifié, ainsi que toutes les couches suivantes. En copiant uniquement `package.json` et `package-lock.json` avant d'installer les dépendances, Docker réutilise le cache de `npm ci` tant que les dépendances n'ont pas changé, même si le code source est modifié à chaque commit.

## 2. `.dockerignore`
Si l'on supprimait `.dockerignore`, l'intégralité du dossier local serait envoyée au démon Docker (contexte de build) et copiée par `COPY . .` :
* **`node_modules` :** Écraserait les dépendances propres installées par `npm ci` dans le conteneur (avec potentiellement des binaires compilés pour un autre OS) et ralentirait l'envoi du contexte.
* **`dist` :** Copierait d'anciens fichiers compilés locaux avant la reconstruction.
* **`.env` :** Risque critique de sécurité — des secrets locaux ou clés d'API seraient embarqués en dur dans l'image et publiés sur le registre public.
* **`.git` :** Alourdirait inutilement l'image avec tout l'historique des commits.

## 3. Image vs conteneur
* **Différence :** Une **image** est un modèle immuable en lecture seule contenant le système de fichiers, le runtime et le code compilé. Un **conteneur** est une instance exécutable de cette image, dotée d'une couche fine en écriture et de processus actifs.
* **Conteneur arrêté :** Lorsqu'un conteneur s'arrête (sans l'option `--rm`), il n'utilise plus de CPU ni de RAM, mais il reste présent sur le disque avec son système de fichiers modifié et ses logs (`docker ps -a`), prêt à être redémarré (`docker start`) ou inspecté. Avec `--rm`, il est automatiquement supprimé dès son arrêt.

## 4. `npm ci` vs `npm install`
* **`npm ci` (Clean Install)** est conçu pour les environnements automatisés (CI/CD, Docker) : il supprime tout `node_modules` existant et installe strictement les versions inscrites dans `package-lock.json`. Il échoue si `package.json` et `package-lock.json` divergent, au lieu de modifier le fichier lock.
* **`package-lock.json`** garantit la reproductibilité exacte de tout l'arbre des dépendances (y compris les dépendances transitives) et vérifie leur intégrité cryptographique, là où `package.json` autorise des plages de versions (`^`, `~`) susceptibles d'évoluer dans le temps.

## 5. La taille de l'image
Une image volumineuse (ex. 400 Mo au lieu de 140 Mo) pose plusieurs problèmes en production :
* **Déploiement plus lent :** Le `docker push` vers GHCR et le `docker pull` par l'hébergeur (Render) prennent plus de temps, ralentissant les mises en ligne et les redémarrages après mise en veille.
* **Coûts réseau et stockage :** Consomme davantage de bande passante et d'espace sur les registres.
* **Surface d'attaque :** Contient des outils inutiles en production (compilateur TypeScript, cache npm, gestionnaires de paquets) qui augmentent le nombre de failles de sécurité potentielles (CVE).

## 6. `localhost` dans `DATABASE_URL`
* **Pourquoi ça échoue :** Chaque conteneur possède sa propre interface réseau isolée. Dans le conteneur de l'application, `localhost` (`127.0.0.1`) pointe vers le conteneur de l'application lui-même, et non vers la machine hôte ni vers le conteneur Postgres.
* **Ce qu'il faut à la place :** En local sur le réseau Docker `excuses-net`, il faut utiliser le nom DNS du conteneur de base de données (`db:5432`). En production sur Render, il faut utiliser l'adresse publique fournie par l'hébergeur de la base de données (l'URL Neon).