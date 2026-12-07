import joblib

modelo = joblib.load("modelo_asistente.joblib")
for frase in [
    "hola",
    "donde esta mi mudanza D2757CBE",
    "la pickup protege cosas fragiles",
    "receta de tacos",
]:
    print(frase, "→", modelo.predict([frase])[0])
