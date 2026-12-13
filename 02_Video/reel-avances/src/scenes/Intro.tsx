import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

export const Intro: React.FC = () => {
  return (
    <SceneShell
      eyebrow="Ingeniería de Requisitos · Duoc"
      title={"MediApp\nLos Aromos"}
      subtitle="Avances de las primeras 2 semanas de trabajo"
      accent={C.teal}
      index={1}
    >
      <div style={{display: 'flex', flexDirection: 'column', gap: 26}}>
        <FadeCard delay={8} accent={C.teal}>
          <div style={{fontFamily: MONO, fontSize: 30, color: C.teal, letterSpacing: 3}}>SPRINT 1</div>
          <div style={{marginTop: 8, fontSize: 58, fontWeight: 800}}>Diseño de la base de datos</div>
        </FadeCard>

        <FadeCard delay={22} accent={C.blue}>
          <div style={{fontFamily: MONO, fontSize: 30, color: C.blue, letterSpacing: 3}}>SPRINT 2</div>
          <div style={{marginTop: 8, fontSize: 58, fontWeight: 800}}>API funcional y probada</div>
        </FadeCard>

        <FadeCard delay={36} accent={C.yellow}>
          <div style={{fontFamily: MONO, fontSize: 30, color: C.yellow, letterSpacing: 3}}>SIGUIENTE</div>
          <div style={{marginTop: 8, fontSize: 58, fontWeight: 800}}>App desde el mockup en Figma</div>
        </FadeCard>
      </div>
    </SceneShell>
  );
};
