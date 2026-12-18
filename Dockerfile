# SomniaX bot worker — deploy via Railway template (see docs/railway.md).
# node:24-bookworm-slim, pinned by digest so a re-pointed tag cannot change what the bot runs on.
FROM node@sha256:115c0283a4266dd3efe6c0cd3841738842d8fd66fb8b4fd2eebbaee2ff7d27b8

WORKDIR /app

RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates \
  && rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json tsconfig.base.json ./
COPY packages packages
COPY strategies strategies
COPY advanced advanced
COPY scripts scripts
COPY .env.railway .env

RUN npm ci

ENV NODE_ENV=production

CMD ["node", "scripts/railway-start.mjs"]
