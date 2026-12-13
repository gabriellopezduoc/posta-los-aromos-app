import type {ReactNode} from 'react';
import {Easing, Img, interpolate, staticFile, useCurrentFrame} from 'remotion';
import {SceneShell} from '../components/SceneShell';
import {FadeCard} from '../components/FadeCard';
import {C, MONO} from '../theme';

// Paleta y contenido tomados del prototipo real de Figma Make (theme.css / App.tsx).
const MAKE = {
  bg: '#f4f7f5',
  card: '#ffffff',
  primary: '#155a8a',
  secondary: '#dceef4',
  secondaryText: '#103f60',
  muted: '#52656c',
  border: '#cedbd6',
  inputBg: '#f7faf9',
  green: '#24734f',
  amber: '#b45309',
} as const;

type IconName =
  | 'home'
  | 'calendar'
  | 'clipboard'
  | 'users'
  | 'bell'
  | 'heart'
  | 'arrowRight'
  | 'minus'
  | 'plus'
  | 'lock'
  | 'shield'
  | 'check'
  | 'clock'
  | 'chevron'
  | 'stethoscope'
  | 'wifi';

const ICON_PATHS: Record<IconName, ReactNode> = {
  home: (
    <>
      <path d="M3 10.8 12 3l9 7.8" />
      <path d="M5.5 9.5V21h13V9.5" />
    </>
  ),
  calendar: (
    <>
      <rect x="3" y="5" width="18" height="16" rx="2" />
      <path d="M8 3v4M16 3v4M3 10h18" />
    </>
  ),
  clipboard: (
    <>
      <rect x="5" y="4" width="14" height="18" rx="2" />
      <path d="M9 4V3h6v1M9 11h6M9 15h6" />
    </>
  ),
  users: (
    <>
      <circle cx="9" cy="8" r="3.2" />
      <path d="M3.5 20c0-3.2 2.5-5.2 5.5-5.2s5.5 2 5.5 5.2M16 6.2a3 3 0 0 1 0 5.6M17.5 15.3c1.8.6 3 2.2 3 4.7" />
    </>
  ),
  bell: (
    <>
      <path d="M18 9a6 6 0 0 0-12 0c0 6-2 7-2 7h16s-2-1-2-7" />
      <path d="M10 20h4" />
    </>
  ),
  heart: <path d="M12 20s-8-4.8-8-10a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.2-8 10-8 10Z" />,
  arrowRight: (
    <>
      <path d="M4 12h15" />
      <path d="m13 6 6 6-6 6" />
    </>
  ),
  minus: <path d="M5 12h14" />,
  plus: <path d="M12 5v14M5 12h14" />,
  lock: (
    <>
      <rect x="5" y="10" width="14" height="10" rx="2" />
      <path d="M8 10V7a4 4 0 0 1 8 0v3" />
    </>
  ),
  shield: <path d="M12 3 5 6v6c0 4.4 3 7.6 7 9 4-1.4 7-4.6 7-9V6l-7-3Z" />,
  check: <path d="m5 13 4 4L19 7" />,
  clock: (
    <>
      <circle cx="12" cy="12" r="9" />
      <path d="M12 7v5l3.5 2" />
    </>
  ),
  chevron: <path d="m6 9 6 6 6-6" />,
  stethoscope: (
    <>
      <path d="M6 3v5a4 4 0 0 0 8 0V3" />
      <path d="M10 12v3a5 5 0 0 0 10 0v-2" />
      <circle cx="20" cy="10" r="2" />
    </>
  ),
  wifi: (
    <>
      <path d="M3 9a14 14 0 0 1 18 0" />
      <path d="M6.5 12.5a9 9 0 0 1 11 0" />
      <path d="M10 16a4 4 0 0 1 4 0" />
      <circle cx="12" cy="19.5" r="0.8" fill="currentColor" stroke="none" />
    </>
  ),
};

const Icon: React.FC<{readonly name: IconName; readonly size?: number; readonly color?: string}> = ({
  name,
  size = 24,
  color = MAKE.primary,
}) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={1.9}
    strokeLinecap="round"
    strokeLinejoin="round"
    style={{display: 'block', flexShrink: 0}}
  >
    {ICON_PATHS[name]}
  </svg>
);

