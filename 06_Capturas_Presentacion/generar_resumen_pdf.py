"""Genera el PDF de estudio para la presentacion (pincelada general + fotos)."""

from pathlib import Path

from PIL import Image as PILImage
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import (
    HRFlowable,
    Image,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

RAIZ = Path(r"C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos")
CAPTURAS = RAIZ / "06_Capturas_Presentacion"
SALIDA = CAPTURAS / "Resumen_Para_Estudiar_Presentacion.pdf"

VERDE = colors.HexColor("#2E5B3E")
VERDE_SUAVE = colors.HexColor("#E6F4EA")
GRIS = colors.HexColor("#44546A")
BORDE = colors.HexColor("#B9C4BB")

estilos = getSampleStyleSheet()
sTitulo = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=26, leading=30, textColor=VERDE, alignment=0)
sSub = ParagraphStyle("sub", parent=estilos["Normal"], fontSize=12, leading=16, textColor=GRIS)
sH1 = ParagraphStyle("h1", parent=estilos["Heading1"], fontSize=17, leading=21, textColor=VERDE, spaceBefore=14, spaceAfter=6)
sH2 = ParagraphStyle("h2", parent=estilos["Heading2"], fontSize=13.5, leading=17, textColor=VERDE, spaceBefore=10, spaceAfter=4)
sTxt = ParagraphStyle("txt", parent=estilos["Normal"], fontSize=11, leading=15.5, spaceAfter=5)
sPie = ParagraphStyle("pie", parent=estilos["Normal"], fontSize=9.5, leading=12, textColor=GRIS, alignment=1, spaceBefore=3, spaceAfter=10)
sCelda = ParagraphStyle("celda", parent=estilos["Normal"], fontSize=10.5, leading=14)
sCeldaB = ParagraphStyle("celdaB", parent=sCelda, fontName="Helvetica-Bold", textColor=colors.white)


def tabla(datos, anchos, encabezado=True):
    t = Table(datos, colWidths=anchos, repeatRows=1 if encabezado else 0)
    estilo = [
        ("GRID", (0, 0), (-1, -1), 0.5, BORDE),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 6),
        ("RIGHTPADDING", (0, 0), (-1, -1), 6),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]
    if encabezado:
        estilo += [("BACKGROUND", (0, 0), (-1, 0), VERDE)]
    t.setStyle(TableStyle(estilo))
    return t


def C(texto):
    return Paragraph(texto, sCelda)


def CB(texto):
    return Paragraph(texto, sCeldaB)


def foto(nombre, pie, ancho_mm=170):
    ruta = CAPTURAS / nombre
    with PILImage.open(ruta) as im:
        w, h = im.size
    ancho = ancho_mm * mm
    alto = ancho * h / w
    return [Image(str(ruta), width=ancho, height=alto), Paragraph(pie, sPie)]


def pie_pagina(canvas, doc):
    canvas.saveState()
    canvas.setFont("Helvetica", 8)
    canvas.setFillColor(GRIS)
    canvas.drawString(18 * mm, 12 * mm, "MediApp Los Aromos · Resumen de estudio para la presentación")
    canvas.drawRightString(A4[0] - 18 * mm, 12 * mm, f"Página {doc.page}")
    canvas.restoreState()


historia = []

# ------------------------------------------------------------------ portada
historia.append(Paragraph("MediApp Los Aromos", sTitulo))
historia.append(Paragraph("Resumen para estudiar la presentación — pincelada general del proyecto", sSub))
historia.append(Spacer(1, 4))
historia.append(HRFlowable(width="100%", thickness=1.2, color=VERDE))
historia.append(Spacer(1, 6))
historia.append(Paragraph(
    "<b>La presentación es una muestra de prototipo tipo pitch:</b> importa más explicar "
    "<b>cómo trabajamos, cómo decidimos y cómo priorizamos</b> que cada detalle técnico. "
    "Este resumen junta solo lo que cualquier integrante del equipo debería saber responder en "
    "30 segundos, más las fotos del programa funcionando en tablet y panel web.", sTxt))

