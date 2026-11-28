// A JSON-RPC pass-through for the desktop keypair wallet (game/autoload/wallet.gd, --rpc) in front
// of a local validator. It forwards every call unchanged except sendTransaction, which gets
// preflightCommitment "confirmed" when the caller named none: the server reads blockhashes at
// "confirmed", and the validator's default "finalized" preflight refuses them as
// BlockhashNotFound. A workaround for local play until wallet.gd sends that option itself.
//
//   node tools/e2e/rpc-proxy.mts [--listen 28899] [--to http://127.0.0.1:8899]

import { createServer } from "node:http";
import { parseArgs } from "node:util";

const { values } = parseArgs({ options: { listen: { type: "string", default: "28899" }, to: { type: "string", default: "http://127.0.0.1:8899" } } });
if (!/^http:\/\/(127\.0\.0\.1|localhost)(:\d+)?\/?$/.test(values.to!)) throw new Error("--to must be a local validator");

createServer((req, res) => {
  const chunks: Buffer[] = [];
  req.on("data", (c: Buffer) => chunks.push(c));
  req.on("end", async () => {
    try {
      const call = JSON.parse(Buffer.concat(chunks).toString("utf8") || "{}");
      if (call.method === "sendTransaction" && Array.isArray(call.params)) {
        call.params[1] = { preflightCommitment: "confirmed", ...(call.params[1] ?? {}) };
      }
      const answer = await fetch(values.to!, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(call) });
      res.writeHead(answer.status, { "content-type": "application/json" });
      res.end(await answer.text());
    } catch (err) {
      res.writeHead(502, { "content-type": "application/json" });
      res.end(JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32603, message: (err as Error).message } }));
    }
  });
}).listen(Number(values.listen), "127.0.0.1", () => console.log(`rpc-proxy: 127.0.0.1:${values.listen} -> ${values.to}`));
