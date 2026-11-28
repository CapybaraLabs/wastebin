# The image the infra repo's wastebin role runs, built by .github/workflows/ghcr.yml.
# Config (config.json) and documents (data/) are mounted from the host.
FROM node:26.13.1-alpine@sha256:6bd9ab43c0ec0190ca7b2d193906cb8b7edf6e7f4afa43ddeccd6452710bffb5

WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY . .
# recompressStaticAssets writes the minified scripts into static/ on startup
RUN chown -R node:node static

USER node
EXPOSE 7777
CMD ["node", "server.js"]
