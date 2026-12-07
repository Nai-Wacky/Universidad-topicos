from pathlib import Path

import joblib
import pandas as pd
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline

ROOT = Path(__file__).resolve().parent
datos = pd.read_csv(ROOT / "preguntas_comprador.csv")

X_train, X_test, y_train, y_test = train_test_split(
    datos["texto"],
    datos["intencion"],
    test_size=0.25,
    random_state=42,
    stratify=datos["intencion"],
)

pipe = Pipeline([
    ("tfidf", TfidfVectorizer(ngram_range=(1, 2), min_df=1)),
    ("clf", LogisticRegression(max_iter=2000)),
])
pipe.fit(X_train, y_train)

print("Exactitud:", round(pipe.score(X_test, y_test), 3))
print(classification_report(y_test, pipe.predict(X_test), zero_division=0))

salida = ROOT / "modelo_asistente.joblib"
joblib.dump(pipe, salida)
print("Guardado en", salida)
