# Guion de narración — Reel de avances

Regístrate leyendo **exactamente** el texto que aparece en los subtítulos. El ritmo está calculado para 3:00 minutos. Tono: formal, pausado y claro.

> Este guion fue la referencia para grabar. Las grabaciones ya fueron procesadas y los subtítulos de `src/Video.tsx` se recalcularon a partir de esos audios reales.

| Tiempo | Texto |
|---|---|
| 0:00 | Buenas tardes. A continuación presento los avances de las dos primeras semanas del proyecto MediApp. |
| 0:05 | El objetivo es dotar a la posta rural Los Aromos de una solución de agenda y atención continua. |
| 0:11 | El contexto es crítico: la conectividad en la zona es intermitente y la atención no puede detenerse. |
| 0:17 | Además, los pacientes pueden tener representados, |
| 0:20 | derivaciones y controles que deben coordinarse. |
| 0:23 | Por eso definimos una única fuente de datos: la API que hoy está en funcionamiento. |
| 0:29 | Durante el primer sprint diseñamos la base de datos en Supabase. |
| 0:34 | Modelamos la identidad: usuarios, padrón de pacientes, representados y roles. |
| 0:40 | También la agenda: especialidades, profesionales, bloques horarios y citas. |
| 0:46 | Y la operación: auditoría, idempotencia, notificaciones y derivaciones. |
| 0:51 | El esquema real quedó mapeado en el ORM con políticas de seguridad. |
| 0:56 | Sobre ese modelo implementamos las reglas de negocio. |
| 1:01 | El alta exige un RUT vigente en el padrón, |
| 1:03 | y la reserva al menos doce horas de anticipación. |
| 1:06 | También limitamos los representados activos a cinco por tutor. |
| 1:10 | Quedaron definidos los tiempos de cancelación y aviso de inasistencia. |
| 1:13 | En el segundo sprint construimos la API funcional con FastAPI. |
| 1:18 | Implementamos autenticación JWT propia y control por roles, |
| 1:20 | además de documentación en Swagger. |
| 1:23 | Los endpoints cubren agenda, citas, representados, sincronización y reportes. |
| 1:28 | La información pública y la auditoría también quedaron expuestas. |
| 1:32 | Trece módulos en total. |
| 1:35 | El flujo crítico comienza con el inicio de sesión y la selección de un cupo. |
| 1:40 | La reserva valida la anticipación y usa una clave |
| 1:43 | de idempotencia para evitar duplicados. |
| 1:45 | Luego se confirma la hora y se programa el recordatorio según la franja horaria. |
| 1:50 | Si no hay conexión, las solicitudes se encolan y se procesan con alternativas. |
| 1:55 | La calidad se verificó con dieciséis pruebas automatizadas. |
| 1:59 | Cubren reglas de negocio, idempotencia, auditoría, reportes y derivaciones. |
| 2:04 | La trazabilidad entre requisitos, endpoints y pruebas está documentada. |
| 2:08 | Para la siguiente etapa retomaremos el mockup que ya tenemos en Figma. |
| 2:13 | La aplicación se construirá en Flutter, |
| 2:15 | con una sola base de código para iOS, Android y web. |
| 2:18 | Guardará datos en SQLite cifrado y sincronizará cuando vuelva la conexión. |
| 2:22 | Todas las operaciones pasarán por la API, respetando el contrato ya definido. |
| 2:27 | El diseño aprobado será la guía visual, sin improvisaciones. |
| 2:34 | El próximo sprint estará dedicado a implementar esas pantallas. |
| 2:38 | Después conectaremos la sincronización offline y realizaremos pruebas en dispositivo. |
| 2:43 | Cerraremos con una demostración funcional del recorrido completo. |
| 2:48 | Agradezco a mi equipo y a ustedes por revisar este avance. |
| 2:52 | Quedo atento a sus observaciones. |

## Consejos de grabación

- Usa micrófono de diadema o uno de condensador a 15–20 cm, con filtro pop si tienes.
- Graba en una habitación silenciosa, sin reverberación fuerte; evita ventiladores y teclado.
- Habla a un ritmo constante. No apresures los últimos 30 segundos.
- Deja una pausa breve entre frases; los subtítulos ya tienen espacios para eso.
- Exporta a WAV o MP3 a 48 kHz y guarda el archivo como `public/audio/narracion.wav`.
- Si tu grabación queda un poco más larga o corta, dime cuántos segundos y reajusto los tiempos de los subtítulos.