const LogoIcon: React.FC<{readonly size?: number}> = ({size = 42}) => (
  <div
    style={{
      width: size,
      height: size,
      borderRadius: 12,
      border: `1px solid ${MAKE.border}`,
      background: '#fff',
      padding: 4,
      display: 'grid',
      placeItems: 'center',
      flexShrink: 0,
    }}
  >
    <Img
      src={staticFile('figma/imports/MediApp_Los_Aromos_icono.png')}
      style={{width: '100%', height: '100%', objectFit: 'contain'}}
    />
  </div>
);

const AppHeader: React.FC<{readonly title: string; readonly back?: boolean}> = ({title, back = false}) => (
  <div
    style={{
      height: 86,
      flexShrink: 0,
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'space-between',
      gap: 10,
      padding: '0 18px',
      background: '#fffffff2',
      borderBottom: `1px solid ${MAKE.border}`,
    }}
  >
    <div style={{display: 'flex', alignItems: 'center', gap: 10, minWidth: 0}}>
      {back ? (
        <div
          style={{
            width: 42,
            height: 42,
            borderRadius: 12,
            border: `1px solid ${MAKE.border}`,
            display: 'grid',
            placeItems: 'center',
            background: '#fff',
          }}
        >
          <Icon name="arrowRight" size={20} color={MAKE.primary} />
        </div>
      ) : (
        <LogoIcon />
      )}
      <div style={{minWidth: 0}}>
        <div
          style={{
            fontSize: 10,
            fontWeight: 800,
            letterSpacing: 1.7,
            color: MAKE.muted,
            textTransform: 'uppercase',
            whiteSpace: 'nowrap',
          }}
        >
          Posta Rural Los Aromos
        </div>
        <div style={{fontSize: 22, fontWeight: 800, lineHeight: 1.15, whiteSpace: 'nowrap'}}>{title}</div>
      </div>
    </div>
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        borderRadius: 12,
        border: `1px solid ${MAKE.border}`,
        background: '#e9efec',
        overflow: 'hidden',
        flexShrink: 0,
      }}
    >
      <div style={{width: 30, height: 34, display: 'grid', placeItems: 'center'}}>
        <Icon name="minus" size={14} color={MAKE.muted} />
      </div>
      <div style={{fontSize: 13, fontWeight: 800, padding: '0 2px'}}>A</div>
      <div style={{width: 30, height: 34, display: 'grid', placeItems: 'center'}}>
        <Icon name="plus" size={14} color={MAKE.muted} />
      </div>
    </div>
  </div>
);

const AppNav: React.FC<{readonly active: number}> = ({active}) => (
  <div
    style={{
      height: 82,
      flexShrink: 0,
      display: 'grid',
      gridTemplateColumns: 'repeat(4, 1fr)',
      borderTop: `1px solid ${MAKE.border}`,
      background: '#fff',
      padding: '8px 6px',
    }}
  >
    {[
      {label: 'Inicio', icon: 'home' as const},
      {label: 'Pedir hora', icon: 'calendar' as const},
      {label: 'Mis citas', icon: 'clipboard' as const},
      {label: 'Familia', icon: 'users' as const},
    ].map((item, i) => (
      <div
        key={item.label}
        style={{
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 3,
          borderRadius: 12,
          background: i === active ? MAKE.secondary : 'transparent',
          color: i === active ? MAKE.secondaryText : MAKE.muted,
        }}
      >
        <Icon name={item.icon} size={20} color={i === active ? MAKE.primary : MAKE.muted} />
        <div style={{fontSize: 10, fontWeight: 800}}>{item.label}</div>
      </div>
    ))}
  </div>
);

