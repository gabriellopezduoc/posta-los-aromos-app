import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

const endpoints = [
  {method: 'POST', path: '/auth/login', accent: C.green},
  {method: 'POST', path: '/citas', accent: C.green},
  {method: 'POST', path: '/agenda/cupos/generar', accent: C.green},
  {method: 'POST', path: '/sync/solicitudes', accent: C.green},
  {method: 'GET', path: '/reportes/asistencia', accent: C.blue},
  {method: 'GET', path: '/notificaciones', accent: C.blue},
  {method: 'PATCH', path: '/citas/{id}/confirmar', accent: C.yellow},
  {method: 'GET', path: '/admin/auditoria', accent: C.blue},
];

export const Api: React.FC = () => {
  return (
    <SceneShell
      eyebrow="Sprint 2"
      title="La API ya funciona"
      subtitle="FastAPI · JWT propio · 13 routers · Swagger en /docs"
      accent={C.blue}
      index={5}
    >
      <div style={{display: 'flex', flexDirection: 'column', gap: 12}}>
        {endpoints.map((ep, i) => (
          <FadeCard
            key={ep.path}
            delay={i * 5}
            accent={ep.accent}
            style={{padding: '16px 22px', display: 'flex', alignItems: 'center', gap: 22}}
          >
            <div
              style={{
                fontFamily: MONO,
                fontSize: 26,
                fontWeight: 700,
                color: ep.accent,
                background: `${ep.accent}1F`,
                border: `2px solid ${ep.accent}`,
                borderRadius: 12,
                padding: '8px 14px',
                minWidth: 130,
                textAlign: 'center',
              }}
            >
              {ep.method}
            </div>
            <div style={{fontFamily: MONO, fontSize: 32}}>{ep.path}</div>
          </FadeCard>
        ))}
        <FadeCard delay={48} accent={C.pink} style={{marginTop: 12, padding: '18px 22px'}}>
          <div style={{fontSize: 32, color: C.text}}>
            <span style={{color: C.pink, fontWeight: 800}}>16 pruebas</span> cubren todas las reglas de negocio
          </div>
        </FadeCard>
      </div>
    </SceneShell>
  );
};
