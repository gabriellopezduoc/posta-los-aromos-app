import {Easing, interpolate, useCurrentFrame} from 'remotion';
import {SceneShell} from '../components/SceneShell';
import {C, MONO} from '../theme';

const steps = [
  {n: '1', text: 'Login con RUT + password → token JWT'},
  {n: '2', text: 'Elegir especialidad, profesional y cupo'},
  {n: '3', text: 'Reservar con 12 h de anticipación'},
  {n: '4', text: 'Idempotency-Key evita horas duplicadas'},
  {n: '5', text: 'Confirmación y recordatorio según franja'},
  {n: '6', text: 'Sync offline con conflictos y alternativas'},
];

export const Flujo: React.FC = () => {
  const frame = useCurrentFrame();
  const grow = interpolate(frame, [10, 90], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: Easing.bezier(0.16, 1, 0.3, 1),
  });

  return (
    <SceneShell
      eyebrow="Sprint 2 · Flujo crítico"
      title="Así se reserva una hora"
      subtitle="Un recorrido completo, de la autenticación a la sincronización"
      accent={C.green}
      index={6}
    >
      <div style={{position: 'relative', height: '100%', paddingLeft: 96}}>
        <div
          style={{
            position: 'absolute',
            left: 34,
            top: 36,
            bottom: 36,
            width: 5,
            borderRadius: 3,
            background: C.line,
            overflow: 'hidden',
          }}
        >
          <div
            style={{
              height: `${grow * 100}%`,
              background: `linear-gradient(180deg, ${C.teal}, ${C.green})`,
            }}
          />
        </div>

        <div style={{display: 'flex', flexDirection: 'column', gap: 18}}>
          {steps.map((step, i) => {
            const p = interpolate(frame, [12 + i * 12, 32 + i * 12], [0, 1], {
              extrapolateLeft: 'clamp',
              extrapolateRight: 'clamp',
              easing: Easing.bezier(0.16, 1, 0.3, 1),
            });
            return (
              <div
                key={step.n}
                style={{
                  opacity: p,
                  translate: `${(1 - p) * 30}px 0`,
                  position: 'relative',
                  background: `linear-gradient(135deg, ${C.card}, ${C.bgSoft})`,
                  border: `2px solid ${C.line}`,
                  borderRadius: 22,
                  padding: '20px 24px',
                  fontSize: 34,
                }}
              >
                <div
                  style={{
                    position: 'absolute',
                    left: -78,
                    top: '50%',
                    translate: '0 -50%',
                    width: 56,
                    height: 56,
                    borderRadius: 28,
                    background: C.green,
                    color: C.bg,
                    fontFamily: MONO,
                    fontSize: 30,
                    fontWeight: 700,
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  {step.n}
                </div>
                {step.text}
              </div>
            );
          })}
        </div>
      </div>
    </SceneShell>
  );
};