const HomeScreen: React.FC = () => (
  <div style={{position: 'absolute', inset: 0, background: MAKE.bg, display: 'flex', flexDirection: 'column'}}>
    <AppHeader title="Inicio" />
    <div style={{flex: 1, padding: '16px 18px 0', overflow: 'hidden'}}>
      <div
        style={{
          borderRadius: 20,
          background: MAKE.primary,
          color: '#fff',
          padding: '18px 18px 16px',
        }}
      >
        <div style={{fontSize: 14, fontWeight: 600, color: '#cfe4f3'}}>Hola, Elena</div>
        <div style={{fontSize: 27, fontWeight: 800, lineHeight: 1.12, marginTop: 3}}>Tu salud, más cerca.</div>
        <div
          style={{
            marginTop: 15,
            display: 'flex',
            alignItems: 'center',
            gap: 11,
            borderRadius: 14,
            background: '#ffffff1f',
            padding: 10,
          }}
        >
          <div
            style={{
              width: 40,
              height: 40,
              borderRadius: 12,
              background: '#fff',
              color: MAKE.primary,
              display: 'grid',
              placeItems: 'center',
              flexShrink: 0,
            }}
          >
            <Icon name="clock" size={22} />
          </div>
          <div>
            <div style={{fontSize: 9, fontWeight: 800, letterSpacing: 1.2, color: '#cfe4f3'}}>PRÓXIMA ATENCIÓN</div>
            <div style={{fontSize: 16, fontWeight: 800, marginTop: 1}}>Jueves 18 · 09:30</div>
            <div style={{fontSize: 12, color: '#cfe4f3'}}>Dra. Marcela Rojas</div>
          </div>
        </div>
      </div>

      <div style={{display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10, marginTop: 14}}>
        {[
          {label: 'Pedir hora', detail: 'Ver cupos disponibles', icon: 'calendar' as const, solid: true},
          {label: 'Mis citas', detail: 'Próxima: jue. 18 jun.', icon: 'clipboard' as const, solid: true},
          {label: 'Recordatorios', detail: '2 pendientes', icon: 'bell' as const, solid: false},
          {label: 'Información de la Posta', detail: 'Horarios y contactos', icon: 'heart' as const, solid: false},
        ].map((item) => (
          <div
            key={item.label}
            style={{
              minHeight: 132,
              borderRadius: 18,
              border: `1px solid ${item.solid ? 'transparent' : MAKE.border}`,
              background: item.solid ? MAKE.primary : '#fff',
              color: item.solid ? '#fff' : '#142731',
              padding: 13,
              display: 'flex',
              flexDirection: 'column',
            }}
          >
            <Icon name={item.icon} size={26} color={item.solid ? '#fff' : MAKE.primary} />
            <div style={{fontSize: 16, fontWeight: 800, lineHeight: 1.15, marginTop: 'auto'}}>{item.label}</div>
            <div style={{fontSize: 11, marginTop: 3, color: item.solid ? '#cfe4f3' : MAKE.muted}}>{item.detail}</div>
          </div>
        ))}
      </div>

      <div
        style={{
          marginTop: 12,
          display: 'flex',
          alignItems: 'center',
          gap: 11,
          borderRadius: 18,
          border: `1px solid ${MAKE.border}`,
          background: '#fff',
          padding: 12,
        }}
      >
        <div
          style={{
            width: 42,
            height: 42,
            borderRadius: 12,
            background: MAKE.secondary,
            display: 'grid',
            placeItems: 'center',
          }}
        >
          <Icon name="users" size={22} />
        </div>
        <div style={{flex: 1}}>
          <div style={{fontSize: 15, fontWeight: 800}}>Mis representados</div>
          <div style={{fontSize: 11, color: MAKE.muted}}>Gestiona a tus familiares</div>
        </div>
        <Icon name="arrowRight" size={18} />
      </div>
    </div>
    <AppNav active={0} />
  </div>
);

