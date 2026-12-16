import joblib

modelo = joblib.load("modelo_asistente.joblib")
for frase in [
    "hola",
    "donde esta mi mudanza D2757CBE",
    "la van protege cosas fragiles",
    "receta de tacos",
]:
    probs = modelo.predict_proba([frase])[0]
    idx = probs.argmax()
    intencion = modelo.classes_[idx]
    confianza = probs[idx]
    print(f"{frase} → {intencion} ({confianza:.1%})")