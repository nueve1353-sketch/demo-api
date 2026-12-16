# ---- Étape 1 : dépendances de production uniquement (D1, D2) ----
FROM node:22-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

# ---- Étape 2 : image finale (D1) ----
FROM node:22-alpine
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /usr/local/bin/yarn /usr/local/bin/yarnpkg /opt/yarn-v*
# D4 : mode production
ENV NODE_ENV=production
WORKDIR /app
# D3 : on récupère node_modules depuis l'étape deps, et seulement src/ + package.json
COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src
# D5 : utilisateur non-root fourni par l'image node
USER node
# D6 : port documenté + healthcheck toutes les 30 s, timeout 3 s
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:3000/health || exit 1
# D7 : forme exec (tableau JSON)
CMD ["node", "src/server.js"]
