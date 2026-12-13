import type {ReactNode} from 'react';
import {interpolate, useCurrentFrame} from 'remotion';
import {FadeCard} from '../components/FadeCard';
import {SceneShell} from '../components/SceneShell';
import {C} from '../theme';

/** Mockup de telefono vertical con las pantallas clave del producto. */
const Telefono: React.FC<{children: ReactNode; accent?: string}> = ({
  children,
  accent = C.teal,
}) => (
  <div
    style={{
      width: 560,
      margin: '0 auto',
      backgroundColor: '#0B1526',
      border: `3px solid ${C.line}`,
      borderRadius: 58,
      padding: '18px 18px 26px',
      boxShadow: `0 30px 80px rgba(0,0,0,0.5), 0 0 0 6px ${accent}14`,
    }}
  >
    <div
      style={{
        width: 170,
        height: 26,
        borderRadius: 14,
        backgroundColor: C.line,
        margin: '0 auto 16px',
      }}
    />
    {children}
  </div>
);

const AppBarMock: React.FC<{titulo: string}> = ({titulo}) => (
  <div
    style={{
      backgroundColor: accentBarra,
      borderRadius: '22px 22px 0 0',
      padding: '20px 24px',
      color: '#06231B',
      fontWeight: 800,
      fontSize: 34,
    }}
  >
    {titulo}
  </div>
);
const accentBarra = '#CDEFE6';

const FilaApp: React.FC<{titulo: string; detalle: string; chip?: string; chipColor?: string}> = ({
  titulo,
  detalle,
  chip,
  chipColor = C.teal,
}) => (
  <div
    style={{
      display: 'flex',
      justifyContent: 'space-between',
      alignItems: 'center',
      gap: 14,
      backgroundColor: '#FFFFFF',
      borderRadius: 18,
      padding: '16px 20px',
      marginBottom: 12,
      color: '#123',
    }}
  >
    <div>
      <div style={{fontWeight: 800, fontSize: 27}}>{titulo}</div>
      <div style={{fontSize: 22, color: '#5B6B7A'}}>{detalle}</div>
    </div>
    {chip ? (
      <div
        style={{
          backgroundColor: chipColor,
          color: '#fff',
          fontWeight: 800,
          fontSize: 20,
          borderRadius: 999,
          padding: '7px 14px',
          whiteSpace: 'nowrap',
        }}
      >
        {chip}
      </div>
    ) : null}
  </div>
);

const ChipGrande: React.FC<{texto: string; color?: string}> = ({texto, color = C.teal}) => (
  <div
    style={{
      display: 'inline-block',
      border: `2px solid ${color}`,
      color,
      fontWeight: 800,
      fontSize: 26,
      borderRadius: 999,
      padding: '10px 22px',
      marginRight: 12,
      marginTop: 14,
    }}
  >
    {texto}
  </div>
);

