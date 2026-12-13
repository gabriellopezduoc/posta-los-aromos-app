import {interpolate, useCurrentFrame} from 'remotion';
import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

const cubierto = [
  'REG-01 a REG-04',
  'CA-05.4 y zona horaria',
  'Idempotencia y FIFO',
  'Auditoría y reportes',
  'Derivaciones clínicas',
  'Info pública de la posta',
];

const CountTests: React.FC = () => {
  const frame = useCurrentFrame();
  const value = Math.round(
    interpolate(frame, [6, 60], [0, 16], {
      extrapolateLeft: 'clamp',
      extrapolateRight: 'clamp',
    }),
  );
  return (
    <div style={{display: 'flex', alignItems: 'baseline', gap: 28}}>
      <div style={{fontSize: 190, fontWeight: 800, color: C.green, lineHeight: 1}}>{value}</div>
      <div style={{fontSize: 46, color: C.muted, lineHeight: 1.15}}>
        pruebas
        <br />
        <span style={{fontFamily: MONO, color: C.text}}>pytest -q</span>
      </div>
    </div>
  );
};

export const Calidad: React.FC = () => {
  return (
    <SceneShell
      eyebrow="Sprint 2 · Calidad"
      title="Todo queda trazado"
      subtitle="Matriz RF → HU → endpoint → test en docs/trazabilidad.md"
      accent={C.green}
      index={7}
    >
      <div style={{display: 'flex', flexDirection: 'column', gap: 28, height: '100%'}}>
        <CountTests />

        <div
          style={{
            display: 'grid',
            gridTemplateColumns: '1fr 1fr',
            gap: 14,
          }}
        >
          {cubierto.map((item, i) => (
            <FadeCard
              key={item}
              delay={20 + i * 5}
              accent={C.green}
              style={{padding: '16px 20px', fontSize: 30, display: 'flex', gap: 14, alignItems: 'center'}}
            >
              <span style={{color: C.green, fontSize: 34}}>✓</span>
              {item}
            </FadeCard>
          ))}
        </div>

        <FadeCard delay={58} accent={C.blue} style={{padding: '18px 22px', marginTop: 'auto'}}>
          <div style={{fontSize: 32}}>
            <span style={{color: C.blue, fontWeight: 800}}>Supabase</span> como fuente de datos + esquema
            mapeado en <span style={{fontFamily: MONO}}>app/models.py</span>
          </div>
        </FadeCard>
      </div>
    </SceneShell>
  );
};
