# Build stage
FROM docker.io/node:26.15.0-trixie AS build

WORKDIR /app

COPY package*.json .

ARG TARGETARCH
RUN apt-get update && \
  apt-get install --yes --no-install-recommends python3 make g++ pkg-config && \
  apt-get clean autoclean && \
  apt-get autoremove --yes && \
  if [ "$TARGETARCH" = "arm64" ]; then \
    CFLAGS="-DOPUS_ARM_MAY_HAVE_NEON_INTR" npm install; \
  else \
    npm install; \
  fi

COPY . .

RUN npm run build

# Production stage
FROM docker.io/node:26.15.0-trixie AS production

LABEL org.opencontainers.image.source=https://github.com/SlickyCorp-Heavy-Manufacturing/SlickBot
LABEL org.opencontainers.image.description="Discord bot that does important features"

WORKDIR /app

COPY package*.json .

ARG TARGETARCH
RUN apt-get update && \
  apt-get install --yes --no-install-recommends python3 make g++ pkg-config ca-certificates && \
  npm ci --ignore-scripts --omit=dev && \
  if [ "$TARGETARCH" = "arm64" ]; then \
    CFLAGS="-DOPUS_ARM_MAY_HAVE_NEON_INTR" npm_config_build_from_source=true npm rebuild @discordjs/opus; \
  else \
    npm_config_build_from_source=true npm rebuild @discordjs/opus; \
  fi

RUN rm -rf /var/lib/{apt,dpkg,cache,log}/ && \
  npx --yes playwright install --with-deps chromium && \
  apt update && \
  apt install --yes ffmpeg && \
  apt-get clean autoclean && \
  apt-get autoremove --yes

COPY --from=build /app/dist ./dist
COPY --from=build /app/node_modules/youtube-dl-exec/bin/yt-dlp ./node_modules/youtube-dl-exec/bin/yt-dlp

CMD ["node", "dist/index.js"]
