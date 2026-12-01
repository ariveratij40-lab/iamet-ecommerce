'use client';

import type { ButtonHTMLAttributes, ReactNode } from 'react';

export interface NeoButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  children: ReactNode;
  variant?: 'primary' | 'ghost';
}

/**
 * Botón con relieve neumórfico suave: la sombra clara arriba a la izquierda y
 * la oscura abajo a la derecha simulan una pieza extruida sobre el fondo.
 */
export function NeoButton({ children, variant = 'primary', style, ...rest }: NeoButtonProps) {
  const base = {
    border: 'none',
    borderRadius: 14,
    padding: '0.75rem 1.4rem',
    fontWeight: 600,
    cursor: 'pointer',
    background: variant === 'primary' ? '#eef1f6' : 'transparent',
    color: variant === 'primary' ? '#1b2a41' : '#4b5a72',
    boxShadow:
      variant === 'primary'
        ? '6px 6px 12px #c8cdd6, -6px -6px 12px #ffffff'
        : 'none',
  } as const;

  return (
    <button {...rest} style={{ ...base, ...style }}>
      {children}
    </button>
  );
}