historia.append(Paragraph("Ficha express (memoriza esto)", sH1))
historia.append(tabla([
    [CB("Dato"), CB("Respuesta corta")],
    [C("<b>¿Qué es?</b>"), C("Agenda digital para la Posta Rural Los Aromos, diseñada para funcionar <b>incluso sin internet</b>.")],
    [C("<b>Equipo</b>"), C("Gabriel López (Product Owner) · Dafne Pérez (Scrum Master) · Ricardo Aguirre y Maikel Rojas (Desarrollo).")],
    [C("<b>Metodología</b>"), C("Scrum en <b>3 sprints de 2 semanas</b>, con entregas funcionales (vertical slice) en cada sprint.")],
    [C("<b>API</b>"), C("<b>Python + FastAPI</b> (Swagger en /docs). Es la única fuente de datos.")],
    [C("<b>Base de datos</b>"), C("<b>PostgreSQL en Supabase</b>, con <b>20 tablas</b> (detalle abajo). SQLite solo para pruebas locales.")],
    [C("<b>App</b>"), C("<b>Flutter/Dart</b>: un solo código para Android, iOS y web. APK Android ya compilado y probado en tablet.")],
    [C("<b>Panel web</b>"), C("HTML/CSS/JS en un archivo (`05_Web/`), para el personal de salud (reportes, auditoría, registro de asistencia).")],
    [C("<b>Endpoints</b>"), C("<b>58 rutas</b> (63 operaciones) en la API.")],
    [C("<b>Pruebas</b>"), C("27 API (pytest) + 47 app (Flutter) = <b>74 automatizadas</b>, + 3 de contrato contra la API real.")],
], [42 * mm, 128 * mm]))

historia.append(Paragraph("El problema y la solución en 30 segundos", sH1))
historia.append(Paragraph(
    "<b>Problema:</b> en la zona rural, pedir una hora médica significa viajar horas, hacer filas y "
    "cruzar los dedos para que haya señal; la conectividad es intermitente y la atención no puede detenerse.", sTxt))
historia.append(Paragraph(
    "<b>Solución:</b> una app para pacientes/cuidadores y un panel web para el equipo, conectados por una "
    "única API. Si se corta internet, la solicitud queda guardada cifrada como <b>propuesta</b> (nunca como "
    "reserva falsa) y se sincroniza sola al volver la conexión; la reserva solo queda firme al confirmar "
    "con un <b>código SMS de 6 dígitos</b>.", sTxt))

# ------------------------------------------------------------------ BD
historia.append(Paragraph("La base de datos (pregunta clásica)", sH1))
historia.append(Paragraph(
    "<b>PostgreSQL alojado en Supabase, con 20 tablas.</b> Frase para la respuesta: "
    "“cuatro de identidad, seis de agenda y citas, cinco de operación/soporte y cinco clínicas/de información”.", sTxt))
historia.append(tabla([
    [CB("Grupo"), CB("Tablas"), CB("Para qué")],
    [C("<b>Identidad (4)</b>"), C("roles · usuarios · pacientes · representados"), C("Quiénes entran: paciente, cuidador, personal de salud y admin; y a quiénes representan.")],
    [C("<b>Agenda y citas (6)</b>"), C("especialidades · profesionales · plantillas_agenda · bloques_horarios · citas · otp_citas"), C("Los cupos, las horas y el código de confirmación.")],
    [C("<b>Operación (5)</b>"), C("idempotencia · solicitudes_diferidas · notificaciones · inasistencia_avisos · logs_auditoria"), C("Cola offline sin duplicados, avisos y el registro de auditoría.")],
    [C("<b>Clínico e info (5)</b>"), C("derivaciones · controles_cronicos · info_posta · rondas_medicas · contactos_emergencia"), C("Seguimiento clínico e información pública de la posta.")],
], [38 * mm, 66 * mm, 66 * mm]))
historia.append(Paragraph(
    "Roles en la DB: <b>paciente, cuidador, administrativo y médico</b> (la API los mapea a PACIENTE, FAMILIAR, SALUD "
    "y ADMIN). Datos de demostración: 4 usuarios y 6 RUT del padrón simulado.", sTxt))

# ------------------------------------------------------------------ metodología
historia.append(Paragraph("Cómo trabajamos: Scrum, reuniones y sprints", sH1))
historia.append(Paragraph("Roles", sH2))
historia.append(tabla([
    [CB("Rol"), CB("Quién"), CB("Qué hace (en simple)")],
    [C("<b>Product Owner</b>"), C("Gabriel López"), C("Define y prioriza el backlog con el stakeholder; decide qué entra a cada sprint.")],
    [C("<b>Scrum Master</b>"), C("Dafne Pérez"), C("Facilita las ceremonias, protege el proceso y ayuda a destrabar impedimentos.")],
    [C("<b>Development Team</b>"), C("Ricardo Aguirre · Maikel Rojas"), C("Diseña, construye y prueba API, app, panel y documentación.")],
], [42 * mm, 48 * mm, 80 * mm]))

