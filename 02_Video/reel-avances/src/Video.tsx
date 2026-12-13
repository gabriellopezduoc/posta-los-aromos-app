import type {Caption} from '@remotion/captions';
import {Audio} from '@remotion/media';
import {AbsoluteFill, staticFile} from 'remotion';
import {TransitionSeries, linearTiming} from '@remotion/transitions';
import {fade} from '@remotion/transitions/fade';
import {slide} from '@remotion/transitions/slide';
import {GlobalProgress} from './components/GlobalProgress';
import {Captions} from './components/Captions';
import {Intro} from './scenes/Intro';
import {Contexto} from './scenes/Contexto';
import {BaseDatos} from './scenes/BaseDatos';
import {Reglas} from './scenes/Reglas';
import {Api} from './scenes/Api';
import {Flujo} from './scenes/Flujo';
import {Calidad} from './scenes/Calidad';
import {Futuro} from './scenes/Futuro';
import {Cierre} from './scenes/Cierre';
import {SCENE_FRAMES, TRANSITION_FRAMES} from './timing';

const timing = () => linearTiming({durationInFrames: TRANSITION_FRAMES});

export const ReelVideo: React.FC = () => {
  return (
    <AbsoluteFill style={{backgroundColor: '#070D18'}}>
      <Audio src={staticFile('music/ambient.wav')} volume={0.18} />
      <Audio src={staticFile('audio/narracion.wav')} volume={1} />

      <TransitionSeries>
        <TransitionSeries.Sequence name="Intro" durationInFrames={SCENE_FRAMES.intro}>
          <Intro />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition presentation={fade()} timing={timing()} />

        <TransitionSeries.Sequence name="Contexto" durationInFrames={SCENE_FRAMES.contexto}>
          <Contexto />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition
          presentation={slide({direction: 'from-right'})}
          timing={timing()}
        />

        <TransitionSeries.Sequence
          name="Base de datos"
          durationInFrames={SCENE_FRAMES.baseDatos}
          style={{
            scale: 0.996
          }}
        >
          <BaseDatos />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition presentation={fade()} timing={timing()} />

        <TransitionSeries.Sequence name="Reglas" durationInFrames={SCENE_FRAMES.reglas}>
          <Reglas />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition
          presentation={slide({direction: 'from-right'})}
          timing={timing()}
        />

        <TransitionSeries.Sequence name="API" durationInFrames={SCENE_FRAMES.api}>
          <Api />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition presentation={fade()} timing={timing()} />

        <TransitionSeries.Sequence name="Flujo de reserva" durationInFrames={SCENE_FRAMES.flujo}>
          <Flujo />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition presentation={fade()} timing={timing()} />

        <TransitionSeries.Sequence name="Calidad" durationInFrames={SCENE_FRAMES.calidad}>
          <Calidad />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition
          presentation={slide({direction: 'from-bottom'})}
          timing={timing()}
        />

        <TransitionSeries.Sequence name="Futuro" durationInFrames={SCENE_FRAMES.futuro}>
          <Futuro />
        </TransitionSeries.Sequence>
        <TransitionSeries.Transition presentation={fade()} timing={timing()} />

        <TransitionSeries.Sequence name="Cierre" durationInFrames={SCENE_FRAMES.cierre}>
          <Cierre />
        </TransitionSeries.Sequence>
      </TransitionSeries>

      <GlobalProgress />

      <Captions
        captions={[
          {
            text: 'Buenas tardes. A continuación presento los avances de las dos primeras semanas del proyecto MediApp.',
            startMs: 0,
            endMs: 4800,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'El objetivo es dotar a la posta rural Los Aromos de una solución de agenda y atención continua.',
            startMs: 5120,
            endMs: 10180,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'El contexto es crítico: la conectividad en la zona es intermitente y la atención no puede detenerse.',
            startMs: 11020,
            endMs: 15880,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Además, los pacientes pueden tener representados,',
            startMs: 16260,
            endMs: 18700,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'derivaciones y controles que deben coordinarse.',
            startMs: 19280,
            endMs: 21460,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Por eso definimos una única fuente de datos: la API que hoy está en funcionamiento.',
            startMs: 22200,
            endMs: 26160,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Durante el primer sprint diseñamos la base de datos en Supabase.',
            startMs: 26960,
            endMs: 29740,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Modelamos la identidad: usuarios, padrón de pacientes, representados y roles.',
            startMs: 32250,
            endMs: 37470,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'También la agenda: especialidades, profesionales, bloques horarios y citas.',
            startMs: 37910,
            endMs: 41790,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Y la operación: auditoría, idempotencia, notificaciones y derivaciones.',
            startMs: 42680,
            endMs: 46640,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'El esquema real quedó mapeado en el ORM con políticas de seguridad.',
            startMs: 48090,
            endMs: 52570,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Sobre ese modelo implementamos las reglas de negocio.',
            startMs: 53450,
            endMs: 55830,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'El alta exige un RUT vigente en el padrón,',
            startMs: 58140,
            endMs: 60320,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'y la reserva al menos doce horas de anticipación.',
            startMs: 61590,
            endMs: 64210,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'También limitamos los representados activos a cinco por tutor.',
            startMs: 64610,
            endMs: 67530,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Quedaron definidos los tiempos de cancelación y aviso de inasistencia.',
            startMs: 68270,
            endMs: 71630,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'En el segundo sprint construimos la API funcional con FastAPI.',
            startMs: 71930,
            endMs: 75090,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Implementamos autenticación JWT propia y control por roles,',
            startMs: 76680,
            endMs: 81600,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'además de documentación en Swagger.',
            startMs: 81980,
            endMs: 83840,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Los endpoints cubren agenda, citas, representados, sincronización y reportes.',
            startMs: 84320,
            endMs: 88300,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'La información pública y la auditoría también quedaron expuestas.',
            startMs: 88760,
            endMs: 91600,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Trece módulos en total.',
            startMs: 93360,
            endMs: 94480,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'El flujo crítico comienza con el inicio de sesión y la selección de un cupo.',
            startMs: 94500,
            endMs: 100180,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'La reserva valida la anticipación y usa una clave',
            startMs: 101470,
            endMs: 104010,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'de idempotencia para evitar duplicados.',
            startMs: 104030,
            endMs: 105930,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Luego se confirma la hora y se programa el recordatorio según la franja horaria.',
            startMs: 106510,
            endMs: 110330,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Si no hay conexión, las solicitudes se encolan y se procesan con alternativas.',
            startMs: 111000,
            endMs: 115000,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'La calidad se verificó con dieciséis pruebas automatizadas.',
            startMs: 115980,
            endMs: 119460,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Cubren reglas de negocio, idempotencia, auditoría, reportes y derivaciones.',
            startMs: 120090,
            endMs: 124310,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'La trazabilidad entre requisitos, endpoints y pruebas está documentada.',
            startMs: 124650,
            endMs: 128170,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Para la siguiente etapa retomaremos el mockup que ya tenemos en Figma.',
            startMs: 129100,
            endMs: 132300,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'La aplicación se construirá en Flutter,',
            startMs: 132760,
            endMs: 134400,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'con una sola base de código para iOS, Android y web.',
            startMs: 135330,
            endMs: 138430,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Guardará datos en SQLite cifrado y sincronizará cuando vuelva la conexión.',
            startMs: 138450,
            endMs: 142610,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Todas las operaciones pasarán por la API, respetando el contrato ya definido.',
            startMs: 142890,
            endMs: 146690,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'El diseño aprobado será la guía visual, sin improvisaciones.',
            startMs: 147180,
            endMs: 150260,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'El próximo sprint estará dedicado a implementar esas pantallas.',
            startMs: 153940,
            endMs: 156880,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Después conectaremos la sincronización offline y realizaremos pruebas en dispositivo.',
            startMs: 158400,
            endMs: 162560,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Cerraremos con una demostración funcional del recorrido completo.',
            startMs: 163070,
            endMs: 166270,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Agradezco a mi equipo y a ustedes por revisar este avance.',
            startMs: 167670,
            endMs: 170950,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Quedo atento a sus observaciones.',
            startMs: 172480,
            endMs: 174140,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
          {
            text: 'Muchas gracias, profesor. Que tenga un buen día.',
            startMs: 174600,
            endMs: 176340,
            timestampMs: null,
            confidence: null,
            pageBreakAfter: true,
          },
        ] satisfies Caption[]}
      />
    </AbsoluteFill>
  );
};
