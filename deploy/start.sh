#!/bin/sh
set -eu
mkdir -p "$DATA_DIR"
chown node:node "$DATA_DIR"
# The chain adapter reads a keypair file. Keep Fly secret material off the data volume.
if [ -n "${AUTHORITY_KEYPAIR_JSON:-}" ]; then
    install -d -m 0700 -o node -g node /run/noonfall
    # The chain adapter reads NOONFALL_AUTHORITY_KEYPAIR (server/src/chain/env.ts).
    export NOONFALL_AUTHORITY_KEYPAIR=/run/noonfall/authority.json
    AUTHORITY_KEYPAIR=$NOONFALL_AUTHORITY_KEYPAIR
    (umask 077; printf '%s' "$AUTHORITY_KEYPAIR_JSON" > "$AUTHORITY_KEYPAIR")
    chown node:node "$AUTHORITY_KEYPAIR"
    unset AUTHORITY_KEYPAIR
    unset AUTHORITY_KEYPAIR_JSON
fi
exec gosu node node --disable-warning=ExperimentalWarning server/src/index.ts