const BookingScreen: React.FC = () => (
  <div style={{position: 'absolute', inset: 0, background: MAKE.bg, display: 'flex', flexDirection: 'column'}}>
    <AppHeader title="Pedir hora" back />
    <div style={{flex: 1, padding: '14px 18px 0', overflow: 'hidden'}}>
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: 9,
          borderRadius: 12,
          border: `1px solid #a7d7b8`,
          background: '#eaf6ee',
          padding: '9px 11px',
          color: '#164d36',
          fontSize: 11,
        }}
      >
        <Icon name="wifi" size={17} color={MAKE.green} />
        <span>
          <strong>Conexión disponible</strong>
          <br />
          Los cupos están actualizados en tiempo real.
        </span>
      </div>

      <div style={{display: 'flex', alignItems: 'center', gap: 6, marginTop: 13}}>
        {[1, 2, 3].map((n) => (
          <div key={n} style={{height: 6, flex: 1, borderRadius: 4, background: n <= 1 ? MAKE.primary : '#dfe7e3'}} />
        ))}
        <div style={{fontSize: 10, fontWeight: 800, marginLeft: 4}}>PASO 1/3</div>
      </div>

      <div style={{fontSize: 20, fontWeight: 800, marginTop: 18}}>¿Para quién es la hora?</div>
      <div style={{display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8, marginTop: 9}}>
        <div style={{borderRadius: 12, border: `2px solid ${MAKE.primary}`, background: MAKE.secondary, padding: 10}}>
          <div style={{fontSize: 9, fontWeight: 800, letterSpacing: 1, color: MAKE.primary}}>TITULAR</div>
          <div style={{fontSize: 14, fontWeight: 800}}>Elena Muñoz</div>
        </div>
        <div style={{borderRadius: 12, border: `1px solid ${MAKE.border}`, background: '#fff', padding: 10}}>
          <div style={{fontSize: 9, fontWeight: 800, letterSpacing: 1, color: MAKE.muted}}>REPRESENTADO</div>
          <div style={{fontSize: 14, fontWeight: 800}}>Sofía González</div>
        </div>
      </div>

      <div style={{fontSize: 20, fontWeight: 800, marginTop: 18}}>Elige un cupo</div>
      <div style={{display: 'flex', gap: 6, marginTop: 9, overflow: 'hidden'}}>
        {['Especialidad', 'Profesional', 'Fecha'].map((f) => (
          <div
            key={f}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 4,
              borderRadius: 999,
              border: `1px solid ${MAKE.border}`,
              background: '#fff',
              padding: '6px 9px',
              fontSize: 11,
              fontWeight: 700,
              whiteSpace: 'nowrap',
            }}
          >
            {f}
            <Icon name="chevron" size={12} />
          </div>
        ))}
      </div>

      <div style={{display: 'grid', gap: 7, marginTop: 10}}>
        {[
          {name: 'Dra. Marcela Rojas', role: 'Medicina general · 3 cupos', time: '09:30', active: true},
          {name: 'Enf. Tomás Silva', role: 'Enfermería · 2 cupos', time: '11:00', active: false},
          {name: 'Enf. Paula Leiva', role: 'Control de niño sano · 4 cupos', time: '14:30', active: false},
        ].map((person) => (
          <div
            key={person.name}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 9,
              borderRadius: 12,
              border: `2px solid ${person.active ? MAKE.primary : MAKE.border}`,
              background: person.active ? MAKE.secondary : '#fff',
              padding: 9,
            }}
          >
            <div
              style={{
                width: 34,
                height: 34,
                borderRadius: 10,
                background: '#fff',
                display: 'grid',
                placeItems: 'center',
                flexShrink: 0,
              }}
            >
              <Icon name="stethoscope" size={19} />
            </div>
            <div style={{flex: 1, minWidth: 0}}>
              <div style={{fontSize: 13, fontWeight: 800, whiteSpace: 'nowrap'}}>{person.name}</div>
              <div style={{fontSize: 10, color: MAKE.muted, whiteSpace: 'nowrap'}}>{person.role}</div>
            </div>
            <div
              style={{
                borderRadius: 8,
                background: MAKE.primary,
                color: '#fff',
                padding: '6px 8px',
                fontSize: 12,
                fontWeight: 800,
              }}
            >
              {person.time}
            </div>
          </div>
        ))}
      </div>

      <div
        style={{
          marginTop: 12,
          height: 42,
          borderRadius: 12,
          background: MAKE.primary,
          color: '#fff',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 7,
          fontSize: 14,
          fontWeight: 800,
        }}
      >
        Continuar <Icon name="arrowRight" size={16} color="#fff" />
      </div>
    </div>
    <AppNav active={1} />
  </div>
);

