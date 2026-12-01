---
# yaml-language-server: $schema=schemas\page.schema.json
Object type:
    - Page
Creation date: "2026-12-01T02:25:59Z"
Created by:
    - 'Richard '
Emoji: "\U0001F4DC"
id: bafyreicz7nvl6r2djmrizx7kbt6rrc2orv3a5gxduovdr4pw5kbmmb4mpu
---
# Multiplataforma github actions   
# Centralización de la configuración de GitHub Actions   
Para evitar la proliferación de carpetas y archivos nativos en mi repositorio, y para facilitar la gestión del flujo de trabajo, he centralizado toda la configuración en un único archivo `.yml` en la carpeta `.github/workflows/multiplataforma.yml`.   
# Ejecución de jobs independientes   
Dentro de este archivo, se definen varios jobs independientes para cada plataforma, que se ejecutan en la nube y generan los archivos nativos durante la compilación. Para esto, se utilizan las siguientes acciones y librerías:   
- Acciones de GitHub:   
- `actions/checkout@v4`: Descarga el código fuente del repositorio en la máquina virtual.   
- `subosito/flutter-action@v2`: Instala el SDK de Flutter (stable) y Dart.   
- `actions/upload-artifact@v4`: Guarda y publica los compilados finales de cada sistema operativo en la pestaña Artifacts.   
- Librerías y entornos por plataforma:   
- Android (en una máquina Ubuntu): Instala Java 17 - Temurin, Android SDK y Gradle.   
- Escritorio Windows (en una máquina Windows): Instala Visual Studio Build Tools (C++) y CMake.   
- Escritorio Linux (en una máquina Ubuntu): Instala clang, cmake, ninja-build, pkg-config y libgtk-3-dev.   
- Ecosistema Apple (en una máquina macOS): Instala Xcode, Command Line Tools, CocoaPods y certificados .p12 y perfiles .mobileprovision.   
   
De esta manera, se garantiza la ejecución correcta de cada plataforma en un único archivo de configuración.   