historia.append(Paragraph("Reuniones: cuáles, cuándo y para qué", sH2))
historia.append(tabla([
    [CB("Ceremonia"), CB("Cuándo / cuánto"), CB("Para qué nos sirvió")],
    [C("<b>Sprint Planning</b>"), C("Inicio de cada sprint"), C("Elegir y estimar las historias comprometidas (en puntos de historia).")],
    [C("<b>Daily Scrum</b>"), C("Lunes a viernes, 15 min por chat"), C("Tres preguntas: ¿qué hice?, ¿qué haré?, ¿qué impedimentos tengo?")],
    [C("<b>Sprint Review</b>"), C("Cierre de cada sprint, con el stakeholder"), C("Demo funcional; aquí el stakeholder nos pidió reforzar la confirmación con código (nació HU-04C).")],
    [C("<b>Retrospectiva</b>"), C("Cierre de cada sprint, equipo"), C("Qué mejorar: en la del Sprint 1 acordamos entregar cada historia completa (UI + API + datos).")],
], [42 * mm, 48 * mm, 80 * mm]))

historia.append(Paragraph("Cómo dividimos el trabajo en sprints", sH2))
historia.append(tabla([
    [CB("Sprint"), CB("Foco"), CB("Entregable visible")],
    [C("<b>1</b>"), C("Cimientos: modelo de datos y reglas"), C("ERS, esquema en Supabase, reglas de negocio REG-01 a REG-04 diseñadas.")],
    [C("<b>2</b>"), C("API funcional"), C("FastAPI con autenticación, agenda, citas, sync, reportes (JSON/CSV) e info pública documentada en Swagger.")],
    [C("<b>3</b> <i>(01 al 15/12)</i>"), C("Producto completo + feedback"), C("Confirmación OTP (HU-04C), app Flutter offline, panel web con reportes PDF y registro de asistencia, reel y pruebas en tablet real.")],
], [30 * mm, 52 * mm, 88 * mm]))
historia.append(Paragraph(
    "Referencia de capacidad: <b>18–20 puntos por sprint</b>. El Sprint 3 iba en 20 SP y sumó HU-04C (+3 SP = <b>23 SP</b>); "
    "si un impedimento externo aparecía, <b>HU-10 (reportes)</b> era la primera candidata a postergarse para volver a 18 SP.", sTxt))
historia.append(Paragraph(
    "<b>Vertical slice:</b> acuerdo desde la retrospectiva del Sprint 1 — cada historia se entrega completa "
    "(pantalla + lógica + datos + servidor), no por capas sueltas. Por eso cada sprint termina con algo demostrable.", sTxt))

historia.append(Paragraph("¿Cómo elegíamos qué priorizar?", sH2))
historia.append(Paragraph(
    "1) <b>Primero el flujo crítico:</b> reservar una hora (también sin conexión) antes que cualquier función accesoria. "
    "2) <b>Feedback del stakeholder en las Review:</b> lo que pidió tras el Sprint 2 (confirmación con código OTP) "
    "entró al Sprint 3 aunque desordenara el plan inicial. "
    "3) <b>Criterio “Definition of Ready”</b> para que una historia entre al sprint: criterios de aceptación verificables, "
    "dependencias identificadas, estimación <b>menor a 8 puntos</b>, datos/endpoints disponibles y pantalla definida. "
    "4) <b>Impedimentos externos primero en la lista de riesgo:</b> lo que dependía de la red pública (HU-08A) se construyó "
    "con contrato interno simulado para no bloquear al equipo.", sTxt))
historia.append(Paragraph(
    "Para cerrar una historia usamos la <b>Definition of Done</b>: modal offline correcto, cola cifrada, código OTP recibido "
    "e ingresable, cupo confirmado, auditoría completa y pruebas automatizadas en verde.", sTxt))

# ------------------------------------------------------------------ fotos app
historia.append(Paragraph("El programa funcionando (fotos reales en tablet)", sH1))
historia.append(Paragraph(
    "App Flutter en una Samsung Tab S6 Lite, conectada por USB a la API del PC (el router aísla los Wi-Fi entre "
    "dispositivos, por eso la prueba de campo usa cable + `adb reverse`).", sTxt))
