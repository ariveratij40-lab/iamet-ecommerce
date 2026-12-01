export interface ProductQueryHint {
  cpu?: string;
  ramGb?: number;
  text: string;
}

/**
 * Extrae procesador y memoria de frases como
 * "computadora core i9 con 126 gb en ram". El agente de IA completo se
 * implementa en F6; aquí queda la heurística base que usará como respaldo.
 */
export function parseProductQuery(raw: string): ProductQueryHint {
  const text = raw.trim().replace(/\s+/g, ' ');
  const cpuMatch = /(?:core\s+)?i([3579])/i.exec(text);
  const ramMatch = /(\d{1,3})\s*(?:gb|gib)/i.exec(text);

  return {
    text,
    ...(cpuMatch?.[1] ? { cpu: `i${cpuMatch[1]}` } : {}),
    ...(ramMatch?.[1] ? { ramGb: Number(ramMatch[1]) } : {}),
  };
}
