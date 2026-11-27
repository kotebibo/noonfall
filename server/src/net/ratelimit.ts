// A small in-memory request limit: a token bucket per key (a client address). Buckets start
// full again after a restart, which is fine for one small machine.

export class RateLimit {
  #capacity: number;
  #windowMs: number;
  #now: () => number;
  #buckets = new Map<string, { tokens: number; at: number }>();

  /** `capacity` requests per `windowMs` for each key, refilled continuously. Capacity 0 means no limit. */
  constructor(capacity: number, windowMs: number, now: () => number = Date.now) {
    this.#capacity = capacity;
    this.#windowMs = windowMs;
    this.#now = now;
  }

  /** Uses one request for `key`. Returns 0 when allowed, or the seconds to wait when not. */
  take(key: string): number {
    if (!(this.#capacity > 0)) return 0;
    const now = this.#now();
    const bucket = this.#buckets.get(key);
    const tokens = bucket ? Math.min(this.#capacity, bucket.tokens + ((now - bucket.at) * this.#capacity) / this.#windowMs) : this.#capacity;
    if (tokens < 1) return Math.max(1, Math.ceil(((1 - tokens) * this.#windowMs) / this.#capacity / 1000));
    this.#buckets.set(key, { tokens: tokens - 1, at: now });
    return 0;
  }

  /** Forgets buckets that are full again, so memory follows recent clients only. */
  sweep(): void {
    const now = this.#now();
    for (const [key, bucket] of this.#buckets) {
      if (bucket.tokens + ((now - bucket.at) * this.#capacity) / this.#windowMs >= this.#capacity) this.#buckets.delete(key);
    }
  }
}
