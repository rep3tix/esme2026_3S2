#!/usr/bin/env python3
"""Serveur caméra SkyGuard pour Raspberry Pi 5 + Camera Module 3.

Filme en continu, passe chaque image à la détection de drones, et sert
le résultat à l'application Flutter sur le réseau local :

    GET /                 page de test (vidéo dans le navigateur)
    GET /snapshot.jpg     dernière image JPEG
    GET /stream.mjpg      flux vidéo MJPEG
    GET /api/detections   détections de la dernière image (JSON)

Lancement :  python3 camera_server.py
Avec un modèle YOLO :  DRONE_MODEL=drone.pt python3 camera_server.py
"""

import os
import threading
import time

import cv2
from flask import Flask, Response, jsonify
from libcamera import controls
from picamera2 import Picamera2

# ---------------------------------------------------------------- Réglages

PORT = int(os.environ.get("PORT", "8000"))
WIDTH, HEIGHT = 1280, 720
JPEG_QUALITY = 75
MODEL_PATH = os.environ.get("DRONE_MODEL")  # ex. drone.pt, best_ncnn_model
CONFIDENCE = float(os.environ.get("DRONE_CONFIDENCE", "0.5"))

# -------------------------------------------------------------- Détection

model = None
if MODEL_PATH:
    from ultralytics import YOLO

    model = YOLO(MODEL_PATH)
    print(f"Modèle chargé : {MODEL_PATH}")
else:
    print("Aucun modèle (DRONE_MODEL non défini) : la vidéo marche, "
          "mais aucune détection ne sera envoyée.")


def detect_drones(frame):
    """Branche ici ton système de détection.

    frame : image numpy BGR de taille (HEIGHT, WIDTH, 3).
    Retourne une liste de dict :
        {"label": "drone", "confidence": 0.91, "box": (x1, y1, x2, y2)}
    avec la boîte en pixels (coin haut-gauche, coin bas-droit).
    """
    if model is None:
        return []

    result = model(frame, conf=CONFIDENCE, verbose=False)[0]
    detections = []
    for box in result.boxes:
        x1, y1, x2, y2 = box.xyxy[0].tolist()
        detections.append({
            "label": result.names[int(box.cls)],
            "confidence": float(box.conf),
            "box": (x1, y1, x2, y2),
        })
    return detections


def normalize(detection):
    """Convertit la boîte en fractions de l'image (format attendu par l'app)."""
    x1, y1, x2, y2 = detection["box"]
    clamp = lambda v: max(0.0, min(1.0, v))
    return {
        "label": detection["label"],
        "confidence": round(detection["confidence"], 3),
        "box": {
            "x": clamp(x1 / WIDTH),
            "y": clamp(y1 / HEIGHT),
            "w": clamp((x2 - x1) / WIDTH),
            "h": clamp((y2 - y1) / HEIGHT),
        },
    }


# ---------------------------------------------------------------- Caméra

class CameraLoop(threading.Thread):
    """Capture, détecte et encode en continu ; garde le dernier résultat."""

    def __init__(self):
        super().__init__(daemon=True)
        self.lock = threading.Lock()
        self.jpeg = None
        self.detections = []
        self.fps = 0.0
        self.timestamp = 0.0

        self.camera = Picamera2()
        # "RGB888" donne des pixels dans l'ordre BGR, celui d'OpenCV et YOLO.
        config = self.camera.create_video_configuration(
            main={"size": (WIDTH, HEIGHT), "format": "RGB888"})
        self.camera.configure(config)
        self.camera.start()
        # Camera Module 3 : mise au point automatique continue.
        self.camera.set_controls({"AfMode": controls.AfModeEnum.Continuous})

    def run(self):
        last = time.time()
        while True:
            frame = self.camera.capture_array()
            detections = [normalize(d) for d in detect_drones(frame)]
            ok, jpeg = cv2.imencode(
                ".jpg", frame, [cv2.IMWRITE_JPEG_QUALITY, JPEG_QUALITY])
            if not ok:
                continue

            now = time.time()
            elapsed, last = now - last, now
            with self.lock:
                self.jpeg = jpeg.tobytes()
                self.detections = detections
                self.timestamp = now
                if elapsed > 0:
                    self.fps = 0.9 * self.fps + 0.1 * (1 / elapsed)

    def latest(self):
        with self.lock:
            return self.jpeg, self.detections, self.fps, self.timestamp


camera = CameraLoop()

# ------------------------------------------------------------ Serveur web

app = Flask(__name__)


@app.after_request
def add_headers(response):
    # Autorise l'app lancée dans Chrome (autre origine) à lire les réponses.
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Cache-Control"] = "no-store"
    return response


@app.get("/snapshot.jpg")
def snapshot():
    jpeg, _, _, _ = camera.latest()
    if jpeg is None:
        return Response("Caméra en démarrage", status=503)
    return Response(jpeg, mimetype="image/jpeg")


@app.get("/api/detections")
def api_detections():
    _, detections, fps, timestamp = camera.latest()
    return jsonify({
        "timestamp": timestamp,
        "frame": {"width": WIDTH, "height": HEIGHT},
        "fps": round(fps, 1),
        "model": os.path.basename(MODEL_PATH) if MODEL_PATH else None,
        "detections": detections,
    })


@app.get("/stream.mjpg")
def stream():
    def frames():
        while True:
            jpeg, _, _, _ = camera.latest()
            if jpeg is not None:
                yield (b"--frame\r\nContent-Type: image/jpeg\r\n\r\n"
                       + jpeg + b"\r\n")
            time.sleep(1 / 30)

    return Response(frames(),
                    mimetype="multipart/x-mixed-replace; boundary=frame")


@app.get("/")
def index():
    return ("<h1>SkyGuard - caméra</h1>"
            "<img src='/stream.mjpg' style='max-width:100%'>"
            "<p><a href='/api/detections'>/api/detections</a></p>")


if __name__ == "__main__":
    camera.start()
    print(f"Serveur prêt : http://<ip-de-la-pi>:{PORT}  (hostname -I)")
    app.run(host="0.0.0.0", port=PORT, threaded=True)