const PhoneMock: React.FC = () => {
  const frame = useCurrentFrame();
  const enter = interpolate(frame, [5, 38], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: Easing.bezier(0.16, 1, 0.3, 1),
  });
  const swap = interpolate(frame, [330, 390], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: Easing.inOut(Easing.ease),
  });

  return (
    <div
      style={{
        width: 410,
        height: 900,
        borderRadius: 46,
        border: '9px solid #21364F',
        background: MAKE.bg,
        overflow: 'hidden',
        position: 'relative',
        opacity: enter,
        translate: `0 ${(1 - enter) * 60}px`,
        flexShrink: 0,
        boxShadow: '0 30px 80px #00000066',
      }}
    >
      <div
        style={{
          position: 'absolute',
          top: 0,
          left: '50%',
          translate: '-50% 0',
          zIndex: 5,
          width: 104,
          height: 20,
          borderRadius: 12,
          background: '#21364F',
        }}
      />
      <div style={{position: 'absolute', inset: 0, opacity: 1 - swap}}>
        <HomeScreen />
      </div>
      <div style={{position: 'absolute', inset: 0, opacity: swap, translate: `${(1 - swap) * 26}px 0`}}>
        <BookingScreen />
      </div>
    </div>
  );
};

const FigmaMark: React.FC = () => (
  <div style={{display: 'flex', gap: 4, alignItems: 'center'}}>
    {[
      ['#F24E1E', '#FF7262'],
      ['#A259FF', '#B07AFF'],
      ['#1ABCFE', '#5AD0FE'],
      ['#0ACF83', '#4BE0A6'],
      ['#F24E1E', '#FF7262'],
    ].map((colors, i) => (
      <div key={i} style={{width: 22, height: 22, borderRadius: 11, background: colors[0]}} />
    ))}
  </div>
);

export const Futuro: React.FC = () => {
  return (
    <SceneShell
      eyebrow="Lo que viene"
      title="Sprint 3: la app"
      subtitle="Pantallas reales del prototipo de Figma Make"
      accent={C.pink}
      index={8}
    >
      <div style={{display: 'flex', gap: 28, height: '100%'}}>
        <PhoneMock />

        <div style={{display: 'flex', flexDirection: 'column', gap: 18, flex: 1}}>
          <FadeCard delay={18} accent={C.pink} style={{padding: '20px 22px'}}>
            <div style={{display: 'flex', alignItems: 'center', gap: 16}}>
              <FigmaMark />
              <div style={{fontSize: 30, fontWeight: 800}}>Mockup ya validado</div>
            </div>
            <div style={{fontSize: 26, color: C.muted, marginTop: 10}}>
              Flujo móvil y panel web definidos en Figma
            </div>
          </FadeCard>

          <FadeCard delay={32} accent={C.blue} style={{padding: '20px 22px'}}>
            <div style={{fontSize: 30, fontWeight: 800}}>Flutter</div>
            <div style={{fontSize: 26, color: C.muted, marginTop: 8}}>
              Un código para iOS, Android y panel web
            </div>
          </FadeCard>

          <FadeCard delay={46} accent={C.teal} style={{padding: '20px 22px'}}>
            <div style={{fontSize: 30, fontWeight: 800}}>Offline first</div>
            <div style={{fontSize: 26, color: C.muted, marginTop: 8}}>
              SQLite cifrado + cola que se sincroniza con la API
            </div>
          </FadeCard>

          <FadeCard delay={60} accent={C.yellow} style={{padding: '20px 22px'}}>
            <div style={{fontSize: 30, fontWeight: 800}}>Mismo contrato</div>
            <div style={{fontSize: 26, color: C.muted, marginTop: 8}}>
              Reutiliza client_request_id e Idempotency-Key
            </div>
          </FadeCard>

          <div style={{fontFamily: MONO, fontSize: 22, color: C.muted, marginTop: 'auto'}}>
            figma make · medisync-medical-app
          </div>
        </div>
      </div>
    </SceneShell>
  );
};
