// Generado por scripts/generar_narracion.py (edge-tts, voz es-CL-CatalinaNeural).
// No editar a mano: regenerar con el script si cambia el guion.

export interface EscenaInv {
  readonly id: string;
  readonly audio: string;
  readonly frames: number;
}

export const ESCENAS_INV: readonly EscenaInv[] = [
  {id: 'problema', audio: 'audio/inversionistas/escena-01-problema.mp3', frames: 407},
  {id: 'solucion', audio: 'audio/inversionistas/escena-02-solucion.mp3', frames: 429},
  {id: 'agenda', audio: 'audio/inversionistas/escena-03-agenda.mp3', frames: 401},
  {id: 'offline', audio: 'audio/inversionistas/escena-04-offline.mp3', frames: 481},
  {id: 'otp', audio: 'audio/inversionistas/escena-05-otp.mp3', frames: 345},
  {id: 'seguimiento', audio: 'audio/inversionistas/escena-06-seguimiento.mp3', frames: 286},
  {id: 'panel', audio: 'audio/inversionistas/escena-07-panel.mp3', frames: 477},
  {id: 'validacion', audio: 'audio/inversionistas/escena-08-validacion.mp3', frames: 425},
  {id: 'cta', audio: 'audio/inversionistas/escena-09-cta.mp3', frames: 284},
];

export const TRANSICION_INV = 15;

export const TOTAL_FRAMES_INV =
  ESCENAS_INV.reduce((a, e) => a + e.frames, 0) - (ESCENAS_INV.length - 1) * TRANSICION_INV;

export interface SubtituloInv {
  readonly text: string;
  readonly startMs: number;
  readonly endMs: number;
}

export const SUBTITULOS_INV: readonly SubtituloInv[] = [
  {text: 'En la zona rural, pedir una hora médica todavía significa viajar horas, hacer filas… y cruzar los dedos para que haya señal.', startMs: 100, endMs: 7930},
  {text: 'La conectividad es intermitente.', startMs: 7880, endMs: 10428},
  {text: 'La atención no puede detenerse.', startMs: 10428, endMs: 12857},
  {text: 'Presentamos MediApp Los Aromos: la agenda digital de la posta rural, pensada para funcionar incluso sin conexión.', startMs: 13157, endMs: 20214},
  {text: 'Una sola aplicación para pacientes y cuidadores.', startMs: 20164, endMs: 23509},
  {text: 'Una sola API como única fuente de datos.', startMs: 23509, endMs: 26640},
  {text: 'Reservar toma segundos: elige tu hora con anticipación, suma hasta cinco representados por cuidador, y recibe recordatorios automáticos.', startMs: 26940, endMs: 35794},
  {text: 'Reglas claras, sin filas ni llamadas perdidas.', startMs: 35744, endMs: 39506},
  {text: 'Se corta internet?', startMs: 39806, endMs: 41565},
  {text: 'Tu solicitud queda guardada cifrada como propuesta, nunca como reserva falsa.', startMs: 41515, endMs: 46563},
  {text: 'Cuando vuelve la conexión, se sincroniza sola, en orden, sin duplicados… y si el cupo ya no está, te ofrecemos alternativas.', startMs: 46563, endMs: 55015},
  {text: 'Y ojo: nada queda reservado hasta que confirmas con un código SMS de seis dígitos.', startMs: 55315, endMs: 61419},
  {text: 'Cero reservas fantasma.', startMs: 61369, endMs: 63512},
  {text: 'Cero cupos bloqueados por error.', startMs: 63512, endMs: 66001},
  {text: 'Derivaciones a la red de salud, controles crónicos periódicos, rondas médicas y contactos de emergencia: todo coordinado en un solo lugar.', startMs: 66301, endMs: 75024},
  {text: 'Para el equipo de la posta, un panel web con la agenda diaria, auditoría completa y reportes de asistencia en CSV y PDF.', startMs: 75324, endMs: 83512},
  {text: 'Resultados medidos contra una línea base del treinta y tres por ciento.', startMs: 83462, endMs: 87854},
  {text: 'Lo que no se mide, no mejora.', startMs: 87854, endMs: 90414},
  {text: 'Esto no es una maqueta: es un prototipo funcionando, probado hoy en una tablet real, con el flujo offline verificado de principio a fin.', startMs: 90714, endMs: 98949},
  {text: 'Más de setenta pruebas automatizadas, y cada requisito trazado hasta su prueba.', startMs: 98899, endMs: 104066},
  {text: 'La salud rural no puede depender de la señal.', startMs: 104366, endMs: 107542},
  {text: 'MediApp Los Aromos está listo para pilotar en una posta real.', startMs: 107492, endMs: 111432},
  {text: 'Conversemos.', startMs: 111432, endMs: 113016},
];
