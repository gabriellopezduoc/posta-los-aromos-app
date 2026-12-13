import {Fragment} from 'react';
import type {Caption} from '@remotion/captions';
import {Audio} from '@remotion/media';
import {AbsoluteFill, staticFile} from 'remotion';
import {TransitionSeries, linearTiming} from '@remotion/transitions';
import {fade} from '@remotion/transitions/fade';
import {Captions} from '../components/Captions';
import {GlobalProgress} from '../components/GlobalProgress';
import {C} from '../theme';
import {
  InvAgenda,
  InvCierre,
  InvOffline,
  InvOtp,
  InvPanel,
  InvProblema,
  InvSeguimiento,
  InvSolucion,
  InvValidacion,
} from './EscenasInv';
import {ESCENAS_INV, SUBTITULOS_INV} from './timing';

const COMPONENTES: Record<string, React.FC> = {
  problema: InvProblema,
  solucion: InvSolucion,
  agenda: InvAgenda,
  offline: InvOffline,
  otp: InvOtp,
  seguimiento: InvSeguimiento,
  panel: InvPanel,
  validacion: InvValidacion,
  cta: InvCierre,
};

const CAPTIONS: Caption[] = SUBTITULOS_INV.map((s) => ({
  text: s.text,
  startMs: s.startMs,
  endMs: s.endMs,
  timestampMs: null,
  confidence: null,
  pageBreakAfter: true,
}));

/**
 * Reel publicitario para inversionistas/clientes: resumen del producto
 * completo (agenda, offline, OTP, seguimiento, panel web y validacion),
 * con narracion automatica por escena (edge-tts, ver scripts/).
 */
export const ReelInversionistas: React.FC = () => {
  return (
    <AbsoluteFill style={{backgroundColor: C.bg}}>
      <Audio src={staticFile('music/ambient.wav')} volume={0.14} loop />
      <TransitionSeries>
        {ESCENAS_INV.map((escena, indice) => {
          const Componente = COMPONENTES[escena.id];
          return (
            <Fragment key={escena.id}>
              <TransitionSeries.Sequence
                key={escena.id}
                name={escena.id}
                durationInFrames={escena.frames}
              >
                <Audio src={staticFile(escena.audio)} volume={1} />
                {Componente ? <Componente /> : null}
              </TransitionSeries.Sequence>
              {indice < ESCENAS_INV.length - 1 ? (
                <TransitionSeries.Transition
                  key={`${escena.id}-transicion`}
                  presentation={fade()}
                  timing={linearTiming({durationInFrames: 15})}
                />
              ) : null}
            </Fragment>
          );
        })}
      </TransitionSeries>
      <GlobalProgress />
      <Captions captions={CAPTIONS} />
    </AbsoluteFill>
  );
};
