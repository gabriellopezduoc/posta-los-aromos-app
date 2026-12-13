import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

const items = [
  {
    n: '01',
    accent: C.teal,
    title: 'Conectividad intermitente',
    text: 'La posta rural necesita seguir operando aun sin señal.',
  },
  {
    n: '02',
    accent: C.blue,
    title: 'Agenda y representados',
    text: 'Citas, tutores, derivaciones y controles en un mismo lugar.',
  },
  {
    n: '03',
    accent: C.yellow,
    title: 'Una sola fuente de datos',
    text: 'La API es el contrato único para web y futura app móvil.',
  },
];

export const Contexto: React.FC = () => {
  return (
    <SceneShell
      eyebrow="El punto de partida"
      title="El problema que atacamos"
      subtitle="Servicio de salud rural con necesidades offline y trazabilidad"
      accent={C.blue}
      index={2}
    >
      <div style={{display: 'flex', flexDirection: 'column', gap: 24}}>
        {items.map((item, i) => (
          <FadeCard key={item.n} delay={i * 12} accent={item.accent}>
            <div style={{display: 'flex', alignItems: 'center', gap: 24}}>
              <div
                style={{
                  fontFamily: MONO,
                  fontSize: 46,
                  fontWeight: 700,
                  color: item.accent,
                  minWidth: 90,
                }}
              >
                {item.n}
              </div>
              <div>
                <div style={{fontSize: 46, fontWeight: 800}}>{item.title}</div>
                <div style={{marginTop: 8, fontSize: 34, color: C.muted, lineHeight: 1.25}}>
                  {item.text}
                </div>
              </div>
            </div>
          </FadeCard>
        ))}
      </div>
    </SceneShell>
  );
};
