import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

const columns = [
  {
    head: 'IDENTIDAD',
    accent: C.teal,
    items: ['usuarios', 'padrón / pacientes', 'representados', 'roles y RBAC'],
  },
  {
    head: 'AGENDA',
    accent: C.blue,
    items: ['especialidades', 'profesionales', 'bloques_horarios', 'citas'],
  },
  {
    head: 'OPERACIÓN',
    accent: C.yellow,
    items: ['logs_auditoria', 'idempotencia', 'notificaciones', 'derivaciones'],
  },
];

export const BaseDatos: React.FC = () => {
  return (
    <SceneShell
      eyebrow="Sprint 1"
      title="Diseñamos la base de datos"
      subtitle="Esquema real en Supabase, mapeado al ORM y con RLS defensivo"
      accent={C.teal}
      index={3}
    >
      <div style={{display: 'flex', gap: 16, height: '100%'}}>
        {columns.map((col, ci) => (
          <FadeCard
            key={col.head}
            delay={ci * 14}
            accent={col.accent}
            style={{
              flex: 1,
              minWidth: 0,
              display: 'flex',
              flexDirection: 'column',
              padding: '20px 14px',
            }}
          >
            <div
              style={{
                fontFamily: MONO,
                fontSize: 24,
                color: col.accent,
                letterSpacing: 2,
                marginBottom: 16,
              }}
            >
              {col.head}
            </div>
            <div style={{display: 'flex', flexDirection: 'column', gap: 12}}>
              {col.items.map((item) => (
                <div
                  key={item}
                  style={{
                    fontSize: 21,
                    fontFamily: MONO,
                    color: C.text,
                    padding: '11px 10px',
                    borderRadius: 14,
                    background: `${C.bg}AA`,
                    border: `1px solid ${C.line}`,
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  <span style={{color: col.accent, marginRight: 6}}>▸</span>
                  {item}
                </div>
              ))}
            </div>
            <div style={{marginTop: 'auto', paddingTop: 16, fontSize: 20, color: C.muted}}>
              {ci < 2 ? 'relacionado con →' : 'consultas y auditoría'}
            </div>
          </FadeCard>
        ))}
      </div>
    </SceneShell>
  );
};
