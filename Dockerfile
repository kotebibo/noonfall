FROM node:24-bookworm-slim AS engine
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates libasound2 libfontconfig1 libgl1 libx11-6 libxcursor1 \
    libxi6 libxinerama1 libxrandr2 libxrender1 libxkbcommon0 gosu \
    && rm -rf /var/lib/apt/lists/*
FROM engine AS build
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends curl unzip python3 \
    && rm -rf /var/lib/apt/lists/*
RUN set -eu; base=https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable; \
    curl -fLsS --retry 3 "${base}_linux.x86_64.zip" -o /tmp/editor.zip; \
    echo 'cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  /tmp/editor.zip' | sha256sum -c -; \
    unzip -p /tmp/editor.zip Godot_v4.7.2-stable_linux.x86_64 > /usr/local/bin/godot; \
    chmod 755 /usr/local/bin/godot; rm /tmp/editor.zip; \
    curl -fLsS --retry 3 "${base}_export_templates.tpz" -o /tmp/templates.zip; \
    echo 'f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  /tmp/templates.zip' | sha256sum -c -; \
    dest=/root/.local/share/godot/export_templates/4.7.2.stable; mkdir -p "$dest"; \
    unzip -j /tmp/templates.zip 'templates/web*.zip' templates/version.txt -d "$dest"; rm /tmp/templates.zip
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
COPY server/package.json server/
RUN npm install -g pnpm@11.15.1 && pnpm install --prod --frozen-lockfile
COPY game game
# The whole tools folder: build-web.sh and gzip_web.py, and the client lane's tools/art/web_packs.py
# with the manifests it reads once that is merged (build-web.sh skips the packs without it).
# Only this build stage sees it; the image keeps build/web.
COPY tools tools
ARG REVISION
RUN echo "$REVISION" | grep -Eq '^[0-9a-f]{40}$' \
    && sed -i "/^\[application\]/a config/version=\"$REVISION\"" game/project.godot \
    && godot --headless --path game --import \
    && sh tools/build-web.sh \
    && printf '{"commit":"%s"}\n' "$REVISION" > build/web/version.json

FROM engine
WORKDIR /app
ENV NODE_ENV=production PORT=8787 DATA_DIR=/data GODOT_BIN=/usr/local/bin/godot
COPY --from=build /usr/local/bin/godot /usr/local/bin/godot
COPY --from=build /app/node_modules node_modules
COPY --from=build /app/server/node_modules server/node_modules
COPY --from=build /app/game game
COPY --from=build /app/build/web build/web
COPY server/package.json server/
COPY server/src server/src
# The committed IDL: the program id when NOONFALL_PROGRAM_ID is not set (server/src/chain/env.ts).
COPY target/idl target/idl
COPY deploy/start.sh /usr/local/bin/noonfall-start
EXPOSE 8787
ENTRYPOINT ["sh", "/usr/local/bin/noonfall-start"]
