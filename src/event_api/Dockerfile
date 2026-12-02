# =============================================================================
# Image Docker de l'API FastAPI (Events API)
#
# Construire (depuis la racine du repo) :
#   docker build -t events-api src/event_api
# Lancer en local :
#   docker run --rm -p 8080:8080 --env-file .env events-api
# =============================================================================

# Image de base : Python officiel, variante "slim" (Debian allégé, ~50 Mo).
# On fixe la version de Python pour avoir le même résultat partout.
FROM python:3.12-slim

# PYTHONDONTWRITEBYTECODE : n'écrit pas de fichiers .pyc inutiles dans l'image.
# PYTHONUNBUFFERED        : affiche les logs tout de suite (visibles dans Cloud Run > Logs).
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Dossier de travail dans le conteneur : toutes les commandes suivantes s'y exécutent.
WORKDIR /code

# --- Étape 1 : les dépendances ------------------------------------------------
# On copie SEULEMENT requirements.txt avant le code. Docker construit l'image par
# couches et garde en cache celles qui n'ont pas changé : si on modifie le code mais
# pas les dépendances, cette couche (la plus longue) n'est pas reconstruite.
COPY requirements.txt .
# --no-cache-dir : ne garde pas le cache de pip, ce qui réduit la taille de l'image.
RUN pip install --no-cache-dir -r requirements.txt

# --- Étape 2 : le code de l'application ---------------------------------------
# Le contexte de build est src/event_api : on copie le dossier app/ dans /code/app.
# Le fichier .env et les clés de service account ne sont JAMAIS copiés dans l'image
# (voir .dockerignore) : les secrets arrivent au démarrage via des variables d'environnement.
COPY app ./app

# --- Sécurité -----------------------------------------------------------------
# Par défaut un conteneur tourne en root. On crée un utilisateur sans droits
# particuliers : si l'application est compromise, l'attaquant a moins de pouvoir.
RUN useradd --create-home appuser
USER appuser

# --- Réseau -------------------------------------------------------------------
# Cloud Run indique le port à écouter dans la variable PORT (8080 par défaut).
# EXPOSE est purement informatif : il documente le port, il ne l'ouvre pas.
ENV PORT=8080
EXPOSE 8080

# --- Démarrage ----------------------------------------------------------------
# uvicorn est le serveur ASGI qui fait tourner FastAPI.
#   app.main:app  -> le module app/main.py et la variable "app" qu'il contient
#   --host 0.0.0.0 -> écoute sur toutes les interfaces (obligatoire dans un conteneur,
#                     sinon l'API n'est pas joignable depuis l'extérieur)
# "sh -c" permet de lire $PORT ; "exec" remplace le shell par uvicorn pour qu'il reçoive
# correctement le signal d'arrêt envoyé par Docker / Cloud Run.
CMD ["sh", "-c", "exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT}"]
