import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

const rules = [
  {id: 'REG-01', text: 'Alta solo si el RUT está en el padrón vigente', accent: C.teal},
  {id: 'REG-02', text: 'Reservas con al menos 12 h de anticipación', accent: C.blue},
  {id: 'REG-03', text: 'Cancelar con <2 h se rechaza; aviso libera el cupo', accent: C.red},
  {id: 'REG-04', text: 'Máximo 5 representados activos por tutor', accent: C.yellow},
  {id: 'CA-05.4', text: 'Entre 12 y 24 h: agenda sin recordatorio', accent: C.pink},
  {id: 'RNF-01/05', text: 'Idempotencia FIFO y auditoría de acciones', accent: C.green},
];

export const Reglas: React.FC = () => {
  return (
    <SceneShell
      eyebrow="Sprint 1 · Reglas"
      title="Reglas ya modeladas"
      subtitle="Cada requisito tiene una regla verificable en el código"
      accent={C.yellow}
      index={4}
    >
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: '1fr 1fr',
          gap: 20,
        }}
      >
        {rules.map((rule, i) => (
          <FadeCard key={rule.id} delay={i * 7} accent={rule.accent} style={{padding: '22px 24px'}}>
            <div
              style={{
                fontFamily: MONO,
                fontSize: 28,
                color: rule.accent,
                fontWeight: 700,
                marginBottom: 12,
              }}
            >
              {rule.id}
            </div>
            <div style={{fontSize: 32, lineHeight: 1.2}}>{rule.text}</div>
          </FadeCard>
        ))}
      </div>
    </SceneShell>
  );
};
