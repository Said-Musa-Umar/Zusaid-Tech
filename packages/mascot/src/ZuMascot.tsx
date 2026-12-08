import type { CSSProperties } from 'react';
import { zuSrc, zuSrcSet, type ZuPose } from './index.ts';

export interface ZuMascotProps {
  pose?: ZuPose;
  /** Largest rendered width in CSS pixels. It shrinks with its container. */
  size?: number;
  /** Leave empty when nearby text already says it; Zu is then hidden from screen readers. */
  alt?: string;
  /** Defaults to true for loading and celebrating, false otherwise. */
  animate?: boolean;
  /** Load eagerly when Zu is above the fold. */
  priority?: boolean;
  /** Folder the WebP files are served from. */
  basePath?: string;
  className?: string;
}

export function ZuMascot({
  pose = 'default',
  size = 240,
  alt = '',
  animate = pose === 'loading' || pose === 'celebrating',
  priority = false,
  basePath,
  className,
}: ZuMascotProps) {
  const classes = ['zu', `zu--${pose}`, animate && 'zu--animate', className].filter(Boolean).join(' ');
  return (
    <span className={classes} style={{ '--zu-size': `${size}px` } as CSSProperties}>
      <img
        className="zu__image"
        src={zuSrc(pose, 512, basePath)}
        srcSet={zuSrcSet(pose, basePath)}
        sizes={`(max-width: ${size}px) 100vw, ${size}px`}
        width={size}
        height={size}
        alt={alt}
        loading={priority ? 'eager' : 'lazy'}
        decoding="async"
        draggable={false}
      />
      {pose === 'loading' && (
        <span className="zu__dots" aria-hidden="true">
          <i />
          <i />
          <i />
        </span>
      )}
    </span>
  );
}
