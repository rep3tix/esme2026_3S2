# Serveur caméra — Raspberry Pi 5 + Camera Module 3

Ce script filme avec la Camera Module 3, envoie chaque image à la détection de drones et met le résultat à disposition de l'application sur le Wi-Fi.

## Installation (sur la Pi)

```bash
sudo apt update
sudo apt install -y python3-picamera2 python3-opencv python3-flask
```

Pour la détection avec un modèle YOLO (optionnel) :

```bash
pip install ultralytics --break-system-packages
```

## Lancement

```bash
python3 camera_server.py                      # vidéo seule, sans détection
DRONE_MODEL=drone.pt python3 camera_server.py # avec ton modèle YOLO
```

Variables disponibles :

| Variable | Défaut | Rôle |
|---|---|---|
| `PORT` | `8000` | Port du serveur |
| `DRONE_MODEL` | (aucun) | Chemin du modèle YOLO (`.pt`, `.onnx`, dossier NCNN) |
| `DRONE_CONFIDENCE` | `0.5` | Confiance minimale d'une détection |

Pour connaître l'adresse IP de la Pi : `hostname -I`.

## Vérifier que ça marche

Depuis un ordinateur sur le même réseau, ouvre `http://<ip-de-la-pi>:8000`. La vidéo doit s'afficher.

## Dans l'application

Ouvre l'onglet **Caméra**, puis entre l'adresse de la Pi, par exemple `192.168.1.42:8000`. Le téléphone et la Pi doivent être sur le **même réseau Wi-Fi**. L'adresse est enregistrée : tu ne la saisis qu'une fois.

## Brancher ton propre système de détection

Tout se passe dans la fonction `detect_drones(frame)` de `camera_server.py`. Elle reçoit l'image (tableau numpy BGR) et doit renvoyer une liste de détections, avec les boîtes en pixels :

```python
[{"label": "drone", "confidence": 0.91, "box": (x1, y1, x2, y2)}]
```

Le serveur convertit lui-même au format attendu par l'app.

## Format envoyé à l'app

`GET /api/detections` :

```json
{
  "timestamp": 1764240000.12,
  "frame": {"width": 1280, "height": 720},
  "fps": 14.8,
  "model": "drone.pt",
  "detections": [
    {"label": "drone", "confidence": 0.91,
     "box": {"x": 0.42, "y": 0.31, "w": 0.08, "h": 0.06}}
  ]
}
```

Les valeurs de `box` sont des fractions de l'image (entre 0 et 1), mesurées depuis le coin haut-gauche.

## Performances

YOLO tourne sur le processeur de la Pi 5. Pour aller plus vite, exporte le modèle au format NCNN :

```bash
yolo export model=drone.pt format=ncnn
DRONE_MODEL=drone_ncnn_model python3 camera_server.py
```
