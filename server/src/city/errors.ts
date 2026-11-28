// A city refusal (contracts C14, C15, C17, C18, C19): an HTTP status, a fixed `error` code and
// the extra fields some codes carry (`need` for short, `limit` for carry, `slots` for vault_full,
// `code` for audit, `slot` for a short Tether member). The city router answers it as
// `{"error": "<code>", ...extra}`.

export class CityError extends Error {
  status: number;
  code: string;
  extra: Record<string, unknown>;
  constructor(status: number, code: string, message: string = code, extra: Record<string, unknown> = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.extra = extra;
  }

  body(): Record<string, unknown> {
    return { error: this.code, ...this.extra, message: this.message };
  }
}

export const refuse = {
  session: () => new CityError(401, "session", "sign in first"),
  notOwner: () => new CityError(403, "not_owner", "the session's wallet does not own this character"),
  unknown: (what = "no such thing") => new CityError(404, "unknown", what),
  dead: () => new CityError(409, "dead", "the character is dead"),
  inDescent: () => new CityError(409, "in_descent", "the character is in a descent"),
  short: (need: number, balance: number) => new CityError(409, "short", `${need} shards are needed and ${balance} are banked`, { need, balance }),
  carry: (limit: number, id?: string) => new CityError(409, "carry", `over the carry limit of ${limit}${id ? ` for ${id}` : ""}`, { limit, ...(id ? { id } : {}) }),
  vaultFull: (slots: number) => new CityError(409, "vault_full", `the vault's ${slots} slots are full`, { slots }),
  audit: (code: string) => new CityError(409, "audit", `the loadout fails the audit (${code})`, { code }),
  held: (what = "the item is held") => new CityError(409, "held", what),
  bound: () => new CityError(409, "bound", "the bound kit is never sold, listed or banked"),
  notSold: (what = "the city does not do that") => new CityError(409, "not_sold", what),
  confirm: (what = "confirm it") => new CityError(409, "confirm", what),
  chain: (what: string) => new CityError(502, "chain", what),
  bad: (what: string) => new CityError(400, "bad_request", what),
};