for nombre, pie in [
    ("movil-01-login.png", "Login con RUT + contraseña (sesión segura con token)."),
    ("movil-02-agenda.png", "Agenda con cupos reales, filtros por fecha y especialidad."),
    ("movil-03-reserva-motivo.png", "Al reservar, la app pide el motivo de la consulta."),
    ("movil-04-mis-horas.png", "Mis horas con los estados reales de las pruebas: Atendida / Cancelada / Inasistencia."),
    ("movil-05-seguimiento.png", "Derivación creada en el momento: “CESFAM de la comuna · Estado: Solicitada”."),
    ("movil-06-informacion.png", "Información pública: ficha de la posta, ronda El Almendro, SAMU 131 y Bomberos 132."),
]:
    historia.extend(foto(nombre, pie))

# ------------------------------------------------------------------ panel
historia.append(Paragraph("El panel web (personal de salud)", sH1))
historia.append(Paragraph(
    "Los reportes quedaron <b>fuera de la app del paciente</b> y viven en el panel web (HTML de un solo archivo "
    "en `05_Web/`): reporte de asistencia con descarga CSV/PDF, registro de atención por profesional y auditoría.", sTxt))
for nombre, pie in [
    ("panel-01-login.png", "Login del panel (cuenta ADMIN demo)."),
    ("panel-02-reportes-y-registro.png", "Reporte HU-10: 40 % de asistencia, sobre la línea base del 33 %; registro con badges ATENDIDO / CANCELADO / INASISTENCIA."),
    ("panel-03-auditoria-y-agenda.png", "Auditoría real: LOGIN, RESERVAR_HORA, SYNC, CONFIRMAR_CON_CODIGO, MARCAR_ATENDIDA, CREAR_DERIVACION…"),
]:
    historia.extend(foto(nombre, pie, ancho_mm=155))

# ------------------------------------------------------------------ arquitectura + reglas
historia.append(Paragraph("Arquitectura en pincelada (diagrama en palabras)", sH1))
historia.append(tabla([
    [CB("Pieza"), CB("Tecnología"), CB("Rol en una frase")],
    [C("<b>App móvil/tablet</b>"), C("Flutter (Dart)"), C("Paciente y cuidador; funciona offline con cola cifrada.")],
    [C("<b>API</b>"), C("Python + FastAPI"), C("Única fuente de datos: valida reglas, autentica (JWT) y audita todo.")],
    [C("<b>Base de datos</b>"), C("PostgreSQL (Supabase)"), C("20 tablas; políticas RLS en tablas sensibles.")],
    [C("<b>Panel web</b>"), C("HTML/CSS/JS"), C("Gestión del personal: reportes, asistencia, auditoría.")],
    [C("<b>Video</b>"), C("TypeScript + Remotion"), C("Reel académico y reel para inversionistas con narración automática.")],
], [40 * mm, 42 * mm, 88 * mm]))
historia.append(Paragraph(
    "Flujo offline en una frase: sin conexión la solicitud se guarda <b>cifrada como propuesta</b>; al volver, se "
    "sincroniza en orden (FIFO) con clave de idempotencia (sin duplicados) y recién ahí parte el código OTP.", sTxt))

historia.append(Paragraph("Reglas de negocio en lenguaje simple", sH1))
historia.append(tabla([
    [CB("Regla"), CB("Qué significa")],
    [C("<b>REG-01</b>"), C("Solo se registra quien está en el padrón de la posta (RUT vigente).")],
    [C("<b>REG-02</b>"), C("Reservar con al menos <b>12 horas</b> de anticipación.")],
    [C("<b>REG-03</b>"), C("Cancelar con menos de <b>2 horas</b> no se puede: hay que avisar inasistencia (y el cupo se libera).")],
    [C("<b>REG-04</b>"), C("Máximo <b>5 representados</b> activos por cuidador.")],
    [C("<b>RF-12 / OTP</b>"), C("La hora nace <i>pendiente</i>; solo el código SMS/correo (6 dígitos, 10 min, 3 intentos) la deja <b>confirmada</b>.")],
    [C("<b>CA-05.4</b>"), C("Entre 12 y 24 h de anticipación se agenda, pero sin recordatorio automático.")],
], [32 * mm, 138 * mm]))

