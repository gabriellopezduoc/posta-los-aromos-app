import {interpolate, useCurrentFrame, useVideoConfig} from 'remotion';
import {C, MONO} from '../theme';
import {FPS} from '../timing';

export const GlobalProgress: React.FC = () => {
  const frame = useCurrentFrame();
  const {durationInFrames} = useVideoConfig();
  const p = interpolate(frame, [0, durationInFrames - 1], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  const elapsed = Math.floor(frame / FPS);
  const stamp = `${String(Math.floor(elapsed / 60)).padStart(2, '0')}:${String(elapsed % 60).padStart(2, '0')}`;

  return (
    <div
      style={{
        position: 'absolute',
        left: 80,
        right: 80,
        bottom: 62,
      }}
    >
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          fontFamily: MONO,
          fontSize: 26,
          color: C.muted,
          marginBottom: 14,
        }}
      >
        <span>MEDIAPP · AVANCES</span>
        <span>{stamp} / 03:00</span>
      </div>
      <div style={{height: 6, borderRadius: 3, background: C.line, overflow: 'hidden'}}>
        <div
          style={{
            width: `${p * 100}%`,
            height: '100%',
            background: `linear-gradient(90deg, ${C.teal}, ${C.blue})`,
          }}
        />
      </div>
    </div>
  );
};
