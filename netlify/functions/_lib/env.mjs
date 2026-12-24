/**
 * Reads configuration from wherever the runtime provides it.
 * On Cloudflare Workers, bindings/secrets arrive on the `env` object, not on
 * process.env (unless the populate_process_env flag is on). worker/entry.mjs
 * stores that object on globalThis.__RMC_ENV, so both runtimes work.
 */
export function env(name, fallback = undefined) {
  const fromWorker = globalThis.__RMC_ENV;
  if (fromWorker && fromWorker[name] !== undefined && fromWorker[name] !== null) return fromWorker[name];
  const fromProcess = typeof process !== 'undefined' && process.env ? process.env[name] : undefined;
  return fromProcess === undefined ? fallback : fromProcess;
}