# ------------------------------------------------------------------ Q&A
historia.append(Paragraph("Preguntas rápidas que podría hacer el profesor", sH1))
qa = [
    ("¿Cuántas tablas tiene la BD?", "20, en cuatro grupos: identidad, agenda/citas, operación y clínico/info."),
    ("¿Qué lenguaje usa la API?", "Python, con el framework FastAPI (documentación automática en /docs)."),
    ("¿Y la app?", "Dart con Flutter: un solo código sirve para Android, iOS y web."),
    ("¿Qué base de datos usan?", "PostgreSQL en Supabase. SQLite solo quedó para pruebas locales."),
    ("¿Cuántos endpoints tiene la API?", "58 rutas (63 operaciones), con Swagger en /docs."),
    ("¿Cuánto dura un sprint? ¿Cada cuánto se reúnen?", "2 semanas. Daily de 15 min lunes a viernes por chat; Planning al inicio y Review/Retro al cierre con el stakeholder."),
    ("¿Quién es el PO y quién el SM?", "Gabriel López (PO) y Dafne Pérez (SM); Ricardo y Maikel desarrollan."),
    ("¿Cómo priorizan el backlog?", "Por el flujo crítico y el feedback en las Review; toda historia debe pasar la Definition of Ready (CA verificables, < 8 puntos, datos y pantalla definidos)."),
    ("¿Por qué nace HU-04C del OTP?", "En la Review del Sprint 2 el stakeholder pidió que ninguna reserva offline se creyera confirmada sin verificar el cupo con un código."),
    ("¿Qué pasa sin internet?", "La solicitud queda cifrada como propuesta y se sincroniza sola al volver la conexión, sin duplicados."),
    ("¿Qué pasa si el cupo se ocupó mientras estaba offline?", "Al sincronizar se devuelve CONFLICTO con cupos alternativos y <b>no</b> se envía el código."),
    ("¿Cuántas pruebas tienen?", "74 automatizadas (27 de API + 47 de app) y 3 de contrato contra la API real; cada requisito está trazado a una prueba."),
    ("¿Cuál fue la mayor dificultad?", "Trabajar offline-first y alinear la API al esquema real de Supabase; al probar en tablet apareció un bug de tipos hora que en SQLite no se notaba — y se corrigió."),
    ("¿Está terminado el producto?", "No: es un prototipo funcional. Faltan proveedor SMS real, HTTPS/firma de publicación e iOS; están identificados en el backlog."),
    ("¿Por qué los reportes no están en la app?", "Son para el personal de salud, no para el paciente; viven en el panel web con descarga CSV/PDF."),
]
historia.append(tabla(
    [[CB("Pregunta"), CB("Respuesta corta")]] +
    [[C(f"<b>{p}</b>"), C(r)] for p, r in qa],
    [62 * mm, 108 * mm]))

historia.append(Paragraph("Demo en 1 minuto (orden para practicar)", sH1))
historia.append(Paragraph(
    "1) Login paciente demo → 2) Agenda: reservar un cupo → código SMS → <b>Confirmada</b> → "
    "3) Modo avión: reservar otro → modal → “Continuar como propuesta” → 4) Vuelve la conexión: "
    "sincroniza sola → OTP → Confirmada en Mis horas → 5) Panel web ADMIN: marcarla <b>atendida</b> "
    "y descargar el <b>PDF</b> del reporte. Si algo falla en vivo: usar las fotos de esta carpeta en el mismo orden.", sTxt))
historia.append(Spacer(1, 4))
historia.append(HRFlowable(width="100%", thickness=0.6, color=BORDE))
historia.append(Paragraph(
    "Fuentes internas: ERS v4.0, `03_API/docs/sprint3.md`, `03_API/docs/trazabilidad.md`, "
    "`04_Aplicacion_Movil/PLAN.md`, capturas en `06_Capturas_Presentacion/` y repo "
    "github.com/gabriellopezduoc/posta-los-aromos-app.", sPie))

doc = SimpleDocTemplate(
    str(SALIDA), pagesize=A4,
    leftMargin=18 * mm, rightMargin=18 * mm, topMargin=16 * mm, bottomMargin=16 * mm,
    title="MediApp Los Aromos — Resumen para estudiar la presentación",
    author="Equipo MediApp (RQY1101)",
)
doc.build(historia, onFirstPage=pie_pagina, onLaterPages=pie_pagina)
print("PDF generado:", SALIDA, f"({SALIDA.stat().st_size // 1024} KB)")
