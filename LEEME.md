# DJ Music Pro / HARDFMO — versión Flutter

Port de tu app de Godot (DJMusicProGodot v3.3) a Flutter. Solo Android.

## Cómo compilarla (en tu PC)
1. Instala Flutter (https://docs.flutter.dev/get-started/install) y deja `flutter doctor` sin errores de Android.
2. Abre una terminal dentro de esta carpeta y ejecuta **una sola vez**:
   - Windows: `preparar.bat`
   - Linux/Mac: `./preparar.sh`
   (crea la carpeta `android/`, pone el manifiesto con el servicio de música y el icono HARDFMO).
3. Con el teléfono conectado: `flutter run`
4. APK para instalar: `flutter build apk --release`
   → queda en `build/app/outputs/flutter-apk/app-release.apk`

## Qué ya está pasado
- Buscar música en todo el almacenamiento (Music, Download, Telegram, WhatsApp, Bluetooth, SD...) con caché y lectura de etiquetas ID3 y carátulas.
- Reproductor: play/pausa, anterior/siguiente, barra, aleatorio, repetir, favoritas.
- Mi Música: Canciones, Favoritas, Más escuchadas, Artistas, Álbumes, Listas; búsqueda; menú por canción.
- Más escuchadas (por segundos escuchados + empujón a favoritas) y botón Reproducir.
- Preescucha: búsqueda, "Ampliar lista", volumen de preescucha, "Cambiar canción principal" (con fundido) y "Pasar directo".
- Mezcla automática: fundido de N segundos (3 a 20), sonido del sampler al empezar, "Mezclar ahora", **Detener mezcla** (botón rojo flotante y en la página).
- Sampler: 12 pads con tus sonidos; mantén pulsado para poner otro sonido.
- Sacudir para cambiar canción (derecha/izquierda, invertir, sensibilidad).
- Cola de pedidos (modo pedidos, subir, bajar, quitar, vaciar).
- Segundo plano con pantalla apagada y notificación con anterior / pausa / siguiente (servicio de audio_service). La mezcla sigue funcionando con la pantalla apagada porque corre dentro de ese servicio.
- Caducidad cada 60 días (`buildDate` y `validDays` en `lib/main.dart`).

## Todavía NO está pasado
Voz robótica (TTS), guardar y compartir audio, ecualizador, pantalla de reportes/estadísticas semanales, bloqueo de pantalla, visualizador de espectro y el aviso de reloj atrasado. Sacudir con la pantalla apagada tampoco (Android suele pausar el sensor).

## Nota
Esta versión se escribió sin poder compilarla aquí (no hay Flutter en mi entorno), así que si `flutter run` muestra algún error, mándame el texto del error y lo corrijo.
