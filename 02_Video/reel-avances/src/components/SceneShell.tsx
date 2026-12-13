import type {ReactNode} from 'react';
import {AbsoluteFill, Easing, interpolate, useCurrentFrame} from 'remotion';
import {C, PAD, SANS} from '../theme';

type Props = {
  readonly eyebrow: string;
  readonly title: string;
  readonly subtitle?: string;
  readonly accent?: string;
  readonly index: number;
  readonly children: ReactNode;
};

export const SceneShell: React.FC<Props> = ({
  eyebrow,
  title,
  subtitle,
  accent = C.teal,
  index,
  children,
}) => {
  const frame = useCurrentFrame();
  const enter = interpolate(frame, [0, 22], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: Easing.bezier(0.16, 1, 0.3, 1),
  });

  return (
    <AbsoluteFill
      style={{
        backgroundColor: C.bg,
        backgroundImage: `radial-gradient(circle at 82% 6%, ${accent}26 0, transparent 45%), radial-gradient(circle at 5% 92%, ${C.blue}1A 0, transparent 40%), linear-gradient(180deg, ${C.bg} 0%, #0A1324 100%)`,
        fontFamily: SANS,
        color: C.text,
      }}
    >
      <AbsoluteFill
        style={{
          opacity: 0.055,
          backgroundImage: `linear-gradient(${C.line} 1px, transparent 1px), linear-gradient(90deg, ${C.line} 1px, transparent 1px)`,
          backgroundSize: '90px 90px',
        }}
      />

      <div
        style={{
          position: 'absolute',
          top: 140,
          left: PAD,
          right: PAD,
          opacity: enter,
          translate: `${(1 - enter) * 30}px 0`,
        }}
      >
        <div
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 14,
            color: accent,
            fontSize: 32,
            fontWeight: 800,
            letterSpacing: '6px',
            textTransform: 'uppercase',
          }}
        >
          <div style={{width: 16, height: 16, borderRadius: 8, backgroundColor: accent}} />
          {eyebrow}
        </div>

        <div
          style={{
            marginTop: 26,
            fontSize: 88,
            lineHeight: 1.04,
            fontWeight: 800,
            letterSpacing: '-2px',
            whiteSpace: 'pre-line',
            maxWidth: 920,
          }}
        >
          {title}
        </div>

        {subtitle ? (
          <div style={{marginTop: 24, fontSize: 42, lineHeight: 1.25, color: C.muted, maxWidth: 900}}>
            {subtitle}
          </div>
        ) : null}
      </div>

      <div
        style={{
          position: 'absolute',
          top: subtitle ? 580 : 510,
          left: PAD,
          right: PAD,
          bottom: 300,
        }}
      >
        {children}
      </div>

      <div
        style={{
          position: 'absolute',
          right: PAD,
          top: 150,
          fontFamily: 'monospace',
          fontSize: 30,
          color: C.muted,
          opacity: 0.7,
        }}
      >
        {String(index).padStart(2, '0')} / 09
      </div>
    </AbsoluteFill>
  );
};
