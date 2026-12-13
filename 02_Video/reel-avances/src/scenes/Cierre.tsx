import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

const roadmap = [
  {n: '01', text: 'Implementar las pantallas del mockup', accent: C.pink},
  {n: '02', text: 'Conectar la API y la sincronización offline', accent: C.teal},
  {n: '03', text: 'Pruebas en dispositivo y demo final', accent: C.yellow},
];

export const Cierre: React.FC = () => {
  return (
    <SceneShell
      eyebrow="Cierre"
      title="Lo que sigue"
      subtitle="Seguimos el diseño ya aprobado, sin cambiar el contrato de datos"
      accent={C.pink}
      index={9}
    >
      <div style={{display: 'flex', flexDirection: 'column', gap: 22, height: '100%'}}>
        {roadmap.map((item, i) => (
          <FadeCard
            key={item.n}
            delay={i * 14}
            accent={item.accent}
            style={{padding: '24px 26px', display: 'flex', alignItems: 'center', gap: 24}}
          >
            <div style={{fontFamily: MONO, fontSize: 44, color: item.accent, fontWeight: 700}}>
              {item.n}
            </div>
            <div style={{fontSize: 38, fontWeight: 700}}>{item.text}</div>
          </FadeCard>
        ))}

        <FadeCard delay={56} accent={C.blue} style={{marginTop: 'auto', padding: '26px 28px'}}>
          <div style={{fontSize: 34, color: C.muted}}>Equipo</div>
          <div style={{fontSize: 36, fontWeight: 700, marginTop: 8}}>
            Dafne · Ricardo · Gabriel · Maikel
          </div>
          <div style={{fontSize: 34, color: C.teal, marginTop: 18, fontWeight: 800}}>
            Gracias por revisar el avance
          </div>
        </FadeCard>
      </div>
    </SceneShell>
  );
};