/* ------------------------------------------------------------------ */
/* 01 · Problema                                                       */
/* ------------------------------------------------------------------ */
export const InvProblema: React.FC = () => {
  const frame = useCurrentFrame();
  const barras = interpolate(frame, [10, 70], [1, 0.12], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  return (
    <SceneShell
      eyebrow="El problema"
      title={'La salud no puede\ndepender de la señal'}
      subtitle="En la zona rural, pedir una hora médica todavía significa viajar, esperar… y rezar por cobertura."
      accent={C.yellow}
      index={1}
    >
      <div style={{height: 46}} />
      <FadeCard delay={8} accent={C.yellow} style={{padding: '34px 34px'}}>
        <div style={{fontSize: 36, fontWeight: 800}}>Viajar horas por una hora médica</div>
        <div style={{fontSize: 29, color: C.muted, marginTop: 8}}>Distancias largas, caminos rurales, costos de traslado.</div>
      </FadeCard>
      <div style={{height: 22}} />
      <FadeCard delay={24} accent={C.red} style={{padding: '34px 34px'}}>
        <div style={{fontSize: 36, fontWeight: 800}}>Filas y llamadas perdidas</div>
        <div style={{fontSize: 29, color: C.muted, marginTop: 8}}>El cupo se asigna a quien logra comunicarse primero.</div>
      </FadeCard>
      <div style={{height: 22}} />
      <FadeCard delay={40} accent={C.teal} style={{padding: '34px 34px'}}>
        <div style={{fontSize: 36, fontWeight: 800}}>Señal intermitente</div>
        <div style={{display: 'flex', gap: 10, alignItems: 'flex-end', marginTop: 16}}>
          {[0.9, 0.65, 0.4, 0.2].map((a, i) => (
            <div
              key={i}
              style={{
                width: 54,
                height: 70 * a * (i === 3 ? barras : 1),
                backgroundColor: i === 3 ? C.red : C.teal,
                borderRadius: 10,
              }}
            />
          ))}
          <div style={{fontSize: 28, color: C.muted, marginLeft: 12}}>y a veces, ninguna</div>
        </div>
      </FadeCard>
    </SceneShell>
  );
};

/* ------------------------------------------------------------------ */
/* 02 · Solución                                                       */
/* ------------------------------------------------------------------ */
export const InvSolucion: React.FC = () => (
  <SceneShell
    eyebrow="La solución"
    title={'MediApp\nLos Aromos'}
    subtitle="La agenda digital de la posta rural, pensada para funcionar incluso sin conexión."
    index={2}
  >
    <Telefono>
      <AppBarMock titulo="MediApp Los Aromos" />
      <div style={{backgroundColor: '#F4F8F6', borderRadius: '0 0 22px 22px', padding: 20}}>
        <div
          style={{
            backgroundColor: C.teal,
            color: '#fff',
            borderRadius: 18,
            padding: '18px 20px',
            fontSize: 27,
            fontWeight: 800,
            marginBottom: 14,
          }}
        >
          Tu próxima hora, en segundos
        </div>
        <FilaApp titulo="14/12 · 08:00" detalle="Dra. Elisa Muñoz" chip="Reservar" />
        <FilaApp titulo="14/12 · 08:30" detalle="Control general" chip="Reservar" />
        <FilaApp titulo="15/12 · 09:00" detalle="Ronda médica · Sector Norte" chip="Ver" chipColor={C.blue} />
        <div style={{textAlign: 'center', color: '#5B6B7A', fontSize: 22, marginTop: 8}}>
          Pacientes · Cuidadores · Personal de salud
        </div>
      </div>
    </Telefono>
  </SceneShell>
);

/* ------------------------------------------------------------------ */
/* 03 · Agenda y reserva                                               */
/* ------------------------------------------------------------------ */
export const InvAgenda: React.FC = () => (
  <SceneShell
    eyebrow="Agenda y reserva"
    title={'Reservar toma\nsegundos'}
    subtitle="Anticipación mínima de 12 horas, recordatorios automáticos y cupos siempre actualizados."
    index={3}
  >
    <Telefono accent={C.blue}>
      <AppBarMock titulo="Agenda" />
      <div style={{backgroundColor: '#F4F8F6', borderRadius: '0 0 22px 22px', padding: 20}}>
        <FilaApp titulo="Mar 14/12 · 08:00" detalle="Dra. Elisa Muñoz" chip="Disponible" chipColor={C.green} />
        <FilaApp titulo="Mar 14/12 · 08:30" detalle="Control general" chip="Disponible" chipColor={C.green} />
        <FilaApp titulo="Mié 15/12 · 09:00" detalle="Sobre 24 h · con recordatorio" chip="24 h" chipColor={C.blue} />
        <FilaApp titulo="Mié 15/12 · 10:00" detalle="Entre 12 y 24 h · sin recordatorio" chip="12–24 h" chipColor={C.yellow} />
        <div style={{textAlign: 'center', color: '#5B6B7A', fontSize: 22}}>
          Hasta 5 representados por cuidador (REG-04)
        </div>
      </div>
    </Telefono>
    <div style={{textAlign: 'center'}}>
      <ChipGrande texto="Sin filas" color={C.teal} />
      <ChipGrande texto="Sin llamadas perdidas" color={C.blue} />
    </div>
  </SceneShell>
);

/* ------------------------------------------------------------------ */
/* 04 · Modo offline (diferenciador)                                   */
/* ------------------------------------------------------------------ */
export const InvOffline: React.FC = () => {
  const frame = useCurrentFrame();
  const modal = interpolate(frame, [30, 55], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  return (
    <SceneShell
      eyebrow="Modo offline · Diferenciador"
      title={'Sin señal,\nsigue funcionando'}
      subtitle="La solicitud queda cifrada como propuesta. Nunca como una reserva falsa."
      accent={C.yellow}
      index={4}
    >
      <Telefono accent={C.yellow}>
        <AppBarMock titulo="Reservar hora" />
        <div style={{backgroundColor: '#F4F8F6', borderRadius: '0 0 22px 22px', padding: 20, position: 'relative'}}>
          <FilaApp titulo="14/12 · 08:30" detalle="Sin conexión en este momento" chip="Offline" chipColor={C.red} />
          <div
            style={{
              opacity: modal,
              translate: `0 ${(1 - modal) * 24}px`,
              backgroundColor: '#FFF7E6',
              border: `3px solid ${C.yellow}`,
              borderRadius: 22,
              padding: 24,
              color: '#4A3200',
            }}
          >
            <div style={{fontSize: 30, fontWeight: 800}}>Ojo: esto es una propuesta de cita</div>
            <div style={{fontSize: 25, marginTop: 10, lineHeight: 1.35}}>
              Aún NO está reservada. Al volver internet verificamos el cupo y te avisamos.
            </div>
            <div
              style={{
                backgroundColor: C.yellow,
                color: '#4A3200',
                fontWeight: 800,
                fontSize: 26,
                borderRadius: 14,
                padding: '12px 0',
                textAlign: 'center',
                marginTop: 18,
              }}
            >
              Continuar como propuesta
            </div>
          </div>
          <div style={{textAlign: 'center', color: '#5B6B7A', fontSize: 22, marginTop: 14}}>
            Propuesta de cita – pendiente de verificación
          </div>
        </div>
      </Telefono>
      <div style={{textAlign: 'center'}}>
        <ChipGrande texto="Cola cifrada FIFO" color={C.yellow} />
        <ChipGrande texto="Sin duplicados" color={C.teal} />
      </div>
    </SceneShell>
  );
};

/* ------------------------------------------------------------------ */
/* 05 · Confirmación OTP                                               */
/* ------------------------------------------------------------------ */
export const InvOtp: React.FC = () => {
  const frame = useCurrentFrame();
  const pulso = 1 + Math.sin(frame / 9) * 0.012;
  return (
    <SceneShell
      eyebrow="Confirmación con código"
      title={'Nada se reserva\nsin tu código'}
      subtitle="SMS de 6 dígitos, vigente 10 minutos. Si el cupo se ocupó, te ofrecemos alternativas — sin enviar código."
      accent={C.pink}
      index={5}
    >
      <Telefono accent={C.pink}>
        <AppBarMock titulo="Verificar código" />
        <div style={{backgroundColor: '#F4F8F6', borderRadius: '0 0 22px 22px', padding: 24, textAlign: 'center'}}>
          <div style={{fontSize: 26, color: '#5B6B7A'}}>Ingresa el código enviado por SMS</div>
          <div style={{display: 'flex', justifyContent: 'center', gap: 12, margin: '26px 0'}}>
            {['5', '9', '4', '1', '8', '7'].map((d, i) => (
              <div
                key={i}
                style={{
                  width: 62,
                  height: 74,
                  borderRadius: 14,
                  border: `3px solid ${C.pink}`,
                  backgroundColor: '#fff',
                  color: '#123',
                  fontSize: 38,
                  fontWeight: 800,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  transform: `scale(${pulso})`,
                }}
              >
                {d}
              </div>
            ))}
          </div>
          <div
            style={{
              backgroundColor: C.pink,
              color: '#fff',
              borderRadius: 16,
              padding: '16px 0',
              fontSize: 28,
              fontWeight: 800,
            }}
          >
            Confirmar hora
          </div>
          <div style={{fontSize: 22, color: '#5B6B7A', marginTop: 16}}>Vigente 10 min · 3 intentos · Máx. 2 reenvíos</div>
        </div>
      </Telefono>
      <div style={{textAlign: 'center'}}>
        <ChipGrande texto="Cero reservas fantasma" color={C.pink} />
      </div>
    </SceneShell>
  );
};

/* ------------------------------------------------------------------ */
/* 06 · Seguimiento clínico + información                              */
/* ------------------------------------------------------------------ */
export const InvSeguimiento: React.FC = () => (
  <SceneShell
    eyebrow="Seguimiento e información"
    title={'Todo coordinado,\nen un solo lugar'}
    index={6}
  >
    <div style={{height: 30}} />
    <FadeCard delay={6} accent={C.teal} style={{padding: '32px 34px'}}>
      <div style={{fontSize: 35, fontWeight: 800}}>Derivaciones a la red de salud</div>
      <div style={{fontSize: 28, color: C.muted, marginTop: 8}}>Solicitada → Confirmada → Atendida, con trazabilidad completa.</div>
    </FadeCard>
    <div style={{height: 20}} />
    <FadeCard delay={22} accent={C.blue}>
      <div style={{fontSize: 35, fontWeight: 800}}>Controles crónicos periódicos</div>
      <div style={{fontSize: 28, color: C.muted, marginTop: 8}}>Hipertensión, diabetes, embarazo, niño sano: nunca se pierden.</div>
    </FadeCard>
    <div style={{height: 20}} />
    <FadeCard delay={38} accent={C.green}>
      <div style={{fontSize: 35, fontWeight: 800}}>Rondas y emergencias</div>
      <div style={{fontSize: 28, color: C.muted, marginTop: 8}}>Horarios de ronda, contactos y ficha de la posta, siempre a mano.</div>
    </FadeCard>
    <div style={{height: 20}} />
    <FadeCard delay={54} accent={C.yellow}>
      <div style={{fontSize: 35, fontWeight: 800}}>Representados y cuidadores</div>
      <div style={{fontSize: 28, color: C.muted, marginTop: 8}}>Una cuenta para agendar por quienes más quieres.</div>
    </FadeCard>
  </SceneShell>
);

/* ------------------------------------------------------------------ */
/* 07 · Panel web                                                      */
/* ------------------------------------------------------------------ */
export const InvPanel: React.FC = () => {
  const frame = useCurrentFrame();
  const barra = interpolate(frame, [25, 75], [0.2, 0.47], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  return (
    <SceneShell
      eyebrow="Panel web · Gestión"
      title={'Medir para\nmejorar'}
      subtitle="Agenda diaria, auditoría completa y reportes de asistencia — para el equipo de la posta."
      accent={C.blue}
      index={7}
    >
      <div
        style={{
          backgroundColor: '#0B1526',
          border: `3px solid ${C.line}`,
          borderRadius: 30,
          padding: '22px 24px 26px',
        }}
      >
        <div style={{display: 'flex', gap: 10, marginBottom: 20}}>
          <div style={{width: 20, height: 20, borderRadius: 10, backgroundColor: C.red}} />
          <div style={{width: 20, height: 20, borderRadius: 10, backgroundColor: C.yellow}} />
          <div style={{width: 20, height: 20, borderRadius: 10, backgroundColor: C.green}} />
          <div style={{fontSize: 22, color: C.muted, marginLeft: 10}}>panel.mediapp — Reportes (HU-10)</div>
        </div>
        <div style={{fontSize: 27, fontWeight: 800}}>Asistencia por profesional</div>
        <div style={{height: 30, backgroundColor: C.bgSoft, borderRadius: 14, marginTop: 22, position: 'relative'}}>
          <div style={{height: '100%', width: `${barra * 100}%`, backgroundColor: C.teal, borderRadius: 14}} />
          <div
            style={{
              position: 'absolute',
              left: '33%',
              top: -8,
              width: 4,
              height: 46,
              backgroundColor: C.yellow,
            }}
          />
        </div>
        <div style={{display: 'flex', justifyContent: 'space-between', fontSize: 22, color: C.muted, marginTop: 10}}>
          <span>{Math.round(barra * 100)}% asistencia global</span>
          <span style={{color: C.yellow, fontWeight: 800}}>Línea base 33%</span>
        </div>
        <div style={{display: 'flex', gap: 12, marginTop: 22}}>
          {['CSV', 'PDF', 'Auditoría'].map((t) => (
            <div
              key={t}
              style={{
                border: `2px solid ${C.blue}`,
                color: C.blue,
                fontWeight: 800,
                fontSize: 24,
                borderRadius: 12,
                padding: '10px 20px',
              }}
            >
              {t}
            </div>
          ))}
        </div>
      </div>
      <div style={{textAlign: 'center'}}>
        <ChipGrande texto="Lo que no se mide, no mejora" color={C.blue} />
      </div>
    </SceneShell>
  );
};

/* ------------------------------------------------------------------ */
/* 08 · Validación                                                     */
/* ------------------------------------------------------------------ */
const Contador: React.FC<{meta: number; etiqueta: string; delay: number}> = ({
  meta,
  etiqueta,
  delay,
}) => {
  const frame = useCurrentFrame();
  const valor = Math.round(
    interpolate(frame, [delay, delay + 45], [0, meta], {
      extrapolateLeft: 'clamp',
      extrapolateRight: 'clamp',
    })
  );
  return (
    <div style={{flex: 1, textAlign: 'center'}}>
      <div style={{fontSize: 110, fontWeight: 800, color: C.teal, lineHeight: 1}}>{valor}</div>
      <div style={{fontSize: 26, color: C.muted, marginTop: 10}}>{etiqueta}</div>
    </div>
  );
};

export const InvValidacion: React.FC = () => (
  <SceneShell
    eyebrow="Validación real"
    title={'No es una\nmaqueta'}
    subtitle="Prototipo funcionando, probado hoy en una tablet real — con el flujo offline verificado de principio a fin."
    index={8}
  >
    <div style={{display: 'flex', gap: 16}}>
      <Contador meta={27} etiqueta="pruebas API" delay={10} />
      <Contador meta={47} etiqueta="pruebas app" delay={25} />
      <Contador meta={1} etiqueta="tablet real probada" delay={40} />
    </div>
    <div style={{height: 26}} />
    <FadeCard delay={35} accent={C.green}>
      {['Login y sesión segura', 'Reserva + código SMS confirmado', 'Modo avión → propuesta → sync → confirmada', 'Panel web con reporte PDF'].map((t) => (
        <div key={t} style={{fontSize: 31, marginBottom: 12}}>
          <span style={{color: C.green, fontWeight: 800}}>✓ </span>
          {t}
        </div>
      ))}
    </FadeCard>
  </SceneShell>
);

/* ------------------------------------------------------------------ */
/* 09 · Cierre / CTA                                                   */
/* ------------------------------------------------------------------ */
export const InvCierre: React.FC = () => {
  const frame = useCurrentFrame();
  const p = interpolate(frame, [8, 30], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  return (
    <SceneShell
      eyebrow="La oportunidad"
      title={'La salud rural\nno puede depender\nde la señal'}
      accent={C.green}
      index={9}
    >
      <div
        style={{
          opacity: p,
          translate: `0 ${(1 - p) * 30}px`,
          textAlign: 'center',
          marginTop: 30,
        }}
      >
        <div
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 18,
            backgroundColor: C.teal,
            color: '#04332B',
            borderRadius: 24,
            padding: '22px 34px',
            fontSize: 44,
            fontWeight: 800,
          }}
        >
          <span
            style={{
              width: 54,
              height: 54,
              borderRadius: 14,
              backgroundColor: '#04332B',
              color: C.teal,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontSize: 36,
            }}
          >
            +
          </span>
          MediApp Los Aromos
        </div>
        <div style={{fontSize: 38, lineHeight: 1.35, color: C.text, marginTop: 44, fontWeight: 700}}>
          Listo para pilotar en una posta real.
        </div>
        <div
          style={{
            display: 'inline-block',
            marginTop: 36,
            border: `3px solid ${C.green}`,
            color: C.green,
            fontSize: 34,
            fontWeight: 800,
            borderRadius: 999,
            padding: '16px 38px',
          }}
        >
          Conversemos
        </div>
      </div>
    </SceneShell>
  );
};
